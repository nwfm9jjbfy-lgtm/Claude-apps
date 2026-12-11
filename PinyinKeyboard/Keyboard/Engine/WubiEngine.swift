import Foundation

/// 五笔 86 码表，每行 “编码<TAB>词<TAB>权重”，按编码排序
final class WubiTable {
    private(set) var codes: [String] = []
    private(set) var words: [String] = []
    private(set) var weights: [Int32] = []

    init(url: URL) throws {
        let data = try Data(contentsOf: url)
        parse(String(decoding: data, as: UTF8.self))
    }

    init(text: String) { parse(text) }

    private func parse(_ text: String) {
        codes.reserveCapacity(90000)
        words.reserveCapacity(90000)
        weights.reserveCapacity(90000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard parts.count >= 2 else { continue }
            codes.append(String(parts[0]))
            words.append(String(parts[1]))
            weights.append(parts.count > 2 ? Int32(parts[2]) ?? 0 : 0)
        }
    }

    /// 第一个编码 >= code 的位置
    private func lowerBound(_ code: String) -> Int {
        var lo = 0, hi = codes.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if codes[mid] < code { lo = mid + 1 } else { hi = mid }
        }
        return lo
    }

    struct Match {
        var word: String
        var code: String
        var weight: Int32
    }

    /// 编码完全相同的词，按权重排序
    func exact(_ code: String) -> [Match] {
        var i = lowerBound(code)
        var out: [Match] = []
        while i < codes.count, codes[i] == code {
            out.append(Match(word: words[i], code: codes[i], weight: weights[i]))
            i += 1
        }
        return out.sorted { $0.weight > $1.weight }
    }

    /// 以 code 开头但更长的编码（逐码提示）
    func completions(_ code: String, limit: Int) -> [Match] {
        var i = lowerBound(code)
        var out: [Match] = []
        while i < codes.count, codes[i].hasPrefix(code) {
            if codes[i] != code { out.append(Match(word: words[i], code: codes[i], weight: weights[i])) }
            i += 1
        }
        // 短编码优先，再按权重
        out.sort { $0.code.count != $1.code.count ? $0.code.count < $1.code.count : $0.weight > $1.weight }
        return Array(out.prefix(limit))
    }

    func hasPrefix(_ code: String) -> Bool {
        let i = lowerBound(code)
        return i < codes.count && codes[i].hasPrefix(code)
    }
}
