import SwiftUI

@main struct MyApp: App {
	var body: some Scene {
		WindowGroup {
			BaynSettingsView()
				.environment(\.layoutDirection, .rightToLeft)
		}
	}}
