import UIKit

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didTrigger action: KeyAction)
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int)
    func keyboardView(_ view: KeyboardView, didSelectListItem index: Int)
    func keyboardView(_ view: KeyboardView, globeTouchedWith event: UIEvent?)
    func keyboardView(_ view: KeyboardView, didTouchDown action: KeyAction)
}

/// 尺寸
struct KeyboardMetrics {
    var barHeight: CGFloat
    var rowHeight: CGFloat
    var hGap: CGFloat
    var vGap: CGFloat
    var letterFont: CGFloat
    var functionFont: CGFloat
    var cornerRadius: CGFloat
    var showsPopups: Bool

    static func current(isPad: Bool, landscape: Bool) -> KeyboardMetrics {
        if isPad {
            return KeyboardMetrics(barHeight: 54, rowHeight: landscape ? 84 : 72, hGap: 12, vGap: 12,
                                   letterFont: 24, functionFont: 18, cornerRadius: 10, showsPopups: false)
        }
        if landscape {
            return KeyboardMetrics(barHeight: 38, rowHeight: 40, hGap: 6, vGap: 6,
                                   letterFont: 20, functionFont: 15, cornerRadius: 7, showsPopups: false)
        }
        return KeyboardMetrics(barHeight: 46, rowHeight: 54, hGap: 6, vGap: 11,
                               letterFont: 24, functionFont: 16, cornerRadius: 8.5, showsPopups: true)
    }
}

/// 一个按键
final class KeyView: UIView {
    var spec: KeySpec
    private let label = UILabel()
    private let hintLabel = UILabel()
    private let icon = UIImageView()
    private let face = UIView()
    private var theme: KeyboardTheme
    private var metrics: KeyboardMetrics

    var isPressed = false {
        didSet { updateColors() }
    }

    /// 实际使用的上下间距（键盘被系统压矮时会变小）
    var vGap: CGFloat = 11 {
        didSet { if vGap != oldValue { setNeedsLayout() } }
    }

    init(spec: KeySpec, theme: KeyboardTheme, metrics: KeyboardMetrics) {
        self.spec = spec
        self.theme = theme
        self.metrics = metrics
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        addSubview(face)
        face.addSubview(label)
        face.addSubview(hintLabel)
        face.addSubview(icon)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        hintLabel.textAlignment = .center
        hintLabel.adjustsFontSizeToFitWidth = true
        hintLabel.minimumScaleFactor = 0.6
        icon.contentMode = .scaleAspectFit
        face.layer.shadowOffset = CGSize(width: 0, height: 1)
        face.layer.shadowRadius = 0
        face.layer.shadowOpacity = 1
        apply(spec: spec, theme: theme, metrics: metrics)
    }

    required init?(coder: NSCoder) { fatalError() }

