import Foundation

/// 词库等资源。第一次使用时在后台加载，之后常驻内存。
final class EngineResources {
    let dict: PinyinDictionary
    let user: UserLexicon
    private let wubiURL: URL?
    private var _letters: PinyinIndex?
    private var _t9: PinyinIndex?
    private var _wubi: WubiTable?

    init(dict: PinyinDictionary, user: UserLexicon, wubiURL: URL?) {
        self.dict = dict
        self.user = user
        self.wubiURL = wubiURL
    }

    var letters: PinyinIndex {
        if let i = _letters { return i }
        let i = PinyinIndex(dict: dict, alphabet: .letters)
        _letters = i
        return i
    }

    var t9: PinyinIndex {
        if let i = _t9 { return i }
        let i = PinyinIndex(dict: dict, alphabet: .t9)
        _t9 = i
        return i
    }

    var wubi: WubiTable? {
        if let w = _wubi { return w }
        guard let url = wubiURL else { return nil }
        _wubi = try? WubiTable(url: url)
        return _wubi
    }

    /// 提前建好当前方案需要的索引（可在后台线程调用一次）
    func warmUp(for scheme: InputScheme) {
        switch scheme {
        case .pinyin9: _ = t9
        case .wubi86: _ = wubi
        default: _ = letters
        }
    }

    static func loadFromBundle(_ bundle: Bundle = .main) -> EngineResources? {
        guard let url = bundle.url(forResource: "pinyin_dict", withExtension: "txt"),
              let dict = try? PinyinDictionary(url: url) else { return nil }
        let user = UserLexicon(dict: dict, fileURL: UserLexicon.defaultURL())
        return EngineResources(dict: dict, user: user,
                               wubiURL: bundle.url(forResource: "wubi86", withExtension: "txt"))
    }
}

/// 输入状态：保存当前的编码、已经选了的部分，计算候选词。与界面无关。
final class InputSession {
    enum Unit: Equatable {
        /// 字母（26 键 / 双拼 / 五笔）或数字（九宫格）
        case key(UInt8)
        /// 分词符 '
        case separator
        /// 九宫格里选定的拼音
        case pinned(ids: [UInt16], spelling: String, keys: [UInt8])
    }

    struct Selection {
        var text: String
        var syllables: [UInt16]
        var units: [Unit]
    }

    let resources: EngineResources
    var scheme: InputScheme = .pinyin26 {
        didSet { if scheme != oldValue { reset() } }
    }
    var fuzzy = false
    var learning = true
    var wubiAutoCommit = true

    private(set) var units: [Unit] = []
    private(set) var selections: [Selection] = []
    private(set) var candidates: [Candidate] = []
    private(set) var composition = ""
    /// 九宫格左侧的拼音选择
    private(set) var t9Choices: [(spelling: String, length: Int, ids: [UInt16])] = []
    /// 当前最优切分（用于云输入）
    private var bestTokens: [Token] = []

    init(resources: EngineResources) {
        self.resources = resources
    }

    var isComposing: Bool { !units.isEmpty || !selections.isEmpty }

    private var dict: PinyinDictionary { resources.dict }

    private var shuangpin: ShuangpinScheme? {
        switch scheme {
        case .shuangpinXiaohe: return .xiaohe
        case .shuangpinZiranma: return .ziranma
        default: return nil
        }
    }

    // MARK: 输入

    /// 输入一个键。返回需要直接上屏的文字（例如五笔自动上屏）。
    @discardableResult
    func input(key: Character) -> String? {
        guard let ascii = key.lowercased().first?.asciiValue else { return nil }
        if units.count >= 48 { return nil }

        if scheme == .wubi86 {
            return wubiInput(ascii)
        }
        if scheme == .pinyin9, ascii == UInt8(ascii: "1") {
            inputSeparator()
            return nil
        }
        units.append(.key(ascii))
        update()
        return nil
    }

    func inputSeparator() {
        guard scheme != .wubi86, let last = units.last, last != .separator else { return }
        units.append(.separator)
        update()
    }

    func deleteBackward() {
        if let last = units.popLast() {
            if case let .pinned(_, _, keys) = last {
                units.append(contentsOf: keys.map { .key($0) })
            }
        } else if let sel = selections.popLast() {
            units = sel.units
        }
        update()
    }

    func reset() {
        units = []
        selections = []
        candidates = []
        composition = ""
        t9Choices = []
        bestTokens = []
    }

    /// 回车：原样输出字母
    func commitRaw() -> String {
        var s = selections.map(\.text).joined()
        for u in units {
            switch u {
            case let .key(c): s.append(Character(Unicode.Scalar(c)))
            case .separator: s.append(scheme == .pinyin9 ? "'" : "'")
            case let .pinned(_, spelling, _): s += spelling
            }
        }
        reset()
        return s
    }

