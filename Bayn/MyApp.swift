import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            AppEntryView()
        }
    }
}

struct AppEntryView: View {

    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = true

    var body: some View {
        ZStack {
            RootView()
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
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
    }
}
