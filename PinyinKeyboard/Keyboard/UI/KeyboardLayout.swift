import UIKit

enum KeyboardLayer: Equatable {
    case letters, numbers, symbols
}

enum KeyAction: Equatable {
    /// 输入字符（字母、数字、标点）
    case character(String)
    /// 九宫格数字键
    case t9(String)
    case shift
    case delete
    case space
    case returnKey
    case globe
    case layer(KeyboardLayer)
    /// 中 / 英切换
    case toggleLanguage
    /// 分词符 '
    case separator
    /// 九宫格：清空输入
    case clear
}

enum KeyStyle {
    case normal, function, accent
}

struct KeySpec {
    var action: KeyAction
    var label: String
    var hint: String? = nil
    var symbol: String? = nil
    var style: KeyStyle = .normal
    /// 在键盘区域中的位置，0~1
    var frame: CGRect = .zero
    /// 按下时显示放大气泡
    var popup: Bool = false
}

struct KeyboardLayoutSpec {
    var keys: [KeySpec]
    /// 九宫格左侧拼音列表的位置
    var listFrame: CGRect?
}

/// 生成各种键盘布局
struct LayoutContext {
    var scheme: InputScheme
    var chinese: Bool
    var layer: KeyboardLayer
    var shift: ShiftState
    var composing: Bool
    var needsGlobe: Bool
    var returnLabel: String
    var returnIsAccent: Bool
    var spaceLabel: String
}

enum ShiftState {
    case off, on, locked
}

enum LayoutBuilder {
    private static let row1 = Array("qwertyuiop")
    private static let row2 = Array("asdfghjkl")
    private static let row3 = Array("zxcvbnm")

    static func build(_ c: LayoutContext) -> KeyboardLayoutSpec {
        switch c.layer {
        case .numbers: return KeyboardLayoutSpec(keys: numbers(c), listFrame: nil)
        case .symbols: return KeyboardLayoutSpec(keys: symbols(c), listFrame: nil)
        case .letters:
            if c.chinese, c.scheme == .pinyin9 { return t9(c) }
            return KeyboardLayoutSpec(keys: letters(c), listFrame: nil)
        }
    }

    /// 把若干行（每行是 [(按键, 宽度)]）排成 0~1 的坐标。每行总宽 10 个单位，不足的居中。
    private static func arrange(_ rows: [[(KeySpec, CGFloat)]]) -> [KeySpec] {
        var out: [KeySpec] = []
        let rowCount = CGFloat(rows.count)
        for (r, row) in rows.enumerated() {
            let total = row.reduce(0) { $0 + $1.1 }
            var x = max(0, (10 - total) / 2)
            for (key, w) in row {
                var k = key
                k.frame = CGRect(x: x / 10, y: CGFloat(r) / rowCount, width: w / 10, height: 1 / rowCount)
                out.append(k)
                x += w
            }
        }
        return out
    }

    private static func shiftKey(_ c: LayoutContext) -> KeySpec {
        let symbol: String
        switch c.shift {
        case .off: symbol = "shift"
        case .on: symbol = "shift.fill"
        case .locked: symbol = "capslock.fill"
        }
        return KeySpec(action: .shift, label: "", symbol: symbol, style: c.shift == .off ? .function : .normal)
    }

    private static func deleteKey() -> KeySpec {
        KeySpec(action: .delete, label: "", symbol: "delete.left", style: .function)
    }

