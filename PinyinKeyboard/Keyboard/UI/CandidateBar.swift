import UIKit

enum ToolbarItem {
    case schemes, ai, theme, settings, dismiss, clipboard, closePredictions
}

protocol CandidateBarDelegate: AnyObject {
    func candidateBar(_ bar: CandidateBar, didSelect index: Int)
    func candidateBarDidToggleExpand(_ bar: CandidateBar)
    func candidateBar(_ bar: CandidateBar, didTap item: ToolbarItem)
}

/// 候选栏：输入时显示拼音和候选词，空闲时显示工具栏
final class CandidateBar: UIView {
    weak var delegate: CandidateBarDelegate?

    private let compositionLabel = UILabel()
    private let scroll = UIScrollView()
    private let expandButton = UIButton(type: .system)
    private let leadingButton = UIButton(type: .system)
    private let toolbar = UIStackView()
    private let statusLabel = UILabel()
    private var buttons: [UIButton] = []
    private var theme = KeyboardTheme.light
    private var metrics = KeyboardMetrics.current(isPad: false, landscape: false)
    private var showingComposition = false
    private var showingLeading = false
    private(set) var isToolbarMode = true

    static let maxInBar = 60

    override init(frame: CGRect) {
        super.init(frame: frame)
        compositionLabel.font = .systemFont(ofSize: 13)
        addSubview(compositionLabel)
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceHorizontal = true
        addSubview(scroll)
        expandButton.addTarget(self, action: #selector(expandTapped), for: .touchUpInside)
        addSubview(expandButton)
        leadingButton.setImage(UIImage(systemName: "xmark.circle"), for: .normal)
        leadingButton.addTarget(self, action: #selector(closePredictions), for: .touchUpInside)
        addSubview(leadingButton)
        toolbar.axis = .horizontal
        toolbar.distribution = .fillEqually
        toolbar.alignment = .fill
        addSubview(toolbar)
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textAlignment = .center
        statusLabel.isHidden = true
        addSubview(statusLabel)
    }

    required init?(coder: NSCoder) { fatalError() }

    func apply(theme: KeyboardTheme, metrics: KeyboardMetrics) {
        self.theme = theme
        self.metrics = metrics
        compositionLabel.textColor = theme.secondaryText
        expandButton.tintColor = theme.text
        leadingButton.tintColor = theme.secondaryText
        statusLabel.textColor = theme.secondaryText
        for v in toolbar.arrangedSubviews { (v as? UIButton)?.tintColor = theme.text }
        setNeedsLayout()
    }

    // MARK: 工具栏

    func showToolbar(schemeTitle: String, aiAvailable: Bool, status: String?) {
        isToolbarMode = true
        toolbar.arrangedSubviews.forEach { $0.removeFromSuperview() }
        func tool(_ symbol: String, _ title: String?, _ item: ToolbarItem) {
            let b = UIButton(type: .system)
            if let title {
                b.setTitle(title, for: .normal)
                b.titleLabel?.font = .systemFont(ofSize: metrics.functionFont, weight: .medium)
                b.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13)), for: .normal)
                b.imageEdgeInsets = UIEdgeInsets(top: 0, left: -3, bottom: 0, right: 3)
            } else {
                b.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17)), for: .normal)
            }
            b.tintColor = theme.text
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.delegate?.candidateBar(self, didTap: item)
            }, for: .touchUpInside)
            toolbar.addArrangedSubview(b)
        }
        tool("keyboard", schemeTitle, .schemes)
        if aiAvailable { tool("sparkles", nil, .ai) }
        tool("doc.on.clipboard", nil, .clipboard)
        tool("paintpalette", nil, .theme)
        tool("gearshape", nil, .settings)
        tool("keyboard.chevron.compact.down", nil, .dismiss)
        statusLabel.text = status
        statusLabel.isHidden = status == nil
        toolbar.isHidden = false
        scroll.isHidden = true
        compositionLabel.isHidden = true
        expandButton.isHidden = true
        leadingButton.isHidden = true
        setNeedsLayout()
    }

    // MARK: 候选

    func show(candidates: [Candidate], composition: String?, expanded: Bool, firstHighlighted: Bool) {
        isToolbarMode = false
        toolbar.isHidden = true
        statusLabel.isHidden = true
        scroll.isHidden = false
        showingComposition = composition != nil
        showingLeading = composition == nil
        compositionLabel.isHidden = composition == nil
        compositionLabel.text = composition
        leadingButton.isHidden = !showingLeading

        buttons.forEach { $0.removeFromSuperview() }
        buttons = candidates.prefix(CandidateBar.maxInBar).enumerated().map { i, c in
            let b = UIButton(type: .custom)
            b.setAttributedTitle(CandidateBar.title(for: c, theme: theme, highlighted: firstHighlighted && i == 0,
                                                    size: metrics.barHeight > 50 ? 22 : 19), for: .normal)
            b.tag = i
            b.addTarget(self, action: #selector(candidateTapped(_:)), for: .touchUpInside)
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
            scroll.addSubview(b)
            return b
        }
        expandButton.isHidden = candidates.isEmpty
        expandButton.setImage(UIImage(systemName: expanded ? "chevron.up" : "chevron.down"), for: .normal)
        scroll.contentOffset = .zero
        setNeedsLayout()
    }

    static func title(for c: Candidate, theme: KeyboardTheme, highlighted: Bool, size: CGFloat) -> NSAttributedString {
        let s = NSMutableAttributedString()
        let color = highlighted ? theme.candidateHighlight : theme.text
        if c.kind == .cloud {
            s.append(NSAttributedString(string: "☁︎", attributes: [.foregroundColor: theme.secondaryText, .font: UIFont.systemFont(ofSize: size * 0.6)]))
        } else if c.kind == .ai {
            s.append(NSAttributedString(string: "✦", attributes: [.foregroundColor: theme.accent, .font: UIFont.systemFont(ofSize: size * 0.6)]))
        }
        s.append(NSAttributedString(string: c.text, attributes: [
            .foregroundColor: color,
            .font: UIFont.systemFont(ofSize: size, weight: highlighted ? .semibold : .regular),
        ]))
        if let comment = c.comment {
            s.append(NSAttributedString(string: " " + comment, attributes: [
                .foregroundColor: theme.secondaryText, .font: UIFont.systemFont(ofSize: size * 0.6),
            ]))
        }
        return s
    }

    @objc private func candidateTapped(_ sender: UIButton) {
        delegate?.candidateBar(self, didSelect: sender.tag)
    }

    @objc private func expandTapped() {
        delegate?.candidateBarDidToggleExpand(self)
    }

    @objc private func closePredictions() {
        delegate?.candidateBar(self, didTap: .closePredictions)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let h = bounds.height
        let w = bounds.width
        toolbar.frame = bounds.insetBy(dx: 4, dy: 0)
        statusLabel.frame = CGRect(x: 0, y: h - 14, width: w, height: 12)
        let expandW: CGFloat = expandButton.isHidden ? 0 : 44
        expandButton.frame = CGRect(x: w - expandW, y: 0, width: expandW, height: h)
        let leadW: CGFloat = showingLeading ? 36 : 0
        leadingButton.frame = CGRect(x: 2, y: 0, width: leadW, height: h)
        let top: CGFloat = showingComposition ? 15 : 0
        compositionLabel.frame = CGRect(x: 10, y: 1, width: w - 20 - expandW, height: 15)
        scroll.frame = CGRect(x: leadW, y: top, width: w - expandW - leadW, height: h - top)
        var x: CGFloat = 0
        for b in buttons {
            let size = b.sizeThatFits(CGSize(width: 400, height: scroll.bounds.height))
            let bw = max(size.width, 40)
            b.frame = CGRect(x: x, y: 0, width: bw, height: scroll.bounds.height)
            x += bw
        }
        scroll.contentSize = CGSize(width: x, height: scroll.bounds.height)
    }
}

