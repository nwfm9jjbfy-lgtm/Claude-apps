import Foundation

/// 双拼方案：每两个键组成一个音节（声母键 + 韵母键）
struct ShuangpinScheme {
    let name: String
    /// 韵母键 -> 韵母（ü 写作 v）
    let finals: [Character: [String]]

    static let initials: [Character: String] = ["v": "zh", "i": "ch", "u": "sh"]

    static let xiaohe = ShuangpinScheme(name: "小鹤双拼", finals: [
        "a": ["a"], "b": ["in"], "c": ["ao"], "d": ["ai"], "e": ["e"], "f": ["en"],
        "g": ["eng"], "h": ["ang"], "i": ["i"], "j": ["an"], "k": ["ing", "uai"],
        "l": ["iang", "uang"], "m": ["ian"], "n": ["iao"], "o": ["uo", "o"], "p": ["ie"],
        "q": ["iu"], "r": ["uan", "van"], "s": ["iong", "ong"], "t": ["ue", "ve"], "u": ["u"],
        "v": ["ui", "v"], "w": ["ei"], "x": ["ia", "ua"], "y": ["un", "vn"], "z": ["ou"],
    ])

    static let ziranma = ShuangpinScheme(name: "自然码", finals: [
        "a": ["a"], "b": ["ou"], "c": ["iao"], "d": ["iang", "uang"], "e": ["e"], "f": ["en"],
        "g": ["eng"], "h": ["ang"], "i": ["i"], "j": ["an"], "k": ["ao"], "l": ["ai"],
        "m": ["ian"], "n": ["in"], "o": ["uo", "o"], "p": ["un", "vn"], "q": ["iu"],
        "r": ["uan", "van"], "s": ["iong", "ong"], "t": ["ue", "ve"], "u": ["u"],
        "v": ["ui", "v"], "w": ["ia", "ua"], "x": ["ie"], "y": ["ing", "uai"], "z": ["ei"],
    ])

    /// 键盘上显示的提示
    func hint(for key: Character) -> String? {
        var parts: [String] = []
        if let i = ShuangpinScheme.initials[key] { parts.append(i) }
        for f in finals[key] ?? [] where f != String(key) {
            parts.append(f.replacingOccurrences(of: "v", with: "ü"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    private static func normalize(initial: String, final f: String) -> String {
        var f = f
        if ["j", "q", "x", "y"].contains(initial) {
            if f == "v" { f = "u" }
            else if f.hasPrefix("v") { f = "u" + f.dropFirst() }
        } else if f == "ve" {
            f = "ue"
        } else if f.hasPrefix("v"), f != "v" {
            f = "u" + f.dropFirst()
        }
        return initial + f
    }

    /// 把一对按键解码成可能的音节
    func decode(_ k1: Character, _ k2: Character, valid: (String) -> Bool) -> [String] {
        var out: [String] = []
        func add(_ s: String) { if valid(s), !out.contains(s) { out.append(s) } }
        if k1 == "a" || k1 == "e" || k1 == "o" {
            // 零声母
            add(String([k1, k2]))
            if k1 == k2 { add(String(k1)) }
            for f in finals[k2] ?? [] where f.first == k1 { add(f) }
            return out
        }
        let initial = ShuangpinScheme.initials[k1] ?? String(k1)
        for f in finals[k2] ?? [] { add(ShuangpinScheme.normalize(initial: initial, final: f)) }
        return out
    }

    /// 单独一个键（还没按第二个键）时的声母
    func pendingInitial(_ k: Character) -> String {
        ShuangpinScheme.initials[k] ?? String(k)
    }
}
