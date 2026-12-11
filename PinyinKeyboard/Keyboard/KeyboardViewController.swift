import AudioToolbox
import UIKit

/// 键盘根视图：支持系统按键音
final class KeyboardRootView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

final class KeyboardViewController: UIInputViewController {
    // 词库只加载一次，键盘再次弹出时直接复用
    private static var resources: EngineResources?
    private static var loading = false
    private static var waiting: [(EngineResources) -> Void] = []

    private var settings = SharedSettings(useAppGroup: false)
    private var session: InputSession?
    private var predictor: Predictor?
    private let cloud = CloudInput()
    private let ai = AIClient(timeout: 15)
    private var aiSuggestTask: URLSessionTask?
    private var aiSuggestWork: DispatchWorkItem?
    private var aiTaskRunning: URLSessionTask?

    private let backgroundImageView = UIImageView()
    private let bar = CandidateBar()
    private let keyboardView = KeyboardView()
    private var candidatePanel: CandidatePanel?
    private var overlay: OverlayPanel?
    private var heightConstraint: NSLayoutConstraint?

    private var theme = KeyboardTheme.light
    private var metrics = KeyboardMetrics.current(isPad: false, landscape: false)

    private var chinese = true
    private var scheme: InputScheme = .pinyin26
    private var layer: KeyboardLayer = .letters
    private var shift: ShiftState = .off
    private var lastShiftTap: Date?
    private var lastSpaceTap: Date?
    private var predictions: [Candidate] = []
    private var englishSuggestions: [Candidate] = []
    private var englishWord = ""
    private var lastCommitted = ""
    private var pendingKeys: [Character] = []
    private var expanded = false
    private lazy var impact = UIImpactFeedbackGenerator(style: .light)

    // MARK: 生命周期

    override func loadView() {
        let root = KeyboardRootView(frame: CGRect(x: 0, y: 0, width: 375, height: 262), inputViewStyle: .default)
        root.allowsSelfSizing = true
        view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.clipsToBounds = false
        backgroundImageView.contentMode = .scaleAspectFill
        backgroundImageView.clipsToBounds = true
        view.addSubview(backgroundImageView)
        view.addSubview(bar)
        view.addSubview(keyboardView)
        bar.delegate = self
        keyboardView.delegate = self

        reloadSettings()
        loadResources()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadSettings()
        installHeightConstraint()
        layer = .letters
        updateAutoCapitalization()
        refresh()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 键盘已经放进系统容器后再装一次高度约束，否则可能被系统的默认高度覆盖
        installHeightConstraint()
    }

    private var desiredHeight: CGFloat {
        let isPad = traitCollection.userInterfaceIdiom == .pad
        return metrics.barHeight + metrics.rowHeight * 4 + (isPad ? 6 : 2)
    }

    private func installHeightConstraint() {
        if let c = heightConstraint, c.isActive, c.constant == desiredHeight { return }
        heightConstraint?.isActive = false
        let h = view.heightAnchor.constraint(equalToConstant: desiredHeight)
        h.priority = UILayoutPriority(999)
        h.isActive = true
        heightConstraint = h
        view.setNeedsLayout()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let session, session.isComposing {
            session.reset()
        }
        Self.resources?.user.save()
        cloud.cancel()
        aiSuggestTask?.cancel()
        closeOverlay()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.updateMetrics()
            self?.refresh()
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            applyTheme()
            refresh()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds
        backgroundImageView.frame = b
        bar.frame = CGRect(x: 0, y: 0, width: b.width, height: metrics.barHeight)
        let keysFrame = CGRect(x: 0, y: metrics.barHeight, width: b.width, height: max(0, b.height - metrics.barHeight))
        keyboardView.frame = keysFrame
        overlay?.frame = keysFrame
        candidatePanel?.frame = keysFrame
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoCapitalization()
        if (textDocumentProxy.documentContextBeforeInput ?? "").isEmpty, !(session?.isComposing ?? false) {
            predictions = []
            englishSuggestions = []
        }
        refresh()
    }

