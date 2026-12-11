import SwiftUI

@main
struct LingxiApp: App {
    @StateObject private var store = SettingsStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}

/// 把共享设置包装成 SwiftUI 可观察对象
final class SettingsStore: ObservableObject {
    let settings = SharedSettings(useAppGroup: true)

    func binding<T>(_ keyPath: ReferenceWritableKeyPath<SharedSettings, T>) -> Binding<T> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: {
                self.objectWillChange.send()
                self.settings[keyPath: keyPath] = $0
            })
    }

    var appGroupAvailable: Bool { SharedSettings.appGroupAvailable }
}

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("开始", systemImage: "keyboard") }
            InputSettingsView()
                .tabItem { Label("输入", systemImage: "character.cursor.ibeam") }
            OnlineSettingsView()
                .tabItem { Label("联网", systemImage: "network") }
            ThemeSettingsView()
                .tabItem { Label("皮肤", systemImage: "paintpalette") }
            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
    }
}
