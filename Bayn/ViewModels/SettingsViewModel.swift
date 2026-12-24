	//
	//  BaynSettingsViewModel.swift
	//  Bayn
	//
	//  Created by Fatemah Alsafiah on 22/12/2026.
	//

	import Foundation
	import Observation
	import SwiftUI

	@MainActor
	@Observable
	final class BaynSettingsViewModel {
		var state = BaynSettingsState()
		let previewText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
		let minFontSize = 10
		let maxFontSize = 50

		var arabicFontSizeLabel: String {
			state.fontSize.formatted(.number.locale(Locale(identifier: "ar")))
		}

		var preferredColorScheme: ColorScheme {
			state.appearance == .dark ? .dark : .light
		}

		func decrementFontSize() {
			guard state.fontSize > minFontSize else { return }
			state.fontSize -= 1
		}

		func incrementFontSize() {
			guard state.fontSize < maxFontSize else { return }
			state.fontSize += 1
		}

		func setFontSize(_ newValue: Int) {
			state.fontSize = min(max(newValue, minFontSize), maxFontSize)
		}

		func parseFontSizeInput(_ raw: String) -> Int? {
			let normalized = raw
				.trimmingCharacters(in: .whitespacesAndNewlines)
				.unicodeScalars
				.map { scalar -> Character in
					switch scalar.value {
					case 0x0660...0x0669: // ٠-٩
						return Character(UnicodeScalar(scalar.value - 0x0660 + 0x0030)!)
					case 0x06F0...0x06F9: // ۰-۹
						return Character(UnicodeScalar(scalar.value - 0x06F0 + 0x0030)!)
					default:
						return Character(scalar)
					}
				}
			return Int(String(normalized))
		}
	}