    // MARK: 设置

    private var onlineActive: Bool { hasFullAccess && settings.onlineMode }

    private func reloadSettings() {
        settings = SharedSettings(useAppGroup: hasFullAccess)
        let enabled = settings.enabledSchemes
        scheme = enabled.contains(settings.chineseScheme) ? settings.chineseScheme : enabled[0]
        applySessionSettings()
        applyTheme()
        updateMetrics()
    }

    private func applySessionSettings() {
        guard let session else { return }
        session.fuzzy = settings.fuzzyPinyin
        session.learning = settings.learningEnabled
        session.wubiAutoCommit = settings.wubiAutoCommit
        session.scheme = chinese ? scheme : session.scheme
    }

    private func applyTheme() {
        let dark = traitCollection.userInterfaceStyle == .dark
        var t = KeyboardTheme.resolve(id: settings.themeID, dark: dark)
        backgroundImageView.image = nil
        if hasFullAccess, let url = SharedSettings.backgroundImageURL,
           let image = UIImage(contentsOfFile: url.path) {
            backgroundImageView.image = image
            backgroundImageView.alpha = CGFloat(settings.backgroundImageOpacity)
            t = t.withBackgroundImage()
        }
        theme = t
        view.backgroundColor = t.background
        bar.apply(theme: t, metrics: metrics)
    }

    private func updateMetrics() {
        let isPad = traitCollection.userInterfaceIdiom == .pad
        let screen = UIScreen.main.bounds
        let landscape = screen.width > screen.height
        metrics = KeyboardMetrics.current(isPad: isPad, landscape: landscape)
        if isViewLoaded, view.window != nil { installHeightConstraint() }
        bar.apply(theme: theme, metrics: metrics)
        view.setNeedsLayout()
    }

    // MARK: 词库

    private func loadResources() {
        if let r = Self.resources {
            didLoad(r)
            return
        }
        Self.waiting.append { [weak self] r in self?.didLoad(r) }
        guard !Self.loading else { return }
        Self.loading = true
        let warm = scheme
        let bundle = Bundle(for: KeyboardViewController.self)
        DispatchQueue.global(qos: .userInitiated).async {
            let r = EngineResources.loadFromBundle(bundle)
            r?.warmUp(for: warm)
            DispatchQueue.main.async {
                Self.loading = false
                Self.resources = r
                let callbacks = Self.waiting
                Self.waiting = []
                if let r { callbacks.forEach { $0(r) } }
            }
        }
    }

    private func didLoad(_ r: EngineResources) {
        let s = InputSession(resources: r)
        session = s
        predictor = Predictor(dict: r.dict, user: r.user)
        applySessionSettings()
        let keys = pendingKeys
        pendingKeys = []
        for k in keys {
            if let out = s.input(key: k) { commit(out) }
        }
        afterSessionChange()
    }

    // MARK: 界面刷新

    private var composing: Bool { session?.isComposing ?? false }

    private var barCandidates: [Candidate] {
        if composing { return session?.candidates ?? [] }
        if !chinese { return englishSuggestions }
        return predictions
    }

