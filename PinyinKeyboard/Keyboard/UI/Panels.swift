import UIKit

/// 覆盖在按键区域上的面板：标题栏 + 可滚动内容
class OverlayPanel: UIView {
    let titleLabel = UILabel()
    let closeButton = UIButton(type: .system)
    let scroll = UIScrollView()
    let stack = UIStackView()
    var onClose: (() -> Void)?
    var theme: KeyboardTheme

    init(title: String, theme: KeyboardTheme) {
        self.theme = theme
        super.init(frame: .zero)
        backgroundColor = theme.solidBackground
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = theme.text
        addSubview(titleLabel)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = theme.secondaryText
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)
        addSubview(closeButton)
        scroll.alwaysBounceVertical = true
        addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -12),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        titleLabel.frame = CGRect(x: 12, y: 6, width: bounds.width - 60, height: 24)
        closeButton.frame = CGRect(x: bounds.width - 44, y: 2, width: 40, height: 32)
        scroll.frame = CGRect(x: 0, y: 34, width: bounds.width, height: bounds.height - 34)
    }

    // MARK: 构件

    func sectionTitle(_ text: String) {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12, weight: .medium)
        l.textColor = theme.secondaryText
        stack.addArrangedSubview(l)
    }

    func note(_ text: String) {
        let l = UILabel()
        l.text = text
        l.numberOfLines = 0
        l.font = .systemFont(ofSize: 12)
        l.textColor = theme.secondaryText
        stack.addArrangedSubview(l)
    }

    @discardableResult
    func toggle(_ title: String, detail: String? = nil, isOn: Bool, enabled: Bool = true,
                onChange: @escaping (Bool) -> Void) -> UISwitch {
        let row = UIView()
        row.backgroundColor = theme.key
        row.layer.cornerRadius = 8
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 15)
        label.textColor = enabled ? theme.text : theme.secondaryText
        let sw = UISwitch()
        sw.isOn = isOn
        sw.isEnabled = enabled
        sw.onTintColor = theme.accent
        sw.addAction(UIAction { [weak sw] _ in onChange(sw?.isOn ?? false) }, for: .valueChanged)
        let textStack = UIStackView(arrangedSubviews: [label])
        textStack.axis = .vertical
        textStack.spacing = 2
        if let detail {
            let d = UILabel()
            d.text = detail
            d.font = .systemFont(ofSize: 11)
            d.textColor = theme.secondaryText
            d.numberOfLines = 0
            textStack.addArrangedSubview(d)
        }
        let h = UIStackView(arrangedSubviews: [textStack, sw])
        h.alignment = .center
        h.spacing = 8
        h.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(h)
        NSLayoutConstraint.activate([
            h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
            h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
            h.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),
        ])
        stack.addArrangedSubview(row)
        return sw
    }

    @discardableResult
    func button(_ title: String, symbol: String? = nil, destructive: Bool = false, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        if let symbol { b.setImage(UIImage(systemName: symbol), for: .normal) }
        b.titleLabel?.font = .systemFont(ofSize: 15)
        b.tintColor = destructive ? .systemRed : theme.text
        b.setTitleColor(destructive ? .systemRed : theme.text, for: .normal)
        b.backgroundColor = theme.key
        b.layer.cornerRadius = 8
        b.heightAnchor.constraint(equalToConstant: 40).isActive = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        stack.addArrangedSubview(b)
        return b
    }

    /// 一行等宽按钮
    func buttonRow(_ items: [(String, () -> Void)], height: CGFloat = 40, highlighted: Int? = nil) {
        let h = UIStackView()
        h.axis = .horizontal
        h.spacing = 8
        h.distribution = .fillEqually
        for (i, (title, action)) in items.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: i == highlighted ? .semibold : .regular)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            let hl = i == highlighted
            b.setTitleColor(hl ? theme.accentText : theme.text, for: .normal)
            b.backgroundColor = hl ? theme.accent : theme.key
            b.layer.cornerRadius = 8
            b.addAction(UIAction { _ in action() }, for: .touchUpInside)
            h.addArrangedSubview(b)
        }
        h.heightAnchor.constraint(equalToConstant: height).isActive = true
        stack.addArrangedSubview(h)
    }
}

/// 主题选择
final class ThemePanel: OverlayPanel {
    init(theme: KeyboardTheme, current: String, isDark: Bool, onSelect: @escaping (String) -> Void) {
        super.init(title: "皮肤", theme: theme)
        let choices = KeyboardTheme.choices
        var row: [(String, KeyboardTheme, String)] = []
        func flush() {
            let h = UIStackView()
            h.axis = .horizontal
            h.spacing = 8
            h.distribution = .fillEqually
            for (id, t, name) in row {
                h.addArrangedSubview(ThemePanel.swatch(id: id, theme: t, name: name, selected: id == current, onSelect: onSelect))
            }
            for _ in row.count ..< 4 { h.addArrangedSubview(UIView()) }
            h.heightAnchor.constraint(equalToConstant: 70).isActive = true
            stack.addArrangedSubview(h)
            row = []
        }
        for c in choices {
            row.append((c.id, KeyboardTheme.resolve(id: c.id, dark: isDark), c.name))
            if row.count == 4 { flush() }
        }
        if !row.isEmpty { flush() }
        note("自定义背景图请在“灵犀输入法”App 里设置（需要开启完全访问才能显示）。")
    }

    required init?(coder: NSCoder) { fatalError() }

