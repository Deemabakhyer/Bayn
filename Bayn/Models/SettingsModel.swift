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

struct BaynSettingsState: Equatable {
	/// القيمة اللي عندها المصحف يبقى على صفحة الـ١٥ سطر
	static let defaultFontSize = 25

	var lineSpacing: CGFloat = 0
	var wordSpacing: CGFloat = 0
	var showTashkeel: Bool = true
	var fontSize: Int = BaynSettingsState.defaultFontSize
	var fontStyle: QuranFontStyle = .readable
}