    private func refresh() {
        let ctx = LayoutContext(
            scheme: chinese ? scheme : .english,
            chinese: chinese,
            layer: layer,
            shift: shift,
            composing: composing,
            needsGlobe: needsInputModeSwitchKey,
            returnLabel: returnLabel(),
            returnIsAccent: returnIsAccent(),
            spaceLabel: spaceLabel())
        keyboardView.popupsEnabled = settings.keyPopupEnabled
        keyboardView.configure(layout: LayoutBuilder.build(ctx), theme: theme, metrics: metrics)
        if chinese, scheme == .pinyin9, layer == .letters {
            keyboardView.setListItems(composing
                ? (session?.t9Choices.map { $0.spelling } ?? [])
                : ["，", "。", "？", "！", "…", "～", "、", "：", "；", "“", "”"])
        }

        let list = barCandidates
        if composing {
            bar.show(candidates: list, composition: session?.composition ?? "", expanded: expanded, firstHighlighted: true)
        } else if !list.isEmpty {
            bar.show(candidates: list, composition: nil, expanded: expanded, firstHighlighted: false)
        } else {
            expanded = false
            var status: String?
            if session == nil, chinese { status = "正在加载词库…" }
            bar.showToolbar(schemeTitle: chinese ? scheme.shortTitle : "English",
                            aiAvailable: onlineActive && settings.aiEnabled, status: status)
        }

        if expanded, !list.isEmpty {
            if candidatePanel == nil {
                let p = CandidatePanel()
                p.delegate = self
                view.addSubview(p)
                candidatePanel = p
            }
            candidatePanel?.show(candidates: list, theme: theme, metrics: metrics)
            candidatePanel?.frame = keyboardView.frame
        } else {
            candidatePanel?.removeFromSuperview()
            candidatePanel = nil
            expanded = false
        }
        if let overlay { view.bringSubviewToFront(overlay) }
    }

    private func spaceLabel() -> String {
        if !chinese { return "space" }
        if composing { return "选定" }
        return "灵犀 · " + scheme.shortTitle
    }

    private func returnLabel() -> String {
        if composing { return "确认" }
        switch textDocumentProxy.returnKeyType ?? .default {
        case .go: return "前往"
        case .google, .yahoo, .search: return "搜索"
        case .join: return "加入"
        case .next: return "下一项"
        case .route: return "路线"
        case .send: return "发送"
        case .done: return "完成"
        case .emergencyCall: return "紧急呼叫"
        case .continue: return "继续"
        default: return "换行"
        }
    }

    private func returnIsAccent() -> Bool {
        if composing { return true }
        switch textDocumentProxy.returnKeyType ?? .default {
        case .default: return false
        default: return true
        }
    }

    // MARK: 上屏

    /// 输入法组出的中文上屏
    private func commit(_ text: String) {
        guard !text.isEmpty else { return }
        textDocumentProxy.insertText(text)
        if chinese, settings.learningEnabled, let r = Self.resources {
            r.user.learnSequence(previous: lastCommitted, next: text)
        }
        lastCommitted = text
        expanded = false
        updatePredictions(after: text)
    }

    private func updatePredictions(after text: String) {
        guard chinese, settings.predictionEnabled, let predictor else {
            predictions = []
            return
        }
        predictions = predictor.predict(after: text).map { Candidate(text: $0, consumed: 0, kind: .prediction) }
        requestAISuggestions()
    }

    private func clearSuggestions() {
        predictions = []
        aiSuggestWork?.cancel()
        aiSuggestTask?.cancel()
    }

    // MARK: 按键处理

    private func handle(_ action: KeyAction) {
        switch action {
        case let .character(s): handleCharacter(s)
        case let .t9(d):
            guard let session else { pendingKeys.append(Character(d)); return }
            clearSuggestions()
            expanded = false
            if let out = session.input(key: Character(d)) { commit(out) }
            afterSessionChange()
        case .separator:
            session?.inputSeparator()
            afterSessionChange()
        case .clear:
            session?.reset()
            refresh()
        case .delete: handleDelete()
        case .space: handleSpace()
        case .returnKey: handleReturn()
        case .shift: handleShift()
        case .globe: break
        case let .layer(l):
            layer = l
            refresh()
        case .toggleLanguage: toggleLanguage()
        }
    }