    private static func swatch(id: String, theme t: KeyboardTheme, name: String, selected: Bool,
                               onSelect: @escaping (String) -> Void) -> UIView {
        let b = UIButton(type: .custom)
        b.backgroundColor = t.background
        b.layer.cornerRadius = 10
        b.layer.borderWidth = selected ? 3 : 1
        b.layer.borderColor = selected ? t.accent.cgColor : UIColor.gray.withAlphaComponent(0.3).cgColor
        let keys = UIStackView()
        keys.axis = .horizontal
        keys.spacing = 3
        keys.isUserInteractionEnabled = false
        for color in [t.key, t.key, t.functionKey, t.accent] {
            let v = UIView()
            v.backgroundColor = color
            v.layer.cornerRadius = 3
            keys.addArrangedSubview(v)
        }
        keys.distribution = .fillEqually
        let label = UILabel()
        label.text = name
        label.font = .systemFont(ofSize: 12)
        label.textColor = t.text
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        keys.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        b.addSubview(keys)
        b.addSubview(label)
        NSLayoutConstraint.activate([
            keys.topAnchor.constraint(equalTo: b.topAnchor, constant: 10),
            keys.leadingAnchor.constraint(equalTo: b.leadingAnchor, constant: 8),
            keys.trailingAnchor.constraint(equalTo: b.trailingAnchor, constant: -8),
            keys.heightAnchor.constraint(equalToConstant: 22),
            label.bottomAnchor.constraint(equalTo: b.bottomAnchor, constant: -8),
            label.leadingAnchor.constraint(equalTo: b.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: b.trailingAnchor),
        ])
        b.addAction(UIAction { _ in onSelect(id) }, for: .touchUpInside)
        return b
    }
}

/// 输入方案选择
final class SchemePanel: OverlayPanel {
    init(theme: KeyboardTheme, current: InputScheme, onSelect: @escaping (InputScheme) -> Void) {
        super.init(title: "输入方案", theme: theme)
        let all = InputScheme.allCases
        var i = 0
        while i < all.count {
            let slice = Array(all[i ..< min(i + 2, all.count)])
            let hl = slice.firstIndex(of: current)
            buttonRow(slice.map { s -> (String, () -> Void) in (s.title, { onSelect(s) }) }, height: 46, highlighted: hl)
            i += 2
        }
        note("“中/英”键在当前中文方案和英文之间切换。")
    }

    required init?(coder: NSCoder) { fatalError() }
}

/// 剪贴板和常用语
final class ClipboardPanel: OverlayPanel {
    init(theme: KeyboardTheme, clipboard: String?, hasFullAccess: Bool, phrases: [String],
         onInsert: @escaping (String) -> Void) {
        super.init(title: "剪贴板 · 常用语", theme: theme)
        sectionTitle("剪贴板")
        if let text = clipboard, !text.isEmpty {
            button(String(text.prefix(60)) + (text.count > 60 ? "…" : ""), symbol: "doc.on.clipboard") { onInsert(text) }
        } else {
            note(hasFullAccess ? "剪贴板里没有文字。" : "开启“完全访问”后才能读取剪贴板。")
        }
        sectionTitle("常用语（可在 App 里编辑）")
        for p in phrases {
            button(p) { onInsert(p) }
        }
    }

    required init?(coder: NSCoder) { fatalError() }
}

/// AI 帮写
final class AIPanel: OverlayPanel {
    enum Task: CaseIterable {
        case continueWriting, polish, toEnglish, toChinese, reply

        var title: String {
            switch self {
            case .continueWriting: return "续写"
            case .polish: return "润色"
            case .toEnglish: return "译英"
            case .toChinese: return "译中"
            case .reply: return "回复"
            }
        }
    }

    private let resultView = UITextView()
    private let statusLabel = UILabel()
    private var actionRow: UIStackView?
    var onRun: ((Task) -> Void)?
    var onInsert: ((String) -> Void)?
    var onReplace: ((String) -> Void)?

    init(theme: KeyboardTheme, sourcePreview: String) {
        super.init(title: "AI 帮写", theme: theme)
        note(sourcePreview.isEmpty ? "光标前没有文字。选中文字或先输入一些内容。" : "处理的文字：" + String(sourcePreview.suffix(80)))
        buttonRow(Task.allCases.map { t -> (String, () -> Void) in (t.title, { [weak self] in self?.onRun?(t) }) }, height: 38)
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = theme.secondaryText
        statusLabel.numberOfLines = 0
        stack.addArrangedSubview(statusLabel)
        resultView.isEditable = false
        resultView.font = .systemFont(ofSize: 15)
        resultView.textColor = theme.text
        resultView.backgroundColor = theme.key
        resultView.layer.cornerRadius = 8
        resultView.isHidden = true
        resultView.heightAnchor.constraint(equalToConstant: 96).isActive = true
        stack.addArrangedSubview(resultView)
    }

    required init?(coder: NSCoder) { fatalError() }

    func setLoading(_ task: Task) {
        statusLabel.text = "正在\(task.title)…"
        resultView.isHidden = true
        actionRow?.removeFromSuperview()
    }

    func setError(_ message: String) {
        statusLabel.text = message
    }

    func setResult(_ text: String, canReplace: Bool) {
        statusLabel.text = nil
        resultView.text = text
        resultView.isHidden = false
        actionRow?.removeFromSuperview()
        var items: [(String, () -> Void)] = [("插入", { [weak self] in self?.onInsert?(text) })]
        if canReplace { items.append(("替换原文", { [weak self] in self?.onReplace?(text) })) }
        buttonRow(items, height: 40, highlighted: 0)
        actionRow = stack.arrangedSubviews.last as? UIStackView
    }
}
