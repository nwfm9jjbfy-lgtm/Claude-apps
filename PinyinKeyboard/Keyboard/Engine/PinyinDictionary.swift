import Foundation

/// 拼音词库：从 pinyin_dict.txt 读取，每行 “词<TAB>词频<TAB>拼音”。
/// 为了省内存，所有词条的音节放在一个连续数组里。
final class PinyinDictionary {
    private(set) var syllables: [String] = []
    private(set) var syllableIDs: [String: UInt16] = [:]

    private(set) var texts: [String] = []
    /// ln(词频 / 总词频)
    private(set) var scores: [Float] = []
    private(set) var sylStart: [Int32] = []
    private(set) var sylCount: [UInt8] = []
    private(set) var sylFlat: [UInt16] = []

    /// 多字词按首字分组，用于联想
    private(set) var phrasesByFirstChar: [Character: [Int32]] = [:]
    /// 每个字最常用的读音
    private(set) var charReading: [Character: UInt16] = [:]

    var count: Int { texts.count }

    init(url: URL) throws {
        let data = try Data(contentsOf: url)
        parse(data)
    }

    init(text: String) {
        parse(Data(text.utf8))
    }

    func syllables(of entry: Int) -> ArraySlice<UInt16> {
        let start = Int(sylStart[entry])
        return sylFlat[start ..< start + Int(sylCount[entry])]
    }

    func spelling(of entry: Int) -> String {
        syllables(of: entry).map { syllables[Int($0)] }.joined(separator: " ")
    }

    func syllableID(_ spelling: String) -> UInt16? { syllableIDs[spelling] }

    private func intern(_ s: String) -> UInt16 {
        if let id = syllableIDs[s] { return id }
        let id = UInt16(syllables.count)
        syllables.append(s)
        syllableIDs[s] = id
        return id
    }

    private func parse(_ data: Data) {
        var freqs: [Double] = []
        texts.reserveCapacity(60000)
        freqs.reserveCapacity(60000)
        sylStart.reserveCapacity(60000)
        sylCount.reserveCapacity(60000)
        sylFlat.reserveCapacity(130000)

        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let bytes = raw.bindMemory(to: UInt8.self)
            let n = bytes.count
            var i = 0
            while i < n {
                // 第一列：词
                let wordStart = i
                while i < n, bytes[i] != 9, bytes[i] != 10 { i += 1 }
                guard i < n, bytes[i] == 9 else {
                    while i < n, bytes[i] != 10 { i += 1 }
                    i += 1
                    continue
                }
                let word = String(decoding: UnsafeBufferPointer(rebasing: bytes[wordStart ..< i]), as: UTF8.self)
                i += 1
                // 第二列：词频
                var freq: Double = 0
                while i < n, bytes[i] >= 48, bytes[i] <= 57 {
                    freq = freq * 10 + Double(bytes[i] - 48)
                    i += 1
                }
                while i < n, bytes[i] != 9, bytes[i] != 10 { i += 1 }
                if i < n, bytes[i] == 9 { i += 1 }
                // 第三列：拼音
                let start = Int32(sylFlat.count)
                var count: UInt8 = 0
                var sylBegin = i
                while i <= n {
                    let end = i == n || bytes[i] == 10 || bytes[i] == 13
                    if end || bytes[i] == 32 {
                        if i > sylBegin {
                            let s = String(decoding: UnsafeBufferPointer(rebasing: bytes[sylBegin ..< i]), as: UTF8.self)
                            sylFlat.append(intern(s))
                            count += 1
                        }
                        sylBegin = i + 1
                        if end { break }
                    }
                    i += 1
                }
                while i < n, bytes[i] != 10 { i += 1 }
                i += 1
                guard count > 0, !word.isEmpty else {
                    sylFlat.removeLast(Int(count))
                    continue
                }
                texts.append(word)
                freqs.append(max(freq, 1))
                sylStart.append(start)
                sylCount.append(count)
            }
        }

        let total = max(freqs.reduce(0, +), 1)
        scores = freqs.map { Float(log($0 / total)) }

        for e in 0 ..< texts.count {
            let text = texts[e]
            if sylCount[e] == 1, let ch = text.first {
                // 词库按词频从高到低排序，第一次出现的读音最常用
                if charReading[ch] == nil { charReading[ch] = sylFlat[Int(sylStart[e])] }
            } else if let ch = text.first {
                phrasesByFirstChar[ch, default: []].append(Int32(e))
            }
        }
    }
}
