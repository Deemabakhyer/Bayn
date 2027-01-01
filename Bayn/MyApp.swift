import SwiftUI
import TipKit

@main struct MyApp: App {
    init() {
            try? Tips.configure()
        }

    var body: some Scene {
        WindowGroup {
            AppEntryView()
        }
    }
}

struct AppEntryView: View {

    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = true
    /// المظهر من الإعدادات: تلقائي / فاتح / داكن
    @AppStorage(ReadingColors.Keys.appearance) private var appearance = ReadingColors.Appearance.system.rawValue

    var body: some View {
        ZStack {
            RootView()
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .preferredColorScheme(ReadingColors.Appearance(rawValue: appearance)?.colorScheme)
        .task(id: scenePhase) { await finishSplash() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { showSplash = true }
        }
    }

    private func finishSplash() async {
        guard scenePhase == .active, showSplash else { return }

        do {
            try await Task.sleep(for: .seconds(2))
        } catch {
            return
        }

        withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
        AppTour.shared.isReady = true
    }
}
