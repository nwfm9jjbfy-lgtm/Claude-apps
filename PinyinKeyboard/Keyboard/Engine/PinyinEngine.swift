import Foundation

/// 编码方式：26 键直接用字母；九宫格把字母换成数字键。
enum KeyAlphabet {
    case letters
    case t9

    static let t9Map: [UInt8: UInt8] = {
        let groups = ["abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz"]
        var map: [UInt8: UInt8] = [:]
        for (i, g) in groups.enumerated() {
            for c in g.utf8 { map[c] = UInt8(ascii: "2") + UInt8(i) }
        }
        return map
    }()

    static let t9Letters: [Character: String] = [
        "2": "abc", "3": "def", "4": "ghi", "5": "jkl",
        "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz",
    ]

    func encode(_ spelling: String) -> String {
        switch self {
        case .letters: return spelling
        case .t9: return String(decoding: spelling.utf8.map { KeyAlphabet.t9Map[$0] ?? $0 }, as: UTF8.self)
        }
    }
}

/// 一个拼音片段（一个音节，或者不完整的音节/简拼）
struct Token {
    /// 完整匹配的音节
    var ids: [UInt16]
    /// 允许以该编码开头的音节（不完整输入，或者最后一个音节还可以继续输入）
    var prefix: String?
    /// 在输入单元中的结束位置（不含）
    var end: Int
    /// 没有任何完整音节，只是前缀（简拼）
    var isPartial: Bool { ids.isEmpty }
}

struct Segmentation {
    var tokens: [Token]
    var penalty: Float
}

struct Candidate: Equatable {
    enum Kind: Equatable {
        case sentence, word, user, cloud, prediction, ai, wubi, english, symbol
    }

    var text: String
    /// 选中后消耗多少个输入单元
    var consumed: Int
    var syllables: [UInt16] = []
    var kind: Kind
    /// 附加说明（例如五笔的剩余编码）
    var comment: String? = nil

    static func == (a: Candidate, b: Candidate) -> Bool {
        a.text == b.text && a.consumed == b.consumed && a.kind == b.kind
    }
}

/// 某种编码方式下的音节索引和查词
final class PinyinIndex {
    let dict: PinyinDictionary
    let alphabet: KeyAlphabet
    /// 每个音节的编码
    let codes: [String]
    let firstCode: [UInt8]
    let fullCodeIDs: [String: [UInt16]]
    let prefixCodes: Set<String>
    /// 简拼索引：每个音节编码的首字符拼起来
    private var abbrev: [String: [Int32]] = [:]

    static let maxWordSyllables = 8

    init(dict: PinyinDictionary, alphabet: KeyAlphabet) {
        self.dict = dict
        self.alphabet = alphabet
        let codes = dict.syllables.map { alphabet.encode($0) }
        self.codes = codes
        firstCode = codes.map { $0.utf8.first ?? 0 }
        var full: [String: [UInt16]] = [:]
        var prefixes = Set<String>()
        for (i, c) in codes.enumerated() {
            full[c, default: []].append(UInt16(i))
            var p = ""
            for ch in c {
                p.append(ch)
                prefixes.insert(p)
            }
        }
        fullCodeIDs = full
        prefixCodes = prefixes

        var index: [String: [Int32]] = [:]
        let fc = firstCode
        for e in 0 ..< dict.count {
            var key = [UInt8]()
            for s in dict.syllables(of: e) { key.append(fc[Int(s)]) }
            index[String(decoding: key, as: UTF8.self), default: []].append(Int32(e))
        }
        abbrev = index
    }

    /// 音节和片段的匹配程度：nil 不匹配，0 完全匹配，>0 为惩罚值
    @inline(__always)
    func match(_ s: UInt16, _ t: Token) -> Float? {
        if t.ids.contains(s) { return 0 }
        if let p = t.prefix, codes[Int(s)].hasPrefix(p) { return t.isPartial ? 0 : 2.5 }
        return nil
    }

    func firstCodes(of t: Token) -> [UInt8] {
        var set: [UInt8] = []
        if let p = t.prefix, let c = p.utf8.first { set.append(c) }
        for id in t.ids where !set.contains(firstCode[Int(id)]) { set.append(firstCode[Int(id)]) }
        return set
    }

