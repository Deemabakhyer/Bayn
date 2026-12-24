import Foundation

enum QuranFontStyle: String, CaseIterable, Identifiable, Equatable {
	case uthmani
	case readable

	var id: String { rawValue }

	var title: String {
		switch self {
		case .uthmani: "العثماني"
		case .readable: "مقروء"
		}
	}
}

enum LineGuideMode: String, CaseIterable, Identifiable, Equatable {
	case wordByWord
	case fullLine

	var id: String { rawValue }

	var title: String {
		switch self {
		case .wordByWord: "بالكلمة"
		case .fullLine: "سطر كامل"
		}
	}
}

enum AppearanceMode: String, CaseIterable, Identifiable, Equatable {
	case dark
	case light

	var id: String { rawValue }

	var title: String {
		switch self {
		case .dark: "داكن"
		case .light: "فاتح"
		}
	}
}

struct BaynSettingsState: Equatable {
	var lineSpacing: CGFloat = 0
	var wordSpacing: CGFloat = 0
	var showTashkeel: Bool = true
	var fontSize: Int = 25
	var fontStyle: QuranFontStyle = .readable
	var lineGuide: LineGuideMode = .fullLine
	var appearance: AppearanceMode = .dark
}
