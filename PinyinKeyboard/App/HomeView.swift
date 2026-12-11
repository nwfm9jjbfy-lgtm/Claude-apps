import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var testText = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("灵犀输入法")
                            .font(.largeTitle.bold())
                        Text("全拼 · 九宫格 · 双拼 · 五笔 · 英文。离线可用，联网后更聪明。")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }

                Section("第一步：添加键盘") {
                    StepRow(number: 1, text: "打开 设置 → 通用 → 键盘 → 键盘 → 添加新键盘")
                    StepRow(number: 2, text: "在“第三方键盘”里选择“灵犀输入法”")
                    StepRow(number: 3, text: "输入时长按或点按 🌐 键切换到灵犀输入法")
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("打开设置", systemImage: "gear")
                    }
                }

                Section {
                    StepRow(number: 4, text: "（可选）在 设置 → 灵犀输入法 → 键盘 里打开“允许完全访问”")
                    Text("完全访问只在联网模式下需要：云输入、AI 联想和帮写要用网络；震动反馈、读取剪贴板、自定义背景、与本 App 同步设置也需要它。离线模式下不需要开启，键盘不会发出任何网络请求。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("第二步：选择模式")
                }

                Section("当前模式") {
                    Picker("模式", selection: store.binding(\.onlineMode)) {
                        Text("离线模式").tag(false)
                        Text("联网模式").tag(true)
                    }
                    .pickerStyle(.segmented)
                    Text(store.settings.onlineMode
                         ? "联网模式：在本地词库之外，加上云输入整句和 AI 联想、AI 帮写。键盘需要开启“完全访问”。"
                         : "离线模式：所有输入都在本机完成，词库内置，学习记录只保存在键盘里。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if !store.appGroupAvailable {
                        Label("这个安装包没有 App Group 权限，App 里的设置无法同步到键盘。可以直接在键盘上点 ⚙ 修改设置。", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section("试一试") {
                    TextField("在这里切换到灵犀输入法试打", text: $testText, axis: .vertical)
                        .lineLimit(3 ... 8)
                        .focused($focused)
                    if !testText.isEmpty {
                        Button("清空") { testText = "" }
                    }
                }

                Section("小技巧") {
                    TipRow(symbol: "hand.draw", text: "在空格键上左右滑动可以移动光标")
                    TipRow(symbol: "arrow.left.arrow.right", text: "“中/英”键切换中英文；工具栏的 ⌨︎ 按钮切换输入方案")
                    TipRow(symbol: "textformat.abc", text: "全拼支持简拼（zg → 中国）和整句输入；输入时“，”键变成分词键")
                    TipRow(symbol: "square.grid.3x3", text: "九宫格左侧列表可以选定拼音")
                    TipRow(symbol: "sparkles", text: "联网模式下工具栏的 ✨ 可以续写、润色、翻译、写回复")
                    TipRow(symbol: "brain", text: "选过的词会排到前面，分几次选出来的词会自动记成新词")
                }
            }
            .navigationTitle("开始")
        }
    }
}

struct StepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.accentColor.opacity(0.15)))
            Text(text)
        }
    }
}

struct TipRow: View {
    let symbol: String
    let text: String

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.accentColor)
        }
    }
}