    private func handleCharacter(_ s: String) {
        let ch = s.first
        let isLetter = s.count == 1 && (ch?.isASCII ?? false) && (ch?.isLetter ?? false)
        if layer == .letters, isLetter, let ch {
            if chinese, shift == .off {
                clearSuggestions()
                expanded = false
                guard let session else {
                    pendingKeys.append(ch)
                    refresh()
                    return
                }
                if let out = session.input(key: ch) { commit(out) }
                afterSessionChange()
                return
            }
            if chinese, let session, session.isComposing {
                commit(session.commitRaw())
            }
            textDocumentProxy.insertText(shift != .off ? s.uppercased() : s)
            if shift == .on { shift = .off }
            clearSuggestions()
            if !chinese { updateEnglishSuggestions() }
            refresh()
            return
        }

        // 数字、标点：先把正在输入的内容上屏
        if let session, session.isComposing {
            if let out = session.commitFirst() { commit(out) }
            if session.isComposing { commit(session.commitRaw()) }
        }
        textDocumentProxy.insertText(s)
        lastCommitted = s
        clearSuggestions()
        englishSuggestions = []
        if layer != .letters, s == "'" || s == "’" { layer = .letters }
        updateAutoCapitalization()
        refresh()
    }

    private func handleDelete() {
        if let session, session.isComposing {
            session.deleteBackward()
            expanded = false
            afterSessionChange()
            return
        }
        textDocumentProxy.deleteBackward()
        clearSuggestions()
        if !chinese { updateEnglishSuggestions() }
        updateAutoCapitalization()
        refresh()
    }

    private func handleSpace() {
        if let session, session.isComposing {
            if let out = session.commitFirst() { commit(out) }
            afterSessionChange()
            return
        }
        let now = Date()
        if !chinese, settings.doubleSpacePeriod, let last = lastSpaceTap, now.timeIntervalSince(last) < 0.45,
           let before = textDocumentProxy.documentContextBeforeInput, before.hasSuffix(" "),
           let prev = before.dropLast().last, prev.isLetter || prev.isNumber {
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            lastSpaceTap = nil
        } else {
            textDocumentProxy.insertText(" ")
            lastSpaceTap = now
        }
        clearSuggestions()
        englishSuggestions = []
        if layer != .letters { layer = .letters }
        updateAutoCapitalization()
        refresh()
    }

    private func handleReturn() {
        if let session, session.isComposing {
            let raw = session.commitRaw()
            textDocumentProxy.insertText(raw)
            clearSuggestions()
            refresh()
            return
        }
        textDocumentProxy.insertText("\n")
        clearSuggestions()
        englishSuggestions = []
        updateAutoCapitalization()
        refresh()
    }

    private func handleShift() {
        let now = Date()
        if shift == .locked {
            shift = .off
        } else if let last = lastShiftTap, now.timeIntervalSince(last) < 0.35, shift == .on {
            shift = .locked
        } else {
            shift = shift == .off ? .on : .off
        }
        lastShiftTap = now
        refresh()
    }

    private func toggleLanguage() {
        if let session, session.isComposing {
            textDocumentProxy.insertText(session.commitRaw())
        }
        chinese.toggle()
        session?.reset()
        applySessionSettings()
        layer = .letters
        shift = .off
        clearSuggestions()
        englishSuggestions = []
        expanded = false
        updateAutoCapitalization()
        refresh()
    }

    private func switchScheme(_ s: InputScheme) {
        if let session, session.isComposing {
            textDocumentProxy.insertText(session.commitRaw())
        }
        if s == .english {
            chinese = false
        } else {
            chinese = true
            scheme = s
            settings.chineseScheme = s
        }
        session?.reset()
        applySessionSettings()
        layer = .letters
        shift = .off
        clearSuggestions()
        englishSuggestions = []
        refresh()
    }

    /// 编码变化后：刷新界面，联网时请求云输入
    private func afterSessionChange() {
        refresh()
        guard onlineActive, settings.cloudEnabled, let session, let query = session.cloudQuery else {
            cloud.cancel()
            return
        }
        cloud.fetch(query, provider: settings.cloudProvider) { [weak self] results in
            guard let self, let session = self.session else { return }
            session.mergeCloud(results, forQuery: query)
            self.refresh()
        }
    }

