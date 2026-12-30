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
		/// كل تغيير ينحفظ على طول
		var state: BaynSettingsState {
			get { storedState }
			set {
				let old = storedState
				storedState = newValue
				save(changesFrom: old)
			}
		}
		private var storedState: BaynSettingsState
		let previewText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
		static let fontSizeRange = 10...50
		let minFontSize = fontSizeRange.lowerBound
		let maxFontSize = fontSizeRange.upperBound

		private enum Keys {
			static let showTashkeel = "bayn.showTashkeel"
			static let fontStyle = "bayn.fontStyle"
			static let fontSize = "bayn.fontSize"
			static let lineSpacing = "bayn.lineSpacing"
			static let wordSpacing = "bayn.wordSpacing"
		}

		private let defaults: UserDefaults

		init(initialState: BaynSettingsState = BaynSettingsState(), defaults: UserDefaults = .standard) {
			self.defaults = defaults

			// نرجع الإعدادات المحفوظة
			var saved = initialState
			saved.fontStyle = QuranFontStyle(rawValue: defaults.string(forKey: Keys.fontStyle) ?? "") ?? .uthmani
			saved.showTashkeel = defaults.object(forKey: Keys.showTashkeel) as? Bool ?? true
			if let size = defaults.object(forKey: Keys.fontSize) as? Int {
				saved.fontSize = min(max(size, Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
			}
			if let spacing = defaults.object(forKey: Keys.lineSpacing) as? Double {
				saved.lineSpacing = CGFloat(spacing)
			}
			if let spacing = defaults.object(forKey: Keys.wordSpacing) as? Double {
				saved.wordSpacing = CGFloat(spacing)
			}
			storedState = saved
		}

		private func save(changesFrom old: BaynSettingsState) {
			if state.fontStyle != old.fontStyle { defaults.set(state.fontStyle.rawValue, forKey: Keys.fontStyle) }
			if state.showTashkeel != old.showTashkeel { defaults.set(state.showTashkeel, forKey: Keys.showTashkeel) }
			if state.fontSize != old.fontSize { defaults.set(state.fontSize, forKey: Keys.fontSize) }
			if state.lineSpacing != old.lineSpacing { defaults.set(Double(state.lineSpacing), forKey: Keys.lineSpacing) }
			if state.wordSpacing != old.wordSpacing { defaults.set(Double(state.wordSpacing), forKey: Keys.wordSpacing) }
		}

		/// معاينة الآية حسب الخط والتشكيل وتباعد الكلمات
		var formattedPreviewText: AttributedString {
			var text = AttributedString()
			for character in QuranTextSource.previewText(
				fallback: previewText,
				showTashkeel: state.showTashkeel,
				fontStyle: state.fontStyle
			) {
				var piece = AttributedString(String(character))
				if character == " " || character == "\u{00A0}" {
					piece.kern = state.wordSpacing
				}
				text += piece
			}
			return text
		}

		func commitFontSize(_ raw: String) {
			if let parsed = parseFontSizeInput(raw) {
				setFontSize(parsed)
			}
		}

		var arabicFontSizeLabel: String {
			state.fontSize.formatted(.number.locale(Locale(identifier: "ar")))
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

	// MARK: - Fonts & Text Sources

	private enum QuranTextSource {
		static let uthmaniLines: [String] = loadLines(named: "quran-uthmani")
		static let simpleLines: [String] = loadLines(named: "quran-simple")
		static let simpleCleanLines: [String] = loadLines(named: "quran-simple-clean")

		static func previewText(
			fallback: String,
			showTashkeel: Bool,
			fontStyle: QuranFontStyle = .uthmani,
			index: Int = 0
		) -> String {
			let source: [String]
			if !showTashkeel {
				source = simpleCleanLines
			} else if fontStyle == .readable {
				source = simpleLines
			} else {
				source = uthmaniLines
			}
			if source.indices.contains(index) {
				return source[index]
			}
			return showTashkeel ? fallback : fallback.strippingArabicDiacritics
		}

		private static func loadLines(named resource: String) -> [String] {
			guard let url = Bundle.main.url(forResource: resource, withExtension: "txt")
				?? Bundle.main.url(forResource: resource, withExtension: nil),
				  let content = try? String(contentsOf: url, encoding: .utf8)
			else {
				return []
			}
			return content
				.components(separatedBy: .newlines)
				.map { line in
					let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
					if let lastPart = trimmed.split(separator: "|").last {
						return lastPart.trimmingCharacters(in: .whitespacesAndNewlines)
					}
					return trimmed
				}
				.filter { !$0.isEmpty }
		}
	}

	private extension String {
		var strippingArabicDiacritics: String {
			unicodeScalars.filter { scalar in
				!(0x064B...0x065F).contains(scalar.value) &&
				scalar.value != 0x0670 &&
				!(0x06D6...0x06ED).contains(scalar.value)
			}
			.map(String.init)
			.joined()
		}
	}