    /// 最下面一行
    private static func bottomRow(_ c: LayoutContext, layerKey: KeySpec, middleLeft: KeySpec?, middleRight: KeySpec?) -> [(KeySpec, CGFloat)] {
        var row: [(KeySpec, CGFloat)] = [(layerKey, 1.25)]
        if c.needsGlobe {
            row.append((KeySpec(action: .globe, label: "", symbol: "globe", style: .function), 1.1))
        }
        row.append((KeySpec(action: .toggleLanguage, label: c.chinese ? "中" : "英", hint: c.chinese ? "英" : "中", style: .function), 1.1))
        if let l = middleLeft { row.append((l, 1)) }
        let used = row.reduce(0) { $0 + $1.1 } + (middleRight == nil ? 0 : 1) + 2
        row.append((KeySpec(action: .space, label: c.spaceLabel), 10 - used))
        if let r = middleRight { row.append((r, 1)) }
        row.append((KeySpec(action: .returnKey, label: c.returnLabel, style: c.returnIsAccent ? .accent : .function), 2))
        return row
    }

    // MARK: 字母

    private static func letters(_ c: LayoutContext) -> [KeySpec] {
        let upper = !c.chinese && c.shift != .off || (c.chinese && c.shift != .off)
        let sp: ShuangpinScheme? = c.scheme == .shuangpinXiaohe ? .xiaohe : (c.scheme == .shuangpinZiranma ? .ziranma : nil)

        func letter(_ ch: Character) -> (KeySpec, CGFloat) {
            let s = String(ch)
            let hint = c.chinese ? sp?.hint(for: ch) : nil
            return (KeySpec(action: .character(s), label: upper ? s.uppercased() : s, hint: hint, popup: true), 1)
        }

        var rows: [[(KeySpec, CGFloat)]] = [
            row1.map(letter),
            row2.map(letter),
            [(shiftKey(c), 1.5)] + row3.map(letter) + [(deleteKey(), 1.5)],
        ]

        let layerKey = KeySpec(action: .layer(.numbers), label: "123", style: .function)
        if c.chinese {
            let left: KeySpec = (c.composing && c.scheme != .wubi86)
                ? KeySpec(action: .separator, label: "分词", hint: "'", style: .function)
                : KeySpec(action: .character("，"), label: "，", style: .function)
            rows.append(bottomRow(c, layerKey: layerKey, middleLeft: left,
                                  middleRight: KeySpec(action: .character("。"), label: "。", style: .function)))
        } else {
            rows.append(bottomRow(c, layerKey: layerKey, middleLeft: nil,
                                  middleRight: KeySpec(action: .character("."), label: ".", style: .function)))
        }
        return arrange(rows)
    }

    // MARK: 九宫格

    private static func t9(_ c: LayoutContext) -> KeyboardLayoutSpec {
        // 5 列：拼音列表 | 3 列数字键 | 功能键
        let colW: [CGFloat] = [1.2, 1, 1, 1, 1.2]
        let total = colW.reduce(0, +)
        var colX: [CGFloat] = [0]
        for w in colW { colX.append(colX.last! + w) }

        func frame(col: Int, row: Int, colSpan: Int = 1, rowSpan: Int = 1) -> CGRect {
            CGRect(x: colX[col] / total, y: CGFloat(row) / 4,
                   width: (colX[col + colSpan] - colX[col]) / total, height: CGFloat(rowSpan) / 4)
        }

        var keys: [KeySpec] = []
        func add(_ k: KeySpec, _ col: Int, _ row: Int, colSpan: Int = 1, rowSpan: Int = 1) {
            var k = k
            k.frame = frame(col: col, row: row, colSpan: colSpan, rowSpan: rowSpan)
            keys.append(k)
        }

        let digitKeys: [(String, String)] = [("2", "ABC"), ("3", "DEF"), ("4", "GHI"), ("5", "JKL"),
                                             ("6", "MNO"), ("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")]
        if c.composing {
            add(KeySpec(action: .separator, label: "分词", hint: "'", style: .normal), 1, 0)
        } else {
            add(KeySpec(action: .character("，"), label: "，。?!", style: .normal), 1, 0)
        }
        for (i, d) in digitKeys.enumerated() {
            let pos = i + 1
            add(KeySpec(action: .t9(d.0), label: d.1, hint: d.0), 1 + pos % 3, pos / 3)
        }
        add(deleteKey(), 4, 0)
        if c.composing {
            add(KeySpec(action: .clear, label: "重输", style: .function), 4, 1)
        } else {
            add(KeySpec(action: .character("。"), label: "。", style: .function), 4, 1)
        }
        add(KeySpec(action: .returnKey, label: c.returnLabel, style: c.returnIsAccent ? .accent : .function), 4, 2, rowSpan: 2)

        // 最下一行
        add(KeySpec(action: .layer(.numbers), label: "123", style: .function), 0, 3)
        add(KeySpec(action: .toggleLanguage, label: "中", hint: "英", style: .function), 1, 3)
        add(KeySpec(action: .space, label: c.spaceLabel), 2, 3, colSpan: 2)

        var listRows = 3
        if c.needsGlobe {
            add(KeySpec(action: .globe, label: "", symbol: "globe", style: .function), 0, 2)
            listRows = 2
        }
        return KeyboardLayoutSpec(keys: keys, listFrame: frame(col: 0, row: 0, rowSpan: listRows))
    }

