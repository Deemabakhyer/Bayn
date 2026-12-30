//
//  ReadingColors.swift
//  Bayn
//
//  ألوان القراءة: المظهر (فاتح/داكن)، ولون الصفحة ولون الخط لكل وضع لحاله،
//  والحروف اللي يلقاها المستخدم صعبة بلون خاص
//

import SwiftUI
import UIKit

enum ReadingColors {

    // MARK: - المفاتيح

    enum Keys {
        static let appearance = "bayn.appearance"          // system / light / dark
        static let letterColors = "bayn.letterColors"      // JSON: {"ب": "#D64545"}
        static func page(dark: Bool) -> String { "bayn.colors.\(dark ? "dark" : "light").page" }
        static func text(dark: Bool) -> String { "bayn.colors.\(dark ? "dark" : "light").text" }
    }

    // MARK: - المظهر

    enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
        var title: String {
            switch self {
            case .system: "تلقائي"
            case .light: "فاتح"
            case .dark: "داكن"
            }
        }
        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    // MARK: - الألوان المتاحة ("" = لون التطبيق الأصلي)

    struct Swatch: Identifiable, Hashable {
        let hex: String
        let name: String
        var id: String { hex.isEmpty ? "default" : hex }
    }

    static func pageSwatches(dark: Bool) -> [Swatch] {
        dark ? [
            Swatch(hex: "", name: "الأصلي"),
            Swatch(hex: "#000000", name: "أسود"),
            Swatch(hex: "#1C1C1E", name: "رمادي"),
            Swatch(hex: "#14202C", name: "كحلي"),
            Swatch(hex: "#211B15", name: "بني"),
            Swatch(hex: "#1B2420", name: "أخضر"),
        ] : [
            Swatch(hex: "", name: "الأصلي"),
            Swatch(hex: "#FFFFFF", name: "أبيض"),
            Swatch(hex: "#FBF3D9", name: "كريمي"),
            Swatch(hex: "#E6F0F8", name: "أزرق"),
            Swatch(hex: "#E8F3E1", name: "أخضر"),
            Swatch(hex: "#F7E8EE", name: "وردي"),
        ]
    }

    static func textSwatches(dark: Bool) -> [Swatch] {
        dark ? [
            Swatch(hex: "", name: "الأصلي"),
            Swatch(hex: "#FFFFFF", name: "أبيض"),
            Swatch(hex: "#E8E2D2", name: "عاجي"),
            Swatch(hex: "#F4E3AE", name: "أصفر"),
            Swatch(hex: "#CFE2F4", name: "أزرق"),
        ] : [
            Swatch(hex: "", name: "الأصلي"),
            Swatch(hex: "#000000", name: "أسود"),
            Swatch(hex: "#3A3A3C", name: "رمادي"),
            Swatch(hex: "#1E3A5F", name: "كحلي"),
            Swatch(hex: "#3E2F27", name: "بني"),
        ]
    }

    /// ألوان الحروف الصعبة
    static let letterSwatches: [Swatch] = [
        Swatch(hex: "#D64545", name: "أحمر"),
        Swatch(hex: "#2F6FDB", name: "أزرق"),
        Swatch(hex: "#2E9E5B", name: "أخضر"),
        Swatch(hex: "#E08A1E", name: "برتقالي"),
        Swatch(hex: "#8E44AD", name: "بنفسجي"),
    ]

    /// الحروف اللي يقدر يختار منها
    static let letters: [Character] = Array("ابتثجحخدذرزسشصضطظعغفقكلمنهوي")

    // MARK: - القراءة من الإعدادات

    static func pageColor(hex: String) -> Color {
        hex.isEmpty ? Color("Primary") : Color(hex: hex)
    }

    static func textColor(hex: String) -> Color {
        hex.isEmpty ? Color("Font") : Color(hex: hex)
    }

    static func uiColor(hex: String) -> UIColor? {
        hex.isEmpty ? nil : UIColor(Color(hex: hex))
    }

    static func decodeLetters(_ json: String) -> [String: String] {
        guard let data = json.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return dict
    }