    func apply(spec: KeySpec, theme: KeyboardTheme, metrics: KeyboardMetrics) {
        self.spec = spec
        self.theme = theme
        self.metrics = metrics
        label.text = spec.label
        let isLetter: Bool = {
            if case let .character(s) = spec.action { return s.count == 1 && spec.label.count == 1 }
            return false
        }()
        let size: CGFloat
        if isLetter && spec.style == .normal {
            size = metrics.letterFont
        } else if case .t9 = spec.action {
            size = metrics.functionFont + 2
        } else {
            size = metrics.functionFont
        }
        label.font = .systemFont(ofSize: size, weight: isLetter ? .regular : .regular)
        hintLabel.text = spec.hint
        hintLabel.font = .systemFont(ofSize: max(9, metrics.functionFont - 5))
        hintLabel.isHidden = spec.hint == nil
        if let name = spec.symbol {
            icon.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: metrics.functionFont + 3, weight: .regular))
            icon.isHidden = false
            label.isHidden = true
        } else {
            icon.isHidden = true
            label.isHidden = false
        }
        face.layer.cornerRadius = metrics.cornerRadius
        face.layer.shadowColor = theme.shadow.cgColor
        updateColors()
        setNeedsLayout()
    }

    private func updateColors() {
        let base: UIColor
        switch spec.style {
        case .normal: base = theme.key
        case .function: base = theme.functionKey
        case .accent: base = theme.accent
        }
        face.backgroundColor = isPressed ? (spec.style == .normal ? theme.pressedKey : theme.key) : base
        let fg = spec.style == .accent && !isPressed ? theme.accentText : theme.text
        label.textColor = fg
        icon.tintColor = fg
        hintLabel.textColor = spec.style == .accent && !isPressed ? theme.accentText.withAlphaComponent(0.8) : theme.secondaryText
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.insetBy(dx: metrics.hGap / 2, dy: vGap / 2)
        let f = face.bounds
        icon.frame = f.insetBy(dx: 4, dy: 4)
        if case .t9 = spec.action {
            // 九宫格：上面数字，下面字母
            hintLabel.frame = CGRect(x: 2, y: f.height * 0.12, width: f.width - 4, height: f.height * 0.3)
            label.frame = CGRect(x: 2, y: f.height * 0.42, width: f.width - 4, height: f.height * 0.45)
        } else if spec.hint != nil, case .character = spec.action {
            // 双拼提示放在字母上方
            hintLabel.frame = CGRect(x: 1, y: 2, width: f.width - 2, height: f.height * 0.3)
            label.frame = CGRect(x: 2, y: f.height * 0.26, width: f.width - 4, height: f.height * 0.7)
        } else if spec.hint != nil {
            label.frame = CGRect(x: 2, y: 0, width: f.width - 4, height: f.height * 0.68)
            hintLabel.frame = CGRect(x: 2, y: f.height * 0.58, width: f.width - 4, height: f.height * 0.35)
        } else {
            label.frame = f.insetBy(dx: 2, dy: 0)
        }
    }

    /// 按键外观的区域（不含间隙）
    var faceFrame: CGRect { face.frame }
}

/// 按下字母时的放大气泡
final class KeyPopupView: UIView {
    private let label = UILabel()

    init(theme: KeyboardTheme, text: String, fontSize: CGFloat) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = theme.key.cgColor.alpha < 0.95 ? theme.solidBackground : theme.key
        layer.cornerRadius = 8
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)
        label.text = text
        label.textColor = theme.text
        label.font = .systemFont(ofSize: fontSize * 1.45)
        label.textAlignment = .center
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }
}

