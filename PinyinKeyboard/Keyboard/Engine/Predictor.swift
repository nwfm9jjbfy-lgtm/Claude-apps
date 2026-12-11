import Foundation

/// 离线联想：根据刚上屏的文字，从用户习惯和词库里找接下来可能输入的内容
final class Predictor {
    private let dict: PinyinDictionary
    private let user: UserLexicon

    init(dict: PinyinDictionary, user: UserLexicon) {
        self.dict = dict
        self.user = user
    }

    private static let fallback = ["的", "了", "是", "我", "你", "在", "不", "有", "这", "好", "吗", "，", "。", "！", "？"]

    func predict(after text: String, limit: Int = 24) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastChar = trimmed.last else { return [] }
        var out: [String] = []
        var seen = Set<String>()
        func add(_ s: String) {
            guard !s.isEmpty, out.count < limit, seen.insert(s).inserted else { return }
            out.append(s)
        }

        // 1. 用户自己的习惯
        let tails = [String(trimmed.suffix(4)), String(trimmed.suffix(3)), String(trimmed.suffix(2)), String(lastChar)]
        var seenTail = Set<String>()
        for tail in tails where seenTail.insert(tail).inserted {
            for w in user.nextWords(after: tail).prefix(6) { add(w) }
        }

        // 2. 词库里以这段文字开头的词，取剩下的部分（中国 → 中国人 → 人）
        for len in stride(from: min(4, trimmed.count), through: 1, by: -1) {
            let tail = String(trimmed.suffix(len))
            guard let first = tail.first, let bucket = dict.phrasesByFirstChar[first] else { continue }
            var matches: [(String, Float)] = []
            for e32 in bucket {
                let e = Int(e32)
                let t = dict.texts[e]
                if t.count > tail.count, t.hasPrefix(tail) {
                    matches.append((String(t.dropFirst(tail.count)), dict.scores[e]))
                }
            }
            matches.sort { $0.1 > $1.1 }
            for (s, _) in matches.prefix(len == 1 ? 14 : 10) { add(s) }
            if out.count >= limit { break }
        }

        // 3. 常用字和标点
        if isCJK(lastChar) {
            for s in Predictor.fallback { add(s) }
        }
        return out
    }

    private func isCJK(_ c: Character) -> Bool {
        guard let v = c.unicodeScalars.first?.value else { return false }
        return (0x4E00 ... 0x9FFF).contains(v)
    }
}