    // MARK: 数字和符号

    private static func punctuationRows(_ c: LayoutContext, r1: [String], r2: [String], r3: [String], switchKey: KeySpec) -> [KeySpec] {
        func key(_ s: String, _ w: CGFloat = 1) -> (KeySpec, CGFloat) {
            (KeySpec(action: .character(s), label: s, popup: true), w)
        }
        let w3 = 7 / CGFloat(r3.count)
        var rows: [[(KeySpec, CGFloat)]] = [
            r1.map { key($0) },
            r2.map { key($0) },
            [(switchKey, 1.5)] + r3.map { key($0, w3) } + [(deleteKey(), 1.5)],
        ]
        let back = KeySpec(action: .layer(.letters), label: c.chinese ? "拼音" : "ABC", style: .function)
        var bottom: [(KeySpec, CGFloat)] = [(back, 1.25)]
        if c.needsGlobe {
            bottom.append((KeySpec(action: .globe, label: "", symbol: "globe", style: .function), 1.1))
        }
        let used = bottom.reduce(0) { $0 + $1.1 } + 2
        bottom.append((KeySpec(action: .space, label: c.spaceLabel), 10 - used))
        bottom.append((KeySpec(action: .returnKey, label: c.returnLabel, style: c.returnIsAccent ? .accent : .function), 2))
        rows.append(bottom)
        var keys = arrange(rows)
        if c.chinese, c.scheme != .english {
            // 返回键显示当前方案名
            if let i = keys.firstIndex(where: { $0.action == .layer(.letters) }) {
                keys[i].label = c.scheme.shortTitle
            }
        }
        return keys
    }

    private static func numbers(_ c: LayoutContext) -> [KeySpec] {
        let r1 = "1 2 3 4 5 6 7 8 9 0".split(separator: " ").map(String.init)
        let r2 = c.chinese
            ? ["-", "/", "：", "；", "（", "）", "¥", "@", "“", "”"]
            : ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""]
        let r3 = c.chinese ? ["。", "，", "、", "？", "！", "."] : [".", ",", "?", "!", "'"]
        return punctuationRows(c, r1: r1, r2: r2, r3: r3,
                               switchKey: KeySpec(action: .layer(.symbols), label: "#+=", style: .function))
    }

    private static func symbols(_ c: LayoutContext) -> [KeySpec] {
        let r1 = c.chinese
            ? ["【", "】", "｛", "｝", "#", "%", "^", "*", "+", "="]
            : ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="]
        let r2 = c.chinese
            ? ["_", "—", "\\", "|", "～", "《", "》", "&", "·", "€"]
            : ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"]
        let r3 = c.chinese ? ["…", "‘", "’", "「", "」", "~"] : [".", ",", "?", "!", "'"]
        return punctuationRows(c, r1: r1, r2: r2, r3: r3,
                               switchKey: KeySpec(action: .layer(.numbers), label: "123", style: .function))
    }
}