    /// 空格：选第一个候选
    func commitFirst() -> String? {
        guard isComposing else { return nil }
        if candidates.isEmpty { return commitRaw() }
        return select(at: 0)
    }

    /// 选择候选。全部选完时返回要上屏的文字。
    func select(at index: Int) -> String? {
        guard candidates.indices.contains(index) else { return nil }
        return select(candidates[index])
    }

    func select(_ c: Candidate) -> String? {
        if scheme == .wubi86 {
            reset()
            return c.text
        }
        let consumed = min(c.consumed, units.count)
        if consumed >= units.count || c.consumed <= 0 {
            let all = selections + [Selection(text: c.text, syllables: c.syllables, units: units)]
            let text = all.map(\.text).joined()
            if learning {
                let syl = all.flatMap(\.syllables)
                if all.count == 1 {
                    if c.kind == .word || c.kind == .user {
                        resources.user.learn(text: c.text, syllables: c.syllables)
                    } else if c.kind == .sentence || c.kind == .cloud {
                        let s = c.syllables.isEmpty ? readings(of: c.text) : c.syllables
                        if let s { resources.user.learnPhrase(text: c.text, syllables: s) }
                    }
                } else {
                    for sel in all where sel.text.count == sel.syllables.count {
                        resources.user.learn(text: sel.text, syllables: sel.syllables)
                    }
                    if syl.count == text.count { resources.user.learnPhrase(text: text, syllables: syl) }
                }
                resources.user.save()
            }
            reset()
            return text
        }
        let taken = Array(units[0 ..< consumed])
        units.removeFirst(consumed)
        while units.first == .separator { units.removeFirst() }
        selections.append(Selection(text: c.text, syllables: c.syllables, units: taken))
        update()
        return nil
    }

    private func readings(of text: String) -> [UInt16]? {
        var out: [UInt16] = []
        for ch in text {
            guard let r = dict.charReading[ch] else { return nil }
            out.append(r)
        }
        return out
    }

    /// 九宫格：选定左侧的某个拼音
    func pinT9(_ index: Int) {
        guard scheme == .pinyin9, t9Choices.indices.contains(index),
              let start = units.firstIndex(where: { if case .key = $0 { return true }; return false })
        else { return }
        let choice = t9Choices[index]
        let end = start + choice.length
        guard end <= units.count else { return }
        let keys: [UInt8] = units[start ..< end].compactMap { if case let .key(k) = $0 { return k }; return nil }
        units.replaceSubrange(start ..< end, with: [.pinned(ids: choice.ids, spelling: choice.spelling, keys: keys)])
        update()
    }

    // MARK: 云输入

    /// 发给云输入的拼音（只在 26 键和双拼下可用）
    var cloudQuery: String? {
        guard !units.isEmpty, scheme != .wubi86, scheme != .pinyin9 else { return nil }
        let spell = bestTokens.map { t -> String in
            if let p = t.prefix, t.isPartial || t.ids.isEmpty { return p }
            if let id = t.ids.first { return dict.syllables[Int(id)] }
            return t.prefix ?? ""
        }
        guard spell.count >= 2 else { return nil }
        return spell.joined(separator: "'")
    }

    /// 把云输入结果插到第二位
    func mergeCloud(_ texts: [String], forQuery query: String) {
        guard cloudQuery == query, let first = texts.first, !first.isEmpty else { return }
        if candidates.prefix(3).contains(where: { $0.text == first }) { return }
        let c = Candidate(text: first, consumed: units.count, syllables: readings(of: first) ?? [], kind: .cloud)
        candidates.insert(c, at: min(1, candidates.count))
    }

    // MARK: 计算候选

    private func update() {
        bestTokens = []
        t9Choices = []
        if units.isEmpty {
            candidates = []
            composition = selections.map(\.text).joined()
            return
        }
        switch scheme {
        case .wubi86: updateWubi()
        case .pinyin9: updatePinyin(index: resources.t9)
        case .shuangpinXiaohe, .shuangpinZiranma: updateShuangpin()
        default: updatePinyin(index: resources.letters)
        }
        if candidates.isEmpty {
            // 没有匹配的词：给一个原样输出的候选
            let raw = units.compactMap { u -> String? in
                if case let .key(k) = u { return String(Character(Unicode.Scalar(k))) }
                if case let .pinned(_, s, _) = u { return s }
                return nil
            }.joined()
            candidates = [Candidate(text: raw, consumed: units.count, kind: .english)]
        }
    }

