import PhotosUI
import SwiftUI

struct InputSettingsView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("默认中文方案", selection: store.binding(\.chineseScheme)) {
                        ForEach(InputScheme.chineseSchemes, id: \.self) { s in
                            Text(s.title).tag(s)
                        }
                    }
                } header: {
                    Text("输入方案")
                } footer: {
                    Text("键盘工具栏上的 ⌨︎ 按钮可以随时切换。")
                }

                Section("拼音") {
                    Toggle("模糊音", isOn: store.binding(\.fuzzyPinyin))
                    Text("z=zh  c=ch  s=sh  l=n  an=ang  en=eng  in=ing")
                        .font(.footnote).foregroundStyle(.secondary)
                    Toggle("联想输入", isOn: store.binding(\.predictionEnabled))
                    Toggle("学习输入习惯", isOn: store.binding(\.learningEnabled))
                }

                Section("五笔") {
                    Toggle("四码唯一时自动上屏", isOn: store.binding(\.wubiAutoCommit))
                }

                Section("英文") {
                    Toggle("双击空格输入句号", isOn: store.binding(\.doubleSpacePeriod))
                    Toggle("自动大写", isOn: store.binding(\.autoCapitalize))
                }

                Section {
                    Toggle("按键音", isOn: store.binding(\.soundEnabled))
                    Toggle("震动", isOn: store.binding(\.hapticEnabled))
                    Toggle("按键气泡", isOn: store.binding(\.keyPopupEnabled))
                } header: {
                    Text("反馈")
                } footer: {
                    Text("震动需要开启完全访问。没有完全访问时，按键音跟随系统“键盘按键音”设置。")
                }

                Section("常用语") {
                    NavigationLink("编辑常用语") { PhrasesEditor() }
                }
            }
            .navigationTitle("输入")
        }
    }
}

struct PhrasesEditor: View {
    @EnvironmentObject var store: SettingsStore
    @State private var phrases: [String] = []
    @State private var newPhrase = ""

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("新增常用语", text: $newPhrase)
                    Button("添加") {
                        let t = newPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        phrases.append(t)
                        newPhrase = ""
                        save()
                    }
                }
            }
            Section {
                ForEach(phrases, id: \.self) { Text($0) }
                    .onDelete { phrases.remove(atOffsets: $0); save() }
                    .onMove { phrases.move(fromOffsets: $0, toOffset: $1); save() }
            } footer: {
                Text("在键盘工具栏的 📋 按钮里使用。")
            }
        }
        .navigationTitle("常用语")
        .toolbar { EditButton() }
        .onAppear { phrases = store.settings.quickPhrases }
    }

    private func save() { store.settings.quickPhrases = phrases }
}