    static func encodeLetters(_ dict: [String: String]) -> String {
        guard let data = try? JSONEncoder().encode(dict) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// صور الحرف اللي تنحسب عليه (الألف بأشكاله، والياء والألف المقصورة)
    static func baseLetter(of char: Character) -> Character {
        switch char {
        case "أ", "إ", "آ", "ٱ", "ٲ", "ٳ": "ا"
        case "ى", "ئ", "ی": "ي"
        case "ؤ": "و"
        case "ک": "ك"
        default: char
        }
    }
}

// MARK: - بطاقات الإعدادات

/// شكل البطاقات نفسه حق صفحة الإعدادات
struct SettingsCardStyle {
    let isDark: Bool
    let fontStyle: QuranFontStyle

    var cardBackground: Color { isDark ? .Fern : .Sage }
    var accent: Color { isDark ? .Lilac : .Mauve }
    var primaryText: Color { isDark ? .Parchment : .Moss }
    var trackBackground: Color { isDark ? Color.Parchment.opacity(0.92) : Color.Parchment }
    var titleSize: CGFloat { fontStyle == .readable ? 20 : 16 }

    func title(_ text: String) -> some View {
        Text(text)
            .font(AppFont.ui(size: titleSize, style: fontStyle))
            .foregroundStyle(primaryText.opacity(0.9))
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    func caption(_ text: String) -> some View {
        Text(text)
            .font(AppFont.ui(size: 13, style: fontStyle))
            .foregroundStyle(primaryText.opacity(0.7))
            .multilineTextAlignment(.leading)
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

extension View {
    func settingsCard(_ style: SettingsCardStyle) -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(style.cardBackground.opacity(style.isDark ? 0.85 : 0.7))
            )
    }
}

/// المظهر: تلقائي / فاتح / داكن
struct AppearanceCard: View {
    let style: SettingsCardStyle
    @AppStorage(ReadingColors.Keys.appearance) private var appearance = ReadingColors.Appearance.system.rawValue