    private func updatePinyin(index: PinyinIndex) {
        // 按分词符和九宫格已选拼音切成几段
        enum Part {
            case code([UInt8], base: Int)
            case fixed(Token)
        }
        var parts: [Part] = []
        var buf: [UInt8] = []
        var bufStart = 0
        for (i, u) in units.enumerated() {
            switch u {
            case let .key(k):
                if buf.isEmpty { bufStart = i }
                buf.append(k)
            case .separator:
                if !buf.isEmpty { parts.append(.code(buf, base: bufStart)); buf = [] }
            case let .pinned(ids, _, _):
                if !buf.isEmpty { parts.append(.code(buf, base: bufStart)); buf = [] }
                parts.append(.fixed(Token(ids: ids, prefix: nil, end: i + 1)))
            }
        }
        if !buf.isEmpty { parts.append(.code(buf, base: bufStart)) }

        var prefixTokens: [Token] = []
        var segs: [Segmentation] = []
        var failed = false
        let endsWithSeparator = units.last == .separator
        for (pi, part) in parts.enumerated() {
            let isLast = pi == parts.count - 1
            switch part {
            case let .fixed(t):
                prefixTokens.append(t)
                if isLast { segs = [Segmentation(tokens: prefixTokens, penalty: 0)] }
            case let .code(code, base):
                let results = index.segment(code, base: base, isFinal: isLast && !endsWithSeparator,
                                            fuzzy: fuzzy, maxResults: isLast ? 6 : 1)
                guard let best = results.first else { failed = true; break }
                if isLast {
                    segs = results.map { Segmentation(tokens: prefixTokens + $0.0, penalty: ($0.1 - best.1) * 4) }
                } else {
                    prefixTokens += best.0
                }
            }
            if failed { break }
        }

        if failed || segs.isEmpty {
            candidates = []
            composition = selections.map(\.text).joined() + rawDisplay(units)
            if scheme == .pinyin9 { t9Choices = computeT9Choices(index: index) }
            return
        }
        bestTokens = segs[0].tokens
        candidates = index.candidates(for: segs, user: learning ? resources.user : nil)
        composition = selections.map(\.text).joined() + display(tokens: bestTokens, index: index)
        if scheme == .pinyin9 { t9Choices = computeT9Choices(index: index) }
    }

    private func rawDisplay(_ units: [Unit]) -> String {
        units.map { u -> String in
            switch u {
            case let .key(k): return String(Character(Unicode.Scalar(k)))
            case .separator: return "'"
            case let .pinned(_, s, _): return s
            }
        }.joined()
    }

    private func display(tokens: [Token], index: PinyinIndex) -> String {
        if index.alphabet == .letters {
            // 26 键：显示原来的字母，在音节之间加 '
            var out = ""
            var pos = 0
            for (i, t) in tokens.enumerated() {
                if i > 0 { out += "'" }
                while pos < t.end {
                    switch units[pos] {
                    case let .key(k): out.append(Character(Unicode.Scalar(k)))
                    case let .pinned(_, s, _): out += s
                    case .separator: break
                    }
                    pos += 1
                }
            }
            return out
        }
        // 九宫格：用第一个候选的读音显示，剩下的显示数字
        var parts: [String] = []
        let first = candidates.first
        var start = 0
        for (i, t) in tokens.enumerated() {
            if let c = first, c.kind != .english, i < c.syllables.count {
                let spelling = dict.syllables[Int(c.syllables[i])]
                // 还没打完的音节只显示已经按下的长度
                let keyCount = units[start ..< t.end].filter { if case .key = $0 { return true }; return false }.count
                parts.append(keyCount > 0 && spelling.count > keyCount ? String(spelling.prefix(keyCount)) : spelling)
            } else if case let .pinned(_, s, _)? = units.indices.contains(t.end - 1) ? units[t.end - 1] : nil {
                parts.append(s)
            } else {
                let keys = units[start ..< t.end].compactMap { u -> Character? in
                    if case let .key(k) = u { return Character(Unicode.Scalar(k)) }
                    return nil
                }
                parts.append(String(keys))
            }
            start = t.end
        }
        return parts.joined(separator: "'")
    }

    private func computeT9Choices(index: PinyinIndex) -> [(spelling: String, length: Int, ids: [UInt16])] {
        guard let start = units.firstIndex(where: { if case .key = $0 { return true }; return false }) else { return [] }
        var run: [UInt8] = []
        var i = start
        while i < units.count, case let .key(k) = units[i] {
            run.append(k)
            i += 1
        }
        var out: [(String, Int, [UInt16])] = []
        var seen = Set<String>()
        for len in stride(from: min(6, run.count), through: 1, by: -1) {
            let code = String(decoding: run[0 ..< len], as: UTF8.self)
            guard let ids = index.fullCodeIDs[code] else { continue }
            let sorted = ids.sorted { syllableWeight($0) > syllableWeight($1) }
            for id in sorted {
                let s = dict.syllables[Int(id)]
                if seen.insert(s).inserted { out.append((s, len, [id])) }
            }
        }
        // 第一个键的单个字母（作为声母）
        if let first = run.first, let letters = KeyAlphabet.t9Letters[Character(Unicode.Scalar(first))] {
            for ch in letters {
                let s = String(ch)
                guard !seen.contains(s) else { continue }
                let ids = dict.syllables.indices.filter { dict.syllables[$0].hasPrefix(s) }.map { UInt16($0) }
                if !ids.isEmpty { out.append((s, 1, ids)) }
            }
        }
        return out
    }