/// 键盘按键区域：自己处理触摸，按键之间没有死角，支持多指快速输入
final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    private(set) var layout = KeyboardLayoutSpec(keys: [], listFrame: nil)
    private var keyViews: [KeyView] = []
    private var theme = KeyboardTheme.light
    private var metrics = KeyboardMetrics.current(isPad: false, landscape: false)
    var popupsEnabled = true

    // 九宫格左侧列表
    private let listView = UIScrollView()
    private var listButtons: [UIButton] = []
    private var listItems: [String] = []

    private struct TouchState {
        var key: KeyView
        var startPoint: CGPoint
        var cursorMode = false
        var cursorAnchorX: CGFloat = 0
        var handled = false
    }

    private var touchStates: [ObjectIdentifier: TouchState] = [:]
    private var popups: [ObjectIdentifier: KeyPopupView] = [:]
    private var deleteTimer: Timer?
    private var deleteRepeatCount = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        clipsToBounds = false
        listView.showsVerticalScrollIndicator = false
        listView.layer.cornerRadius = 6
        listView.isHidden = true
        addSubview(listView)
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(layout newLayout: KeyboardLayoutSpec, theme: KeyboardTheme, metrics: KeyboardMetrics) {
        let sameShape = newLayout.keys.count == layout.keys.count &&
            zip(newLayout.keys, layout.keys).allSatisfy { $0.frame == $1.frame }
        self.theme = theme
        self.metrics = metrics
        layout = newLayout
        if sameShape, !keyViews.isEmpty {
            for (v, spec) in zip(keyViews, newLayout.keys) { v.apply(spec: spec, theme: theme, metrics: metrics) }
        } else {
            cancelAllTouches()
            keyViews.forEach { $0.removeFromSuperview() }
            keyViews = newLayout.keys.map { KeyView(spec: $0, theme: theme, metrics: metrics) }
            keyViews.forEach { insertSubview($0, belowSubview: listView) }
        }
        listView.isHidden = newLayout.listFrame == nil
        listView.backgroundColor = theme.functionKey.withAlphaComponent(theme.background.cgColor.alpha < 0.5 ? 0.6 : 1)
        setNeedsLayout()
        reloadList()
    }

    func setListItems(_ items: [String]) {
        guard items != listItems else { return }
        listItems = items
        reloadList()
        listView.contentOffset = .zero
    }

    private func reloadList() {
        listButtons.forEach { $0.removeFromSuperview() }
        listButtons = listItems.enumerated().map { i, text in
            let b = UIButton(type: .custom)
            b.setTitle(text, for: .normal)
            b.setTitleColor(theme.text, for: .normal)
            b.setTitleColor(theme.secondaryText, for: .highlighted)
            b.titleLabel?.font = .systemFont(ofSize: metrics.functionFont + 1)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.tag = i
            b.addTarget(self, action: #selector(listTapped(_:)), for: .touchUpInside)
            listView.addSubview(b)
            return b
        }
        setNeedsLayout()
    }

    @objc private func listTapped(_ sender: UIButton) {
        delegate?.keyboardView(self, didSelectListItem: sender.tag)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = bounds
        // 每行实际高度；行太矮时把上下间距缩小，保证按键本身够大
        let row = b.height / 4
        let gap = min(metrics.vGap, max(4, row * 0.18))
        for v in keyViews {
            v.vGap = gap
            let f = v.spec.frame
            v.frame = CGRect(x: f.minX * b.width, y: f.minY * b.height,
                             width: f.width * b.width, height: f.height * b.height)
        }
        if let lf = layout.listFrame {
            let f = CGRect(x: lf.minX * b.width, y: lf.minY * b.height, width: lf.width * b.width, height: lf.height * b.height)
            listView.frame = f.insetBy(dx: metrics.hGap / 2, dy: metrics.vGap / 2)
            let rowH: CGFloat = max(34, metrics.rowHeight * 0.68)
            for (i, btn) in listButtons.enumerated() {
                btn.frame = CGRect(x: 2, y: CGFloat(i) * rowH, width: listView.bounds.width - 4, height: rowH)
            }
            listView.contentSize = CGSize(width: listView.bounds.width, height: CGFloat(listButtons.count) * rowH)
        }
    }

    // MARK: 触摸

    private func keyView(at p: CGPoint) -> KeyView? {
        if layout.listFrame != nil, !listView.isHidden,
           listView.frame.insetBy(dx: -metrics.hGap / 2, dy: -metrics.vGap / 2).contains(p) {
            return nil
        }
        if let v = keyViews.first(where: { $0.frame.contains(p) }) { return v }
        // 在边缘外：找最近的键
        var best: (KeyView, CGFloat)?
        for v in keyViews {
            let dx = max(v.frame.minX - p.x, 0, p.x - v.frame.maxX)
            let dy = max(v.frame.minY - p.y, 0, p.y - v.frame.maxY)
            let d = dx * dx + dy * dy
            if best == nil || d < best!.1 { best = (v, d) }
        }
        return best.flatMap { $0.1 < 900 ? $0.0 : nil }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if !listView.isHidden, listView.frame.contains(point) {
            return super.hitTest(point, with: event)
        }
        return bounds.contains(point) ? self : nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            guard let key = keyView(at: p) else { continue }
            // 新的手指按下时，先把还按着的字符键输出（快速双手输入）
            for (id, var s) in touchStates where !s.handled && isCharacterKey(s.key.spec.action) {
                fire(s.key.spec.action)
                s.handled = true
                s.key.isPressed = false
                touchStates[id] = s
                hidePopup(id)
            }
            let id = ObjectIdentifier(t)
            touchStates[id] = TouchState(key: key, startPoint: p, cursorAnchorX: p.x)
            key.isPressed = true
            delegate?.keyboardView(self, didTouchDown: key.spec.action)

            switch key.spec.action {
            case .delete:
                fire(.delete)
                touchStates[id]?.handled = true
                startDeleteRepeat()
            case .shift:
                fire(.shift)
                touchStates[id]?.handled = true
            case .globe:
                delegate?.keyboardView(self, globeTouchedWith: event)
            default:
                if key.spec.popup { showPopup(for: key, id: id) }
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let id = ObjectIdentifier(t)
            guard var s = touchStates[id] else { continue }
            let p = t.location(in: self)
            if s.key.spec.action == .globe {
                delegate?.keyboardView(self, globeTouchedWith: event)
                continue
            }
            if s.key.spec.action == .space {
                // 在空格上左右滑动移动光标
                let step: CGFloat = 11
                if !s.cursorMode, abs(p.x - s.startPoint.x) > 16 {
                    s.cursorMode = true
                    s.cursorAnchorX = p.x
                }
                if s.cursorMode {
                    let moved = Int((p.x - s.cursorAnchorX) / step)
                    if moved != 0 {
                        delegate?.keyboardView(self, didMoveCursorBy: moved)
                        s.cursorAnchorX += CGFloat(moved) * step
                    }
                }
                touchStates[id] = s
                continue
            }
            guard !s.handled, isCharacterKey(s.key.spec.action) || s.key.spec.style == .normal else { continue }
            // 手指滑到别的键上
            if let k = keyView(at: p), k !== s.key, !s.key.frame.insetBy(dx: -4, dy: -4).contains(p) {
                if isCharacterKey(k.spec.action) == isCharacterKey(s.key.spec.action) {
                    s.key.isPressed = false
                    hidePopup(id)
                    s.key = k
                    k.isPressed = true
                    if k.spec.popup { showPopup(for: k, id: id) }
                    touchStates[id] = s
                }
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let id = ObjectIdentifier(t)
            guard let s = touchStates.removeValue(forKey: id) else { continue }
            s.key.isPressed = false
            hidePopup(id)
            switch s.key.spec.action {
            case .delete:
                stopDeleteRepeat()
            case .globe:
                delegate?.keyboardView(self, globeTouchedWith: event)
            case .space where s.cursorMode:
                break
            default:
                if !s.handled { fire(s.key.spec.action) }
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let id = ObjectIdentifier(t)
            guard let s = touchStates.removeValue(forKey: id) else { continue }
            s.key.isPressed = false
            hidePopup(id)
            if s.key.spec.action == .delete { stopDeleteRepeat() }
        }
    }

    private func cancelAllTouches() {
        for (id, s) in touchStates {
            s.key.isPressed = false
            hidePopup(id)
        }
        touchStates.removeAll()
        stopDeleteRepeat()
    }

    private func isCharacterKey(_ a: KeyAction) -> Bool {
        switch a {
        case .character, .t9: return true
        default: return false
        }
    }

    private func fire(_ action: KeyAction) {
        delegate?.keyboardView(self, didTrigger: action)
    }

    // MARK: 删除键连按

    private func startDeleteRepeat() {
        stopDeleteRepeat()
        deleteRepeatCount = 0
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: false) { [weak self] _ in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                self.deleteRepeatCount += 1
                self.fire(.delete)
                if self.deleteRepeatCount == 20 {
                    // 按得久了加快速度
                    timer.invalidate()
                    self.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.045, repeats: true) { [weak self] _ in
                        self?.fire(.delete)
                    }
                }
            }
        }
    }

    private func stopDeleteRepeat() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    // MARK: 气泡

    private func showPopup(for key: KeyView, id: ObjectIdentifier) {
        guard popupsEnabled, metrics.showsPopups else { return }
        hidePopup(id)
        let face = key.convert(key.faceFrame, to: self)
        let w = face.width * 1.45
        let h = face.height * 1.25
        var x = face.midX - w / 2
        x = min(max(x, 0), bounds.width - w)
        let popup = KeyPopupView(theme: theme, text: key.spec.label, fontSize: metrics.letterFont)
        popup.frame = CGRect(x: x, y: face.minY - h - 4, width: w, height: h)
        addSubview(popup)
        popups[id] = popup
    }

    private func hidePopup(_ id: ObjectIdentifier) {
        popups.removeValue(forKey: id)?.removeFromSuperview()
    }
}
