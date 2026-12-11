import Foundation

/// 主 App 和键盘共用的设置。
///
/// 主 App 和开启了“完全访问”的键盘通过 App Group 共享同一份设置；
/// 没有完全访问时，键盘只能使用自己的本地设置（在键盘的设置面板里修改）。
enum SharedConfig {
    static let appGroup = "group.com.example.lingxi"
    static let keyboardName = "灵犀输入法"
}

/// 输入方案
enum InputScheme: String, CaseIterable, Codable {
    case pinyin26
    case pinyin9
    case shuangpinXiaohe
    case shuangpinZiranma
    case wubi86
    case english

    var title: String {
        switch self {
        case .pinyin26: return "全拼 26 键"
        case .pinyin9: return "拼音九宫格"
        case .shuangpinXiaohe: return "小鹤双拼"
        case .shuangpinZiranma: return "自然码双拼"
        case .wubi86: return "五笔 86"
        case .english: return "英文"
        }
    }

    var shortTitle: String {
        switch self {
        case .pinyin26: return "拼音"
        case .pinyin9: return "九宫格"
        case .shuangpinXiaohe: return "小鹤"
        case .shuangpinZiranma: return "自然码"
        case .wubi86: return "五笔"
        case .english: return "English"
        }
    }

    var isChinese: Bool { self != .english }

    static var chineseSchemes: [InputScheme] { allCases.filter(\.isChinese) }
}

/// 云输入服务
enum CloudProvider: String, CaseIterable, Codable {
    case google
    case baidu

    var title: String {
        switch self {
        case .google: return "Google"
        case .baidu: return "百度"
        }
    }
}

final class SharedSettings {
    let defaults: UserDefaults
    let isShared: Bool

    /// - Parameter useAppGroup: 主 App 总是 true；键盘只有在完全访问打开时才为 true
    init(useAppGroup: Bool) {
        if useAppGroup, let group = UserDefaults(suiteName: SharedConfig.appGroup) {
            defaults = group
            isShared = true
        } else {
            defaults = .standard
            isShared = false
        }
    }

    /// 是否能拿到 App Group 共享容器（签名时没有带上 App Group 权限就拿不到）
    static var appGroupAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedConfig.appGroup) != nil
    }

    private func bool(_ key: String, _ fallback: Bool) -> Bool {
        defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }

    private func string(_ key: String, _ fallback: String) -> String {
        defaults.string(forKey: key) ?? fallback
    }

    // MARK: 模式

    /// 联网模式：开启云输入、AI 联想等需要网络的功能。键盘还必须打开完全访问。
    var onlineMode: Bool {
        get { bool("onlineMode", false) }
        set { defaults.set(newValue, forKey: "onlineMode") }
    }

    var chineseScheme: InputScheme {
        get { InputScheme(rawValue: string("chineseScheme", "")) ?? .pinyin26 }
        set { defaults.set(newValue.rawValue, forKey: "chineseScheme") }
    }

    /// 启用的中文方案（在键盘里切换方案时轮换）
    var enabledSchemes: [InputScheme] {
        get {
            let raw = defaults.stringArray(forKey: "enabledSchemes") ?? InputScheme.chineseSchemes.map(\.rawValue)
            let list = raw.compactMap(InputScheme.init(rawValue:)).filter(\.isChinese)
            return list.isEmpty ? [.pinyin26] : list
        }
        set { defaults.set(newValue.map(\.rawValue), forKey: "enabledSchemes") }
    }

    // MARK: 输入

    var fuzzyPinyin: Bool {
        get { bool("fuzzyPinyin", false) }
        set { defaults.set(newValue, forKey: "fuzzyPinyin") }
    }

    var predictionEnabled: Bool {
        get { bool("predictionEnabled", true) }
        set { defaults.set(newValue, forKey: "predictionEnabled") }
    }

    var learningEnabled: Bool {
        get { bool("learningEnabled", true) }
        set { defaults.set(newValue, forKey: "learningEnabled") }
    }

    var doubleSpacePeriod: Bool {
        get { bool("doubleSpacePeriod", true) }
        set { defaults.set(newValue, forKey: "doubleSpacePeriod") }
    }

    var autoCapitalize: Bool {
        get { bool("autoCapitalize", true) }
        set { defaults.set(newValue, forKey: "autoCapitalize") }
    }

    /// 五笔：四码唯一时自动上屏
    var wubiAutoCommit: Bool {
        get { bool("wubiAutoCommit", true) }
        set { defaults.set(newValue, forKey: "wubiAutoCommit") }
    }

    // MARK: 反馈

    var soundEnabled: Bool {
        get { bool("soundEnabled", true) }
        set { defaults.set(newValue, forKey: "soundEnabled") }
    }

    var hapticEnabled: Bool {
        get { bool("hapticEnabled", true) }
        set { defaults.set(newValue, forKey: "hapticEnabled") }
    }

    var keyPopupEnabled: Bool {
        get { bool("keyPopupEnabled", true) }
        set { defaults.set(newValue, forKey: "keyPopupEnabled") }
    }

    // MARK: 皮肤

    var themeID: String {
        get { string("themeID", "system") }
        set { defaults.set(newValue, forKey: "themeID") }
    }

    /// 自定义背景图的透明度（0.2 - 1）
    var backgroundImageOpacity: Double {
        get { defaults.object(forKey: "bgOpacity") == nil ? 0.85 : defaults.double(forKey: "bgOpacity") }
        set { defaults.set(newValue, forKey: "bgOpacity") }
    }

    // MARK: 联网功能

    var cloudEnabled: Bool {
        get { bool("cloudEnabled", true) }
        set { defaults.set(newValue, forKey: "cloudEnabled") }
    }

    var cloudProvider: CloudProvider {
        get { CloudProvider(rawValue: string("cloudProvider", "")) ?? .baidu }
        set { defaults.set(newValue.rawValue, forKey: "cloudProvider") }
    }

    var aiEnabled: Bool {
        get { bool("aiEnabled", true) }
        set { defaults.set(newValue, forKey: "aiEnabled") }
    }

    /// 输入时自动请求 AI 联想（关闭后只在点 ✨ 时请求）
    var aiAutoSuggest: Bool {
        get { bool("aiAutoSuggest", true) }
        set { defaults.set(newValue, forKey: "aiAutoSuggest") }
    }

    /// OpenAI 兼容接口地址
    var aiBaseURL: String {
        get { string("aiBaseURL", "https://api.deepseek.com") }
        set { defaults.set(newValue, forKey: "aiBaseURL") }
    }

    var aiModel: String {
        get { string("aiModel", "deepseek-chat") }
        set { defaults.set(newValue, forKey: "aiModel") }
    }

    var aiAPIKey: String {
        get { string("aiAPIKey", "") }
        set { defaults.set(newValue, forKey: "aiAPIKey") }
    }

    // MARK: 常用语

    static let defaultPhrases = ["好的，收到", "谢谢！", "我马上到", "稍等一下", "没问题", "辛苦了", "晚点联系你"]

    var quickPhrases: [String] {
        get { defaults.stringArray(forKey: "quickPhrases") ?? SharedSettings.defaultPhrases }
        set { defaults.set(newValue, forKey: "quickPhrases") }
    }

    // MARK: 文件

    /// 自定义背景图存放位置（App Group 容器）
    static var backgroundImageURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: SharedConfig.appGroup)?
            .appendingPathComponent("keyboard_background.jpg")
    }
}