    private var sylWeights: [Float]?
    private func syllableWeight(_ id: UInt16) -> Float {
        if sylWeights == nil {
            var w = [Float](repeating: -100, count: dict.syllables.count)
            for e in 0 ..< dict.count where dict.sylCount[e] == 1 {
                let s = Int(dict.sylFlat[Int(dict.sylStart[e])])
                w[s] = max(w[s], dict.scores[e])
            }
            sylWeights = w
        }
        return sylWeights![Int(id)]
    }

    // MARK: 双拼

    private func updateShuangpin() {
        guard let sp = shuangpin else { return }
        let index = resources.letters
        var tokens: [Token] = []
        var pending: (UInt8, Int)?
        var failed = false
        var displayParts: [String] = []

        func flushPartial(isFinal: Bool) {
            guard let (k, pos) = pending else { return }
            let initial = sp.pendingInitial(Character(Unicode.Scalar(k)))
            tokens.append(Token(ids: [], prefix: initial, end: pos + 1))
            displayParts.append(initial)
            pending = nil
        }

        for (i, u) in units.enumerated() {
            switch u {
            case let .key(k):
                if let (k1, _) = pending {
                    let a = Character(Unicode.Scalar(k1)), b = Character(Unicode.Scalar(k))
                    var spellings = sp.decode(a, b) { index.dict.syllableID($0) != nil }
                    if fuzzy {
                        for s in spellings { spellings += FuzzyPinyin.variants(of: s).filter { index.dict.syllableID($0) != nil } }
                    }
                    let ids = spellings.compactMap { index.dict.syllableID($0) }
                    if ids.isEmpty { failed = true }
                    tokens.append(Token(ids: ids, prefix: nil, end: i + 1))
                    displayParts.append(spellings.first ?? String([a, b]))
                    pending = nil
                } else {
                    pending = (k, i)
                }
            case .separator:
                flushPartial(isFinal: false)
            case .pinned:
                break
            }
        }
        flushPartial(isFinal: true)

        composition = selections.map(\.text).joined() + displayParts.joined(separator: "'")
        guard !failed, !tokens.isEmpty else {
            candidates = []
            return
        }
        bestTokens = tokens
        candidates = index.candidates(for: [Segmentation(tokens: tokens, penalty: 0)],
                                      user: learning ? resources.user : nil)
    }

    // MARK: 五笔

    private var wubiCode: String {
        String(decoding: units.compactMap { if case let .key(k) = $0 { return k }; return nil }, as: UTF8.self)
    }

    private func wubiInput(_ k: UInt8) -> String? {
        guard k >= UInt8(ascii: "a"), k <= UInt8(ascii: "z") else { return nil }
        guard let table = resources.wubi else { return nil }
        var committed: String?
        let newCode = wubiCode + String(Character(Unicode.Scalar(k)))
        if units.count >= 4 || (!units.isEmpty && !table.hasPrefix(newCode)) {
            // 满四码或者空码：先把当前第一个候选上屏
            if let first = candidates.first, first.kind == .wubi {
                committed = first.text
                reset()
            } else if units.count >= 4 {
                reset()
            }
        }
        units.append(.key(k))
        updateWubi()
        if wubiAutoCommit, units.count == 4 {
            let exact = candidates.filter { $0.kind == .wubi }
            if exact.count == 1 {
                committed = (committed ?? "") + exact[0].text
                reset()
            }
        }
        return committed
    }

    private func updateWubi() {
        guard let table = resources.wubi else { candidates = []; return }
        let code = wubiCode
        composition = code
        var list: [Candidate] = table.exact(code).map {
            Candidate(text: $0.word, consumed: units.count, kind: .wubi)
        }
        var seen = Set(list.map(\.text))
        for m in table.completions(code, limit: 60) where seen.insert(m.word).inserted {
            list.append(Candidate(text: m.word, consumed: units.count, kind: .wubi,
                                  comment: String(m.code.dropFirst(code.count))))
        }
        // 只有提示码的词不能直接用空格上屏，放在有完整编码的词后面
        candidates = list.map { c in
            var c = c
            if c.comment != nil { c.kind = .word }
            return c
        }
    }
}
