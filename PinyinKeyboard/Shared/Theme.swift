import UIKit

/// 键盘皮肤
struct KeyboardTheme {
    let id: String
    let name: String
    let background: UIColor
    let key: UIColor
    let functionKey: UIColor
    let pressedKey: UIColor
    let text: UIColor
    let secondaryText: UIColor
    let accent: UIColor
    let accentText: UIColor
    let shadow: UIColor
    let candidateHighlight: UIColor

    static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha)
    }

    static let light = KeyboardTheme(
        id: "light", name: "经典浅色",
        background: rgb(0xD1D4DA), key: rgb(0xFFFFFF), functionKey: rgb(0xABB0BA),
        pressedKey: rgb(0xBFC3CB), text: rgb(0x111111), secondaryText: rgb(0x6B6F76),
        accent: rgb(0x2F7CF6), accentText: .white, shadow: rgb(0x898A8D),
        candidateHighlight: rgb(0x2F7CF6))

    static let dark = KeyboardTheme(
        id: "dark", name: "经典深色",
        background: rgb(0x2B2B2D), key: rgb(0x6B6B6D), functionKey: rgb(0x464648),
        pressedKey: rgb(0x8A8A8C), text: rgb(0xFFFFFF), secondaryText: rgb(0xB5B5B8),
        accent: rgb(0x3D8BFF), accentText: .white, shadow: rgb(0x111111),
        candidateHighlight: rgb(0x6DAEFF))

    static let mint = KeyboardTheme(
        id: "mint", name: "薄荷",
        background: rgb(0xCDEBDF), key: rgb(0xF6FFFB), functionKey: rgb(0x9FD4BF),
        pressedKey: rgb(0xB5E2D0), text: rgb(0x1E4D3C), secondaryText: rgb(0x4F8A73),
        accent: rgb(0x2BAE7E), accentText: .white, shadow: rgb(0x86B9A5),
        candidateHighlight: rgb(0x1B8F64))

    static let sakura = KeyboardTheme(
        id: "sakura", name: "樱花",
        background: rgb(0xF7D9E3), key: rgb(0xFFF7FA), functionKey: rgb(0xEDB2C6),
        pressedKey: rgb(0xF3C5D5), text: rgb(0x5A2236), secondaryText: rgb(0xA4627A),
        accent: rgb(0xE85A8A), accentText: .white, shadow: rgb(0xC9A0AF),
        candidateHighlight: rgb(0xD4416F))

    static let ocean = KeyboardTheme(
        id: "ocean", name: "深海",
        background: rgb(0x0E2236), key: rgb(0x1C3A57), functionKey: rgb(0x142C44),
        pressedKey: rgb(0x2B5278), text: rgb(0xE2F1FF), secondaryText: rgb(0x8DB3D6),
        accent: rgb(0x2FB3FF), accentText: rgb(0x04121F), shadow: rgb(0x050D16),
        candidateHighlight: rgb(0x5CC6FF))

    static let dusk = KeyboardTheme(
        id: "dusk", name: "暮光",
        background: rgb(0x2D1F3D), key: rgb(0x4A3560), functionKey: rgb(0x3A294D),
        pressedKey: rgb(0x654982), text: rgb(0xFBE9FF), secondaryText: rgb(0xC7A6DA),
        accent: rgb(0xFF8A5B), accentText: rgb(0x2D1F3D), shadow: rgb(0x150D1F),
        candidateHighlight: rgb(0xFFB08F))

    static let ink = KeyboardTheme(
        id: "ink", name: "水墨",
        background: rgb(0xEDE8DF), key: rgb(0xFAF7F1), functionKey: rgb(0xD5CDBF),
        pressedKey: rgb(0xE0D8CA), text: rgb(0x2B2722), secondaryText: rgb(0x7D7465),
        accent: rgb(0x2B2722), accentText: rgb(0xFAF7F1), shadow: rgb(0xB8AE9E),
        candidateHighlight: rgb(0xA23B2C))

    /// 跟随系统：底色透明，透出系统键盘的背景（iOS 26 的玻璃效果），按键为扁平样式
    static let systemLight = KeyboardTheme(
        id: "system", name: "跟随系统",
        background: .clear, key: rgb(0xFFFFFF), functionKey: rgb(0xFFFFFF),
        pressedKey: rgb(0xC9CDD3), text: rgb(0x000000), secondaryText: rgb(0x6B6F76),
        accent: rgb(0x0A84FF), accentText: .white, shadow: .clear,
        candidateHighlight: rgb(0x0A84FF))

    static let systemDark = KeyboardTheme(
        id: "system", name: "跟随系统",
        background: .clear, key: rgb(0x5B5B5F), functionKey: rgb(0x5B5B5F),
        pressedKey: rgb(0x7C7C80), text: rgb(0xFFFFFF), secondaryText: rgb(0xB0B0B5),
        accent: rgb(0x0A84FF), accentText: .white, shadow: .clear,
        candidateHighlight: rgb(0x5AB0FF))

    /// 面板等需要不透明底色的地方
    var solidBackground: UIColor {
        if background.cgColor.alpha >= 0.5 { return background }
        var white: CGFloat = 0
        text.getWhite(&white, alpha: nil)
        return white > 0.5 ? KeyboardTheme.rgb(0x2C2C2E) : KeyboardTheme.rgb(0xE4E6EA)
    }

    static let all: [KeyboardTheme] = [light, dark, mint, sakura, ocean, dusk, ink]

    /// 选择列表（包括“跟随系统”）
    static let choices: [(id: String, name: String)] =
        [("system", "跟随系统")] + all.map { ($0.id, $0.name) }

    static func resolve(id: String, dark isDark: Bool) -> KeyboardTheme {
        if id == "system" { return isDark ? .systemDark : .systemLight }
        return all.first { $0.id == id } ?? (isDark ? .dark : .light)
    }

    /// 有背景图时，按键做成半透明
    func withBackgroundImage() -> KeyboardTheme {
        KeyboardTheme(id: id, name: name, background: background,
                      key: key.withAlphaComponent(0.72),
                      functionKey: functionKey.withAlphaComponent(0.72),
                      pressedKey: pressedKey.withAlphaComponent(0.85),
                      text: text, secondaryText: secondaryText,
                      accent: accent.withAlphaComponent(0.9), accentText: accentText,
                      shadow: .clear, candidateHighlight: candidateHighlight)
    }
}