    private func updateAutoCapitalization() {
        guard !chinese, settings.autoCapitalize, shift != .locked else { return }
        let type = textDocumentProxy.autocapitalizationType ?? .sentences
        guard type != UITextAutocapitalizationType.none else {
            if shift == .on { shift = .off }
            return
        }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        var cap = false
        if type == .allCharacters {
            cap = true
        } else if before.isEmpty {
            cap = true
        } else if type == .words {
            cap = before.last == " " || before.last == "\n"
        } else {
            let trimmed = before.trimmingCharacters(in: .whitespaces)
            cap = trimmed.isEmpty || before.hasSuffix("\n") ||
                (before.last == " " && [".", "!", "?"].contains(trimmed.last.map(String.init) ?? ""))
        }
        shift = cap ? .on : .off
    }

    // MARK: 英文联想

    private func updateEnglishSuggestions() {
        guard !chinese, let before = textDocumentProxy.documentContextBeforeInput else {
            englishSuggestions = []
            return
        }
        let word = String(before.reversed().prefix { $0.isLetter || $0 == "'" }.reversed())
        englishWord = word
        guard word.count >= 2 else {
            englishSuggestions = []
            return
        }
        let checker = UITextChecker()
        let lower = word.lowercased()
        let range = NSRange(location: 0, length: (lower as NSString).length)
        var list: [String] = []
        let bad = checker.rangeOfMisspelledWord(in: lower, range: range, startingAt: 0, wrap: false, language: "en_US")
        if bad.location != NSNotFound {
            list += checker.guesses(forWordRange: range, in: lower, language: "en_US") ?? []
        }
        list += checker.completions(forPartialWordRange: range, in: lower, language: "en_US") ?? []
        let capitalized = word.first?.isUppercase ?? false
        var seen = Set<String>([word])
        var out = [Candidate(text: word, consumed: 0, kind: .english)]
        for w in list {
            let t = capitalized ? w.prefix(1).uppercased() + w.dropFirst() : w
            if seen.insert(t).inserted { out.append(Candidate(text: t, consumed: 0, kind: .english)) }
            if out.count >= 14 { break }
        }
        englishSuggestions = out
    }

    // MARK: 选择候选

