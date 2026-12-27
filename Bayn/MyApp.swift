import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            AppEntryView()
        }
    }
}

/// يعرض شاشة البداية أول مرة بس، وبعدها يفتح RootView على طول
struct AppEntryView: View {

    private static let splashKey = "hasSeenSplash"

    @State private var showSplash = !UserDefaults.standard.bool(forKey: splashKey)

    var body: some View {
        ZStack {
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1) // عشان يختفي بتلاشي فوق الشاشة الرئيسية
                    .task { await finishSplash() }
            } else {
                RootView()
                    .transition(.opacity)
            }
        }
    }

    private func finishSplash() async {
        do {
            try await Task.sleep(for: .seconds(2))
        } catch {
            return // انلغت المهمة: لا نسجل إن المستخدم شاف الشاشة
        }

        UserDefaults.standard.set(true, forKey: Self.splashKey)
        withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
    }
}