protocol CandidatePanelDelegate: AnyObject {
    func candidatePanel(_ panel: CandidatePanel, didSelect index: Int)
    func candidatePanelDidRequestDelete(_ panel: CandidatePanel)
    func candidatePanelDidRequestClose(_ panel: CandidatePanel)
}

/// 展开后的全部候选
final class CandidatePanel: UIView {
    weak var delegate: CandidatePanelDelegate?
    private let scroll = UIScrollView()
    private let bottomBar = UIStackView()
    private var buttons: [UIButton] = []
    private var theme = KeyboardTheme.light
    private var fontSize: CGFloat = 19

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.alwaysBounceVertical = true
        addSubview(scroll)
        bottomBar.axis = .horizontal
        bottomBar.distribution = .fillEqually
        addSubview(bottomBar)
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(candidates: [Candidate], theme: KeyboardTheme, metrics: KeyboardMetrics) {
        self.theme = theme
        fontSize = metrics.barHeight > 50 ? 22 : 19
        backgroundColor = theme.solidBackground
        buttons.forEach { $0.removeFromSuperview() }
        buttons = candidates.enumerated().map { i, c in
            let b = UIButton(type: .custom)
            b.setAttributedTitle(CandidateBar.title(for: c, theme: theme, highlighted: false, size: fontSize), for: .normal)
            b.backgroundColor = theme.key
            b.layer.cornerRadius = 6
            b.tag = i
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
            b.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
            scroll.addSubview(b)
            return b
        }
        bottomBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (symbol, sel) in [("chevron.up", #selector(close)), ("delete.left", #selector(deleteTapped))] {
            let b = UIButton(type: .system)
            b.setImage(UIImage(systemName: symbol), for: .normal)
            b.tintColor = theme.text
            b.backgroundColor = theme.functionKey
            b.layer.cornerRadius = 6
            b.addTarget(self, action: sel, for: .touchUpInside)
            bottomBar.addArrangedSubview(b)
        }
        bottomBar.spacing = 8
        scroll.contentOffset = .zero
        setNeedsLayout()
    }

    @objc private func tapped(_ sender: UIButton) { delegate?.candidatePanel(self, didSelect: sender.tag) }
    @objc private func close() { delegate?.candidatePanelDidRequestClose(self) }
    @objc private func deleteTapped() { delegate?.candidatePanelDidRequestDelete(self) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let barH: CGFloat = 40
        bottomBar.frame = CGRect(x: 6, y: bounds.height - barH - 4, width: bounds.width - 12, height: barH)
        scroll.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - barH - 8)
        let cellH: CGFloat = fontSize + 22
        let gap: CGFloat = 6
        let columns: CGFloat = bounds.width > 600 ? 8 : 5
        let unit = (scroll.bounds.width - gap * (columns + 1)) / columns
        var x = gap, y = gap
        for b in buttons {
            let need = b.sizeThatFits(CGSize(width: 600, height: cellH)).width
            let spans = min(columns, max(1, ceil((need + 4) / (unit + gap))))
            let w = spans * unit + (spans - 1) * gap
            if x + w > scroll.bounds.width - gap + 0.5 {
                x = gap
                y += cellH + gap
            }
            b.frame = CGRect(x: x, y: y, width: w, height: cellH)
            x += w + gap
        }
        scroll.contentSize = CGSize(width: scroll.bounds.width, height: y + cellH + gap)
    }
}
