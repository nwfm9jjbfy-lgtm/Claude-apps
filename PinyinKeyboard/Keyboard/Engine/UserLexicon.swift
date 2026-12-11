import Foundation

/// 用户词库：记录选过的词（调整排序）、自己组的新词、以及上下文（用于联想）。
/// 只保存在键盘自己的容器里，不会上传。
final class UserLexicon {
    struct Phrase {
        var text: String
        var syllables: [UInt16]
        var count: Int
    }

    private struct Stored: Codable {
        var words: [String: Int] = [:]      // "词|音节 音节" -> 次数
        var phrases: [String: Int] = [:]    // 自造词，格式同上
        var bigrams: [String: [String: Int]] = [:]
    }

    private let dict: PinyinDictionary
    private let fileURL: URL?
    private var stored = Stored()
    private var phraseList: [Phrase] = []
    private var dirty = false

    private static let maxWords = 6000
    private static let maxBigramKeys = 3000

    init(dict: PinyinDictionary, fileURL: URL?) {
        self.dict = dict
        self.fileURL = fileURL
        if let url = fileURL, let data = try? Data(contentsOf: url),
           let s = try? JSONDecoder().decode(Stored.self, from: data) {
            stored = s
        }
        rebuildPhrases()
    }

    static func defaultURL() -> URL? {
        let fm = FileManager.default
        guard let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("user_lexicon.json")
    }

    private func key(_ text: String, _ syllables: [UInt16]) -> String {
        text + "|" + syllables.map { dict.syllables[Int($0)] }.joined(separator: " ")
    }

    private func rebuildPhrases() {
        phraseList = stored.phrases.compactMap { k, count in
            let parts = k.split(separator: "|", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            let ids = parts[1].split(separator: " ").compactMap { dict.syllableID(String($0)) }
            guard !ids.isEmpty, ids.count == parts[0].count else { return nil }
            return Phrase(text: String(parts[0]), syllables: ids, count: count)
        }
    }

    // MARK: 查询

    func boost(text: String, syllables: [UInt16]) -> Float {
        let k = key(text, syllables)
        let c = (stored.words[k] ?? 0) + (stored.phrases[k] ?? 0)
        return c == 0 ? 0 : Float(log(Double(1 + c))) * 2.2 + 1.5
    }

    func phrases(matching tokens: ArraySlice<Token>, index: PinyinIndex) -> [Phrase] {
        guard !phraseList.isEmpty else { return [] }
        return phraseList.filter { p in
            guard p.syllables.count == tokens.count else { return false }
            var j = tokens.startIndex
            for s in p.syllables {
                guard index.match(s, tokens[j]) != nil else { return false }
                j += 1
            }
            return true
        }
    }

    func nextWords(after text: String) -> [String] {
        guard let m = stored.bigrams[text] else { return [] }
        return m.sorted { $0.value > $1.value }.map(\.key)
    }

    var wordCount: Int { stored.words.count + stored.phrases.count }

    // MARK: 学习

    /// 选中了词库里的词
    func learn(text: String, syllables: [UInt16]) {
        guard !text.isEmpty, syllables.count == text.count else { return }
        stored.words[key(text, syllables), default: 0] += 1
        trim()
        dirty = true
    }

    /// 分几次选出来的新词
    func learnPhrase(text: String, syllables: [UInt16]) {
        guard text.count >= 2, text.count <= 8, syllables.count == text.count else { return }
        let k = key(text, syllables)
        if stored.phrases[k] == nil {
            stored.phrases[k] = 1
            rebuildPhrases()
        } else {
            stored.phrases[k]! += 1
            if let i = phraseList.firstIndex(where: { $0.text == text }) { phraseList[i].count += 1 }
        }
        trim()
        dirty = true
    }

    func learnSequence(previous: String, next: String) {
        guard !previous.isEmpty, !next.isEmpty, previous != next else { return }
        stored.bigrams[previous, default: [:]][next, default: 0] += 1
        if stored.bigrams.count > UserLexicon.maxBigramKeys {
            stored.bigrams = Dictionary(uniqueKeysWithValues: stored.bigrams
                .sorted { $0.value.values.reduce(0, +) > $1.value.values.reduce(0, +) }
                .prefix(UserLexicon.maxBigramKeys * 3 / 4)
                .map { ($0.key, $0.value) })
        }
        dirty = true
    }

    private func trim() {
        if stored.words.count > UserLexicon.maxWords {
            stored.words = Dictionary(uniqueKeysWithValues: stored.words
                .sorted { $0.value > $1.value }.prefix(UserLexicon.maxWords * 3 / 4).map { ($0.key, $0.value) })
        }
        if stored.phrases.count > UserLexicon.maxWords {
            stored.phrases = Dictionary(uniqueKeysWithValues: stored.phrases
                .sorted { $0.value > $1.value }.prefix(UserLexicon.maxWords * 3 / 4).map { ($0.key, $0.value) })
            rebuildPhrases()
        }
    }

    func save() {
        guard dirty, let url = fileURL else { return }
        dirty = false
        let snapshot = stored
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    func clear() {
        stored = Stored()
        phraseList = []
        dirty = true
        save()
    }
}