    private func selectCandidate(at index: Int) {
        if let session, session.isComposing {
            guard session.candidates.indices.contains(index) else { return }
            if let out = session.select(at: index) {
                commit(out)
                expanded = false
            }
            afterSessionChange()
            return
        }
        if !chinese {
            guard englishSuggestions.indices.contains(index) else { return }
            let s = englishSuggestions[index].text
            for _ in 0 ..< englishWord.count { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(s + " ")
            englishSuggestions = []
            expanded = false
            updateAutoCapitalization()
            refresh()
            return
        }
        guard predictions.indices.contains(index) else { return }
        let text = predictions[index].text
        textDocumentProxy.insertText(text)
        if settings.learningEnabled, let r = Self.resources {
            r.user.learnSequence(previous: lastCommitted, next: text)
        }
        let context = String((lastCommitted + text).suffix(4))
        lastCommitted = text
        expanded = false
        updatePredictions(after: context)
        refresh()
    }

    // MARK: AI 联想

    private func requestAISuggestions() {
        aiSuggestWork?.cancel()
        aiSuggestTask?.cancel()
        guard onlineActive, settings.aiEnabled, settings.aiAutoSuggest, !settings.aiAPIKey.isEmpty else { return }
        let marker = lastCommitted
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let context = String((self.textDocumentProxy.documentContextBeforeInput ?? "").suffix(300))
            guard context.count >= 2 else { return }
            self.aiSuggestTask = self.ai.chat(
                config: self.aiConfig, system: Prompts.suggest, user: context, maxTokens: 80, temperature: 0.3
            ) { [weak self] result in
                guard let self, case let .success(text) = result,
                      self.lastCommitted == marker, !self.composing else { return }
                let items = AIClient.parseList(text).filter { $0.count <= 16 }.prefix(4)
                let existing = Set(self.predictions.map(\.text))
                let ai = items.filter { !existing.contains($0) }.map { Candidate(text: $0, consumed: 0, kind: .ai) }
                guard !ai.isEmpty else { return }
                self.predictions = ai + self.predictions
                self.refresh()
            }
        }
        aiSuggestWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private var aiConfig: AIClient.Config {
        AIClient.Config(baseURL: settings.aiBaseURL, model: settings.aiModel, apiKey: settings.aiAPIKey)
    }

    // MARK: 面板

    private func showOverlay(_ panel: OverlayPanel) {
        closeOverlay()
        candidatePanel?.removeFromSuperview()
        candidatePanel = nil
        expanded = false
        panel.onClose = { [weak self] in self?.closeOverlay() }
        panel.frame = keyboardView.frame
        view.addSubview(panel)
        overlay = panel
    }

    private func closeOverlay() {
        overlay?.removeFromSuperview()
        overlay = nil
        aiTaskRunning?.cancel()
    }

    private func showSettingsPanel() {
        let p = OverlayPanel(title: "键盘设置", theme: theme)
        let s = settings
        p.note(s.isShared ? "已与“灵犀输入法”App 同步设置。" : "当前是键盘本地设置。开启“完全访问”后会与 App 同步。")

        p.sectionTitle("模式")
        p.toggle("联网模式", detail: hasFullAccess ? "云输入、AI 联想与 AI 帮写" : "需要在系统设置里为灵犀输入法开启“完全访问”",
                 isOn: onlineActive, enabled: hasFullAccess) { [weak self] on in
            self?.settings.onlineMode = on
            self?.refresh()
            self?.showSettingsPanel()
        }
        if onlineActive {
            p.toggle("云输入（\(s.cloudProvider.title)）", isOn: s.cloudEnabled) { [weak self] on in self?.settings.cloudEnabled = on }
            p.buttonRow(CloudProvider.allCases.map { c -> (String, () -> Void) in
                (c.title, { [weak self] in
                    self?.settings.cloudProvider = c
                    self?.showSettingsPanel()
                })
            }, height: 34, highlighted: CloudProvider.allCases.firstIndex(of: s.cloudProvider))
            p.toggle("AI 联想", detail: s.aiAPIKey.isEmpty ? "还没有 API Key" : "模型：\(s.aiModel)", isOn: s.aiEnabled) { [weak self] on in
                self?.settings.aiEnabled = on
                self?.refresh()
            }
            p.toggle("输入时自动 AI 联想", isOn: s.aiAutoSuggest) { [weak self] on in self?.settings.aiAutoSuggest = on }
            p.button("把剪贴板内容设为 API Key", symbol: "key") { [weak self, weak p] in
                guard let self else { return }
                let key = (UIPasteboard.general.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if key.count >= 10, !key.contains(" ") {
                    self.settings.aiAPIKey = key
                    p?.note("已保存 API Key（\(key.prefix(5))…）")
                } else {
                    p?.note("剪贴板里没有像 API Key 的内容")
                }
            }
        }

        p.sectionTitle("输入")
        p.toggle("模糊音", detail: "z=zh c=ch s=sh l=n an=ang en=eng in=ing", isOn: s.fuzzyPinyin) { [weak self] on in
            self?.settings.fuzzyPinyin = on
            self?.applySessionSettings()
        }
        p.toggle("联想输入", isOn: s.predictionEnabled) { [weak self] on in self?.settings.predictionEnabled = on }
        p.toggle("学习输入习惯", isOn: s.learningEnabled) { [weak self] on in
            self?.settings.learningEnabled = on
            self?.applySessionSettings()
        }
        p.toggle("五笔四码唯一自动上屏", isOn: s.wubiAutoCommit) { [weak self] on in
            self?.settings.wubiAutoCommit = on
            self?.applySessionSettings()
        }
        p.toggle("英文双击空格输入句号", isOn: s.doubleSpacePeriod) { [weak self] on in self?.settings.doubleSpacePeriod = on }
        p.toggle("英文自动大写", isOn: s.autoCapitalize) { [weak self] on in self?.settings.autoCapitalize = on }

        p.sectionTitle("反馈")
        p.toggle("按键音", isOn: s.soundEnabled) { [weak self] on in self?.settings.soundEnabled = on }
        p.toggle("震动", detail: hasFullAccess ? nil : "需要开启“完全访问”", isOn: s.hapticEnabled, enabled: hasFullAccess) { [weak self] on in
            self?.settings.hapticEnabled = on
        }
        p.toggle("按键气泡", isOn: s.keyPopupEnabled) { [weak self] on in self?.settings.keyPopupEnabled = on }

        p.sectionTitle("词库")
        let count = Self.resources?.user.wordCount ?? 0
        p.button("清空学习记录（\(count) 条）", symbol: "trash", destructive: true) { [weak self] in
            Self.resources?.user.clear()
            self?.showSettingsPanel()
        }
        showOverlay(p)
    }

    private func showAIPanel() {
        let selected = textDocumentProxy.selectedText ?? ""
        let source = selected.isEmpty ? String((textDocumentProxy.documentContextBeforeInput ?? "").suffix(300)) : selected
        let p = AIPanel(theme: theme, sourcePreview: source)
        if settings.aiAPIKey.isEmpty {
            p.setError("还没有设置 API Key：请在“灵犀输入法”App 里填写，或在键盘设置里从剪贴板粘贴。")
        }
        p.onRun = { [weak self, weak p] task in
            guard let self, let p else { return }
            guard !source.isEmpty else {
                p.setError("没有可以处理的文字")
                return
            }
            p.setLoading(task)
            self.aiTaskRunning?.cancel()
            self.aiTaskRunning = self.ai.chat(config: self.aiConfig, system: Prompts.system(for: task),
                                              user: source, maxTokens: 500) { [weak p] result in
                switch result {
                case let .success(text): p?.setResult(text, canReplace: task != .continueWriting && task != .reply)
                case let .failure(error): p?.setError(error.localizedDescription)
                }
            }
        }
        p.onInsert = { [weak self] text in
            self?.textDocumentProxy.insertText(text)
            self?.closeOverlay()
        }
        p.onReplace = { [weak self] text in
            guard let self else { return }
            if selected.isEmpty {
                for _ in 0 ..< source.count { self.textDocumentProxy.deleteBackward() }
            }
            self.textDocumentProxy.insertText(text)
            self.closeOverlay()
        }
        showOverlay(p)
    }

    private func showClipboardPanel() {
        let clip = hasFullAccess ? UIPasteboard.general.string : nil
        let p = ClipboardPanel(theme: theme, clipboard: clip, hasFullAccess: hasFullAccess,
                               phrases: settings.quickPhrases) { [weak self] text in
            self?.textDocumentProxy.insertText(text)
            self?.closeOverlay()
        }
        showOverlay(p)
    }

    // MARK: 反馈

    private func playFeedback(for action: KeyAction) {
        if settings.soundEnabled {
            if hasFullAccess {
                let id: SystemSoundID
                switch action {
                case .delete: id = 1155
                case .character, .t9: id = 1104
                default: id = 1156
                }
                AudioServicesPlaySystemSound(id)
            } else {
                UIDevice.current.playInputClick()
            }
        }
        if settings.hapticEnabled, hasFullAccess {
            impact.impactOccurred()
        }
    }
}

// MARK: - 代理

extension KeyboardViewController: KeyboardViewDelegate {
    func keyboardView(_ view: KeyboardView, didTrigger action: KeyAction) {
        if overlay != nil { closeOverlay() }
        handle(action)
    }

    func keyboardView(_ view: KeyboardView, didTouchDown action: KeyAction) {
        playFeedback(for: action)
    }

    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) {
        guard !composing else { return }
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    func keyboardView(_ view: KeyboardView, didSelectListItem index: Int) {
        playFeedback(for: .character(""))
        if let session, session.isComposing {
            session.pinT9(index)
            afterSessionChange()
        } else {
            let items = ["，", "。", "？", "！", "…", "～", "、", "：", "；", "“", "”"]
            if items.indices.contains(index) {
                textDocumentProxy.insertText(items[index])
                clearSuggestions()
                refresh()
            }
        }
    }

    func keyboardView(_ view: KeyboardView, globeTouchedWith event: UIEvent?) {
        guard let event else {
            advanceToNextInputMode()
            return
        }
        handleInputModeList(from: view, with: event)
    }
}

extension KeyboardViewController: CandidateBarDelegate {
    func candidateBar(_ bar: CandidateBar, didSelect index: Int) {
        playFeedback(for: .character(""))
        selectCandidate(at: index)
    }

    func candidateBarDidToggleExpand(_ bar: CandidateBar) {
        expanded.toggle()
        if expanded { closeOverlay() }
        refresh()
    }

    func candidateBar(_ bar: CandidateBar, didTap item: ToolbarItem) {
        switch item {
        case .dismiss:
            dismissKeyboard()
        case .closePredictions:
            clearSuggestions()
            englishSuggestions = []
            refresh()
        case .settings:
            if overlay != nil { closeOverlay() } else { showSettingsPanel() }
        case .theme:
            let p = ThemePanel(theme: theme, current: settings.themeID,
                               isDark: traitCollection.userInterfaceStyle == .dark) { [weak self] id in
                guard let self else { return }
                self.settings.themeID = id
                self.applyTheme()
                self.closeOverlay()
                self.refresh()
            }
            showOverlay(p)
        case .schemes:
            let p = SchemePanel(theme: theme, current: chinese ? scheme : .english) { [weak self] s in
                self?.closeOverlay()
                self?.switchScheme(s)
            }
            showOverlay(p)
        case .ai:
            showAIPanel()
        case .clipboard:
            showClipboardPanel()
        }
    }
}

extension KeyboardViewController: CandidatePanelDelegate {
    func candidatePanel(_ panel: CandidatePanel, didSelect index: Int) {
        playFeedback(for: .character(""))
        selectCandidate(at: index)
        if !composing {
            expanded = false
            refresh()
        }
    }

    func candidatePanelDidRequestDelete(_ panel: CandidatePanel) {
        handleDelete()
    }

    func candidatePanelDidRequestClose(_ panel: CandidatePanel) {
        expanded = false
        refresh()
    }
}

/// AI 提示词
enum Prompts {
    static let suggest = """
    你是中文输入法的联想引擎。根据用户已经输入的文字，预测紧接着最可能输入的内容。\
    给出 4 个不同的候选，每个 1 到 8 个字，必须能直接接在原文末尾。\
    只输出 JSON 字符串数组，例如 ["吗","的时候","一起去"]，不要任何解释。
    """

    static func system(for task: AIPanel.Task) -> String {
        switch task {
        case .continueWriting:
            return "你是写作助手。顺着用户给出的文字继续往下写一两句话，保持语气和风格一致。只输出续写的部分，不要重复原文，不要解释。"
        case .polish:
            return "你是中文写作助手。把用户的文字润色得更通顺、得体，保持原意和语气，长度相近。只输出润色后的文字。"
        case .toEnglish:
            return "Translate the user's text into natural, fluent English. Output only the translation."
        case .toChinese:
            return "把用户的文字翻译成自然流畅的简体中文。只输出译文。"
        case .reply:
            return "用户给出的是收到的一条消息或对话内容。用简体中文写一条得体、简短的回复。只输出回复内容。"
        }
    }
}