    /// 查找音节数等于 tokens.count 且逐个匹配的词，返回 (词条, 惩罚)
    func lookup(_ tokens: ArraySlice<Token>) -> [(Int, Float)] {
        var keys: [[UInt8]] = [[]]
        for t in tokens {
            let fcs = firstCodes(of: t)
            var next: [[UInt8]] = []
            for k in keys { for c in fcs { next.append(k + [c]) } }
            keys = next
            if keys.count > 64 { break }
        }
        var result: [(Int, Float)] = []
        for k in keys {
            guard let bucket = abbrev[String(decoding: k, as: UTF8.self)] else { continue }
            outer: for e32 in bucket {
                let e = Int(e32)
                var penalty: Float = 0
                var j = tokens.startIndex
                for s in dict.syllables(of: e) {
                    guard let p = match(s, tokens[j]) else { continue outer }
                    penalty += p
                    j += 1
                }
                result.append((e, penalty))
            }
        }
        return result
    }

    // MARK: 切分

    /// 把一段连续编码切成音节。返回若干种切分方式，按代价从低到高。
    func segment(_ code: [UInt8], base: Int, isFinal: Bool, fuzzy: Bool, maxResults: Int) -> [([Token], Float)] {
        let n = code.count
        guard n > 0 else { return [([], 0)] }
        let maxLen = 6

        // 每个位置开始的可用片段：(结束位置, 代价, 片段)
        var options = [[(Int, Float, Token)]](repeating: [], count: n)
        for i in 0 ..< n {
            for j in stride(from: min(n, i + maxLen), to: i, by: -1) {
                let s = String(decoding: code[i ..< j], as: UTF8.self)
                let atEnd = j == n && isFinal
                if var ids = fullCodeIDs[s] {
                    if fuzzy, alphabet == .letters {
                        for v in FuzzyPinyin.variants(of: s) {
                            if let more = fullCodeIDs[v] { ids += more }
                        }
                    }
                    let t = Token(ids: ids, prefix: atEnd ? s : nil, end: base + j)
                    options[i].append((j, 1.0, t))
                } else if prefixCodes.contains(s) {
                    let t = Token(ids: [], prefix: s, end: base + j)
                    // 末尾未打完的音节代价低一些，中间的简拼代价高一些
                    options[i].append((j, atEnd ? 1.2 : 1.6, t))
                }
            }
        }

        // 从每个位置到结尾的最小代价
        var minCost = [Float](repeating: .infinity, count: n + 1)
        minCost[n] = 0
        for i in stride(from: n - 1, through: 0, by: -1) {
            for (j, c, _) in options[i] where minCost[j] + c < minCost[i] {
                minCost[i] = minCost[j] + c
            }
        }
        guard minCost[0].isFinite else { return [] }

        let limit = minCost[0] + 1.05
        var results: [([Token], Float)] = []
        var path: [Token] = []
        var visits = 0

        func dfs(_ i: Int, _ cost: Float) {
            visits += 1
            if visits > 4000 || results.count >= maxResults * 3 { return }
            if i == n {
                results.append((path, cost))
                return
            }
            for (j, c, t) in options[i] where cost + c + minCost[j] <= limit {
                path.append(t)
                dfs(j, cost + c)
                path.removeLast()
            }
        }
        dfs(0, 0)
        results.sort { $0.1 < $1.1 }
        return Array(results.prefix(maxResults))
    }

    // MARK: 候选

    func candidates(for segs: [Segmentation], user: UserLexicon?, limit: Int = 240) -> [Candidate] {
        struct Scored {
            var cand: Candidate
            var tier: Int
            var score: Float
        }
        var best: [String: Scored] = [:]

        func add(_ c: Candidate, tier: Int, score: Float) {
            let key = c.text + "#\(c.consumed)"
            if let old = best[key], old.tier < tier || (old.tier == tier && old.score >= score) { return }
            best[key] = Scored(cand: c, tier: tier, score: score)
        }

        var lookupCache: [String: [(Int, Float)]] = [:]
        func cachedLookup(_ tokens: ArraySlice<Token>) -> [(Int, Float)] {
            let key = tokens.map { t in "\(t.end):\(t.prefix ?? "")" }.joined(separator: "|") + "@\(tokens.startIndex)"
            if let hit = lookupCache[key] { return hit }
            let r = lookup(tokens)
            lookupCache[key] = r
            return r
        }

        // 整句
        if let first = segs.first, first.tokens.count >= 2,
           let s = sentence(first.tokens, user: user, lookup: cachedLookup) {
            add(s, tier: -1, score: 0)
        }

        for seg in segs {
            let n = seg.tokens.count
            guard n > 0 else { continue }
            for k in stride(from: min(n, PinyinIndex.maxWordSyllables), through: 1, by: -1) {
                let slice = seg.tokens[0 ..< k]
                let consumed = seg.tokens[k - 1].end
                let tier = k == n ? 0 : 100 - k
                for (e, pen) in cachedLookup(slice) {
                    let text = dict.texts[e]
                    let syl = Array(dict.syllables(of: e))
                    let boost = user?.boost(text: text, syllables: syl) ?? 0
                    let score = dict.scores[e] + boost - pen - seg.penalty
                    add(Candidate(text: text, consumed: consumed, syllables: syl, kind: .word), tier: tier, score: score)
                }
                if let user {
                    for w in user.phrases(matching: slice, index: self) {
                        let score = -14 + user.boost(text: w.text, syllables: w.syllables) - seg.penalty
                        add(Candidate(text: w.text, consumed: consumed, syllables: w.syllables, kind: .user), tier: tier, score: score)
                    }
                }
            }
        }

        let sorted = best.values.sorted {
            $0.tier != $1.tier ? $0.tier < $1.tier : $0.score > $1.score
        }
        return sorted.prefix(limit).map(\.cand)
    }