struct OnlineSettingsView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var testing = false
    @State private var testResult: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("联网模式", isOn: store.binding(\.onlineMode))
                } footer: {
                    Text("关闭时键盘完全离线。打开后还需要在系统设置里为灵犀输入法开启“完全访问”。")
                }

                Section {
                    Toggle("云输入", isOn: store.binding(\.cloudEnabled))
                    Picker("云输入服务", selection: store.binding(\.cloudProvider)) {
                        ForEach(CloudProvider.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                } header: {
                    Text("云输入")
                } footer: {
                    Text("长句会把拼音发给所选服务，返回的整句显示在第二个候选，带 ☁︎ 标记。只发送拼音字母，不发送你已经输入的内容。")
                }
                .disabled(!store.settings.onlineMode)

                Section {
                    Toggle("AI 联想与帮写", isOn: store.binding(\.aiEnabled))
                    Toggle("上屏后自动 AI 联想", isOn: store.binding(\.aiAutoSuggest))
                    TextField("接口地址", text: store.binding(\.aiBaseURL))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("模型", text: store.binding(\.aiModel))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API Key", text: store.binding(\.aiAPIKey))
                    Button {
                        test()
                    } label: {
                        HStack {
                            Text("测试连接")
                            if testing { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(testing)
                    if let testResult {
                        Text(testResult).font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("AI")
                } footer: {
                    Text("支持 OpenAI 兼容接口，默认是 DeepSeek（https://api.deepseek.com，模型 deepseek-chat）。也可以填 OpenAI、通义千问、Kimi 等兼容地址。AI 联想会把光标前最多 300 个字发给接口。")
                }
                .disabled(!store.settings.onlineMode)
            }
            .navigationTitle("联网")
        }
    }

    private func test() {
        testing = true
        testResult = nil
        let s = store.settings
        AIClient().chat(config: .init(baseURL: s.aiBaseURL, model: s.aiModel, apiKey: s.aiAPIKey),
                        system: Prompts.suggestForTest, user: "今天天气", maxTokens: 60) { result in
            testing = false
            switch result {
            case let .success(text): testResult = "连接成功：" + text
            case let .failure(error): testResult = error.localizedDescription
            }
        }
    }
}

enum Prompts {
    static let suggestForTest = "你是中文输入法的联想引擎。预测用户接下来最可能输入的 4 个短语，只输出 JSON 字符串数组。"
}

struct ThemeSettingsView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var photo: PhotosPickerItem?
    @State private var backgroundImage: UIImage?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("主题") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                        ForEach(KeyboardTheme.choices, id: \.id) { choice in
                            let t = KeyboardTheme.resolve(id: choice.id, dark: colorScheme == .dark)
                            ThemeSwatch(theme: t, name: choice.name, selected: store.settings.themeID == choice.id)
                                .onTapGesture {
                                    store.objectWillChange.send()
                                    store.settings.themeID = choice.id
                                }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    if let backgroundImage {
                        Image(uiImage: backgroundImage)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 140)
                            .clipped()
                            .opacity(store.settings.backgroundImageOpacity)
                            .listRowInsets(EdgeInsets())
                    }
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(backgroundImage == nil ? "选择背景图" : "更换背景图", systemImage: "photo")
                    }
                    if backgroundImage != nil {
                        VStack(alignment: .leading) {
                            Text("背景图不透明度")
                            Slider(value: store.binding(\.backgroundImageOpacity), in: 0.2 ... 1)
                        }
                        Button("移除背景图", role: .destructive) { removeBackground() }
                    }
                    if let message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("自定义背景")
                } footer: {
                    Text("背景图保存在 App Group 共享目录里，键盘开启“完全访问”后才能读取。")
                }
                .disabled(!store.appGroupAvailable)
            }
            .navigationTitle("皮肤")
            .onAppear(perform: loadBackground)
            .onChange(of: photo) { item in
                guard let item else { return }
                item.loadTransferable(type: Data.self) { result in
                    DispatchQueue.main.async {
                        if case let .success(data?) = result, let image = UIImage(data: data) {
                            saveBackground(image)
                        } else {
                            message = "读取图片失败"
                        }
                    }
                }
            }
        }
    }

    private func loadBackground() {
        guard let url = SharedSettings.backgroundImageURL else {
            message = "没有 App Group 权限，无法设置背景图。"
            return
        }
        backgroundImage = UIImage(contentsOfFile: url.path)
    }

    private func saveBackground(_ image: UIImage) {
        guard let url = SharedSettings.backgroundImageURL else { return }
        // 缩小到键盘大小附近，减少键盘扩展的内存占用
        let maxSide: CGFloat = 1400
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = resized.jpegData(compressionQuality: 0.8) else { return }
        do {
            try data.write(to: url, options: .atomic)
            backgroundImage = resized
            message = "已保存。重新打开键盘后生效。"
        } catch {
            message = "保存失败：\(error.localizedDescription)"
        }
    }

    private func removeBackground() {
        if let url = SharedSettings.backgroundImageURL { try? FileManager.default.removeItem(at: url) }
        backgroundImage = nil
        message = nil
    }
}

struct ThemeSwatch: View {
    let theme: KeyboardTheme
    let name: String
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 3) {
                ForEach(0 ..< 3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 3).fill(Color(theme.key))
                }
                RoundedRectangle(cornerRadius: 3).fill(Color(theme.accent))
            }
            .frame(height: 22)
            Text(name)
                .font(.caption)
                .foregroundStyle(Color(theme.text))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(theme.background)))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(selected ? Color(theme.accent) : Color.gray.opacity(0.3), lineWidth: selected ? 3 : 1)
        )
    }
}

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("隐私") {
                    Text("离线模式：键盘不访问网络。选词记录和自造词只保存在键盘扩展自己的存储里，不会上传。")
                    Text("联网模式：云输入只发送正在输入的拼音字母；AI 联想会发送光标前最多 300 个字，AI 帮写会发送你选中的文字或光标前的文字。请求直接发给你在“联网”页填写的服务。")
                    Text("在密码框里系统会自动换回系统键盘，灵犀输入法不会收到密码输入。")
                }
                Section("词库来源") {
                    Text("拼音词库：Android 开源项目 PinyinIME（Apache License 2.0），约 5.5 万条。")
                    Text("五笔 86 码表：RIME rime-wubi（LGPL-3.0，源自极点五笔），约 8.7 万条。")
                }
                Section("版本") {
                    Text("灵犀输入法 " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"))
                }
            }
            .navigationTitle("关于")
        }
    }
}