    var body: some View {
        VStack(alignment: .trailing, spacing: 16) {
            style.title("المظهر")
            HStack(spacing: 0) {
                // من اليمين: تلقائي، فاتح، داكن
                ForEach(ReadingColors.Appearance.allCases.reversed()) { option in
                    let isOn = appearance == option.rawValue
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { appearance = option.rawValue }
                    } label: {
                        Text(option.title)
                            .font(AppFont.ui(size: 17, style: style.fontStyle))
                            .foregroundStyle(isOn ? style.primaryText : Color.Moss.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background { if isOn { Capsule().fill(style.isDark ? Color.Fern : Color.Sage.opacity(0.85)) } }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Capsule().fill(style.trackBackground))
        }
        .settingsCard(style)
    }
}

/// لون الصفحة ولون الخط: كل وضع (فاتح/داكن) له إعداداته لحاله
struct ReadingColorsCard: View {
    let style: SettingsCardStyle
    /// الوضع اللي نعدل ألوانه (يبدأ بالوضع الحالي)
    @State private var editingDark: Bool

    @AppStorage(ReadingColors.Keys.page(dark: false)) private var lightPage = ""
    @AppStorage(ReadingColors.Keys.text(dark: false)) private var lightText = ""
    @AppStorage(ReadingColors.Keys.page(dark: true)) private var darkPage = ""
    @AppStorage(ReadingColors.Keys.text(dark: true)) private var darkText = ""

    init(style: SettingsCardStyle) {
        self.style = style
        _editingDark = State(initialValue: style.isDark)
    }

    private var page: Binding<String> { editingDark ? $darkPage : $lightPage }
    private var text: Binding<String> { editingDark ? $darkText : $lightText }

    var body: some View {
        VStack(alignment: .trailing, spacing: 16) {
            style.title("ألوان القراءة")

            // الوضع اللي تتعدل ألوانه
            HStack(spacing: 0) {
                ForEach([true, false], id: \.self) { dark in
                    let isOn = editingDark == dark
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { editingDark = dark }
                    } label: {
                        Text(dark ? "الوضع الداكن" : "الوضع الفاتح")
                            .font(AppFont.ui(size: 16, style: style.fontStyle))
                            .foregroundStyle(isOn ? style.primaryText : Color.Moss.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background { if isOn { Capsule().fill(style.isDark ? Color.Fern : Color.Sage.opacity(0.85)) } }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Capsule().fill(style.trackBackground))

            // معاينة
            Text("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ")
                .font(AppFont.quranPreview(size: 22, style: style.fontStyle))
                .foregroundStyle(editingDark && text.wrappedValue.isEmpty ? Color.Parchment
                                 : !editingDark && text.wrappedValue.isEmpty ? Color.Moss
                                 : Color(hex: text.wrappedValue))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(page.wrappedValue.isEmpty ? (editingDark ? Color.Moss : Color.Parchment)
                              : Color(hex: page.wrappedValue))
                )
                .environment(\.layoutDirection, .rightToLeft)

            style.caption("لون الصفحة")
            swatchRow(ReadingColors.pageSwatches(dark: editingDark), selection: page)

            style.caption("لون الخط")
            swatchRow(ReadingColors.textSwatches(dark: editingDark), selection: text)
        }
        .settingsCard(style)
    }

    private func swatchRow(_ swatches: [ReadingColors.Swatch], selection: Binding<String>) -> some View {
        HStack(spacing: 10) {
            ForEach(swatches) { swatch in
                let isOn = selection.wrappedValue == swatch.hex
                Button {
                    selection.wrappedValue = swatch.hex
                } label: {
                    ZStack {
                        Circle()
                            .fill(swatch.hex.isEmpty
                                  ? AnyShapeStyle(LinearGradient(colors: [.Parchment, .Moss], startPoint: .topTrailing, endPoint: .bottomLeading))
                                  : AnyShapeStyle(Color(hex: swatch.hex)))
                        Circle().strokeBorder(style.primaryText.opacity(0.25), lineWidth: 1)
                        if isOn {
                            Circle().strokeBorder(style.accent, lineWidth: 3)
                        }
                    }
                    .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// الحروف الصعبة: كل ضغطة على الحرف تغير لونه (بدون ← أحمر ← أزرق ← … ← بدون)
struct LetterColorsCard: View {
    let style: SettingsCardStyle
    @AppStorage(ReadingColors.Keys.letterColors) private var json = ""

    private var colors: [String: String] { ReadingColors.decodeLetters(json) }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            style.title("الحروف الصعبة")
            style.caption("اضغط على الحرف اللي تلقاه صعب عشان يتلون في المصحف، واضغط مرة ثانية لتغيير اللون")

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(ReadingColors.letters, id: \.self) { letter in
                    let hex = colors[String(letter)]
                    Button {
                        cycle(letter)
                    } label: {
                        Text(String(letter))
                            .font(AppFont.quranPreview(size: 24, style: .readable))
                            .foregroundStyle(hex.map { Color(hex: $0) } ?? style.primaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(style.trackBackground.opacity(hex == nil ? 0.35 : 0.9))
                            )
                            .overlay {
                                if let hex {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color(hex: hex), lineWidth: 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("حرف \(String(letter))")
                }
            }
            .environment(\.layoutDirection, .rightToLeft)

            if !colors.isEmpty {
                Button("إلغاء كل الألوان") { json = "" }
                    .font(AppFont.ui(size: 14, style: style.fontStyle))
                    .foregroundStyle(style.accent)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .settingsCard(style)
    }

    private func cycle(_ letter: Character) {
        var dict = colors
        let key = String(letter)
        let swatches = ReadingColors.letterSwatches.map(\.hex)
        if let current = dict[key], let i = swatches.firstIndex(of: current) {
            dict[key] = i + 1 < swatches.count ? swatches[i + 1] : nil
        } else {
            dict[key] = swatches.first
        }
        json = ReadingColors.encodeLetters(dict)
    }
}

#Preview("بطاقات الألوان") {
    let style = SettingsCardStyle(isDark: false, fontStyle: .uthmani)
    ScrollView {
        VStack(spacing: 18) {
            AppearanceCard(style: style)
            ReadingColorsCard(style: style)
            LetterColorsCard(style: style)
        }
        .padding(20)
    }
    .background(Color.Parchment)
    .environment(\.layoutDirection, .leftToRight)
}