    /// 动态规划组整句
    private func sentence(_ tokens: [Token], user: UserLexicon?,
                          lookup: (ArraySlice<Token>) -> [(Int, Float)]) -> Candidate? {
        let n = tokens.count
        let wordPenalty: Float = 3
        var bestScore = [Float](repeating: -.infinity, count: n + 1)
        var back = [(Int, String, [UInt16])](repeating: (0, "", []), count: n + 1)
        bestScore[0] = 0
        for i in 1 ... n {
            for j in max(0, i - 6) ..< i where bestScore[j].isFinite {
                var bestWord: (String, [UInt16], Float)?
                for (e, pen) in lookup(tokens[j ..< i]) {
                    let syl = Array(dict.syllables(of: e))
                    let s = dict.scores[e] + (user?.boost(text: dict.texts[e], syllables: syl) ?? 0) - pen
                    if bestWord == nil || s > bestWord!.2 { bestWord = (dict.texts[e], syl, s) }
                }
                if let user, i - j >= 2 {
                    for w in user.phrases(matching: tokens[j ..< i], index: self) {
                        let s = -14 + user.boost(text: w.text, syllables: w.syllables)
                        if bestWord == nil || s > bestWord!.2 { bestWord = (w.text, w.syllables, s) }
                    }
                }
                guard let w = bestWord else { continue }
                let total = bestScore[j] + w.2 - wordPenalty
                if total > bestScore[i] {
                    bestScore[i] = total
                    back[i] = (j, w.0, w.1)
                }
            }
        }
        guard bestScore[n].isFinite else { return nil }
        var parts: [(String, [UInt16])] = []
        var i = n
        while i > 0 {
            parts.append((back[i].1, back[i].2))
            i = back[i].0
        }
        parts.reverse()
        guard parts.count >= 2 else { return nil }
        return Candidate(text: parts.map(\.0).joined(),
                         consumed: tokens[n - 1].end,
                         syllables: parts.flatMap(\.1),
                         kind: .sentence)
    }
}

/// 模糊音：z=zh c=ch s=sh l=n an=ang en=eng in=ing
enum FuzzyPinyin {
    static func variants(of s: String) -> [String] {
        var initials: [(String, String)] = []
        for (a, b) in [("zh", "z"), ("ch", "c"), ("sh", "s")] {
            if s.hasPrefix(a) { initials.append((a, b)); break }
            if s.hasPrefix(b) { initials.append((b, a)); break }
        }
        if s.hasPrefix("l") { initials.append(("l", "n")) } else if s.hasPrefix("n") { initials.append(("n", "l")) }

        var out: [String] = []
        func swapFinal(_ x: String) -> String? {
            for (a, b) in [("ang", "an"), ("eng", "en"), ("ing", "in")] {
                if x.hasSuffix(a) { return String(x.dropLast(a.count)) + b }
            }
            for (a, b) in [("an", "ang"), ("en", "eng"), ("in", "ing")] {
                if x.hasSuffix(a) { return String(x.dropLast(a.count)) + b }
            }
            return nil
        }
        var bases = [s]
        for (a, b) in initials {
            let v = b + s.dropFirst(a.count)
            bases.append(v)
            out.append(v)
        }
        for b in bases {
            if let v = swapFinal(b) { out.append(v) }
        }
        return out
    }
}
