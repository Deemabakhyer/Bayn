//
//  IndexView.swift
//  Bayn
//
//  Created by Renad Almuhaysini on 18/07/1448 AH.
//

import SwiftUI

struct IndexView: View {

    @State private var viewModel: IndexViewModel
    @Environment(\.colorScheme) private var colorScheme
    /// الخط من الإعدادات: مقروء إذا اختاره المستخدم، وإلا ثمانية
    @AppStorage("bayn.fontStyle") private var fontStyleRaw: String = QuranFontStyle.uthmani.rawValue
    private var fontStyle: QuranFontStyle { QuranFontStyle(rawValue: fontStyleRaw) ?? .uthmani }

    /// ينقل للمصحف بعد ما نختار سورة
    private let onOpenMushaf: () -> Void

    init(mushaf: MushafViewModel, onOpenMushaf: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: IndexViewModel(mushaf: mushaf))
        self.onOpenMushaf = onOpenMushaf
    }

    private var theme: IndexTheme { IndexTheme(isDark: colorScheme == .dark) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                title
                if let reading = viewModel.continueReading, viewModel.searchText.isEmpty {
                    continueCard(reading)
                }
                searchField
                if viewModel.showsNoResults {
                    noResults
                } else {
                    surahList
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(theme.background.ignoresSafeArea())
    }

    // MARK: - Title

    private var title: some View {
        Text("الفهرس")
            .font(AppFont.bayn(.thmanyahBold, size: 34, style: fontStyle))
            .foregroundStyle(theme.text)
            .background(alignment: .trailing) {
                IndexTitleBurst()
                    .stroke(theme.burst, lineWidth: 1.2)
                    .frame(width: 70, height: 70)
                    .offset(x: 8, y: -12)
            }
            .overlay(alignment: .bottom) {
                IndexTitleUnderline()
                    .stroke(theme.underline, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(height: 16)
                    .padding(.horizontal, -12)
                    .offset(y: 18)
            }
            .padding(.top, 12)
            .padding(.bottom, 14)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Continue reading card

    private func continueCard(_ reading: ContinueReading) -> some View {
        Button(action: onOpenMushaf) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("أكمل من حيث توقفت")
                        .font(AppFont.bayn(.thmanyahRegular, size: 13, style: fontStyle))
                        .foregroundStyle(theme.cardCaption)

                    Text(reading.title)
                        .font(AppFont.bayn(.thmanyahBold, size: 22, style: fontStyle))
                        .foregroundStyle(Color.Parchment)

                    Spacer(minLength: 14)

                    Text(reading.progress)
                        .font(AppFont.bayn(.thmanyahMedium, size: 12, style: fontStyle))
                        .foregroundStyle(Color.Moss)
                        .frame(width: 124, height: 32)
                        .background(Capsule().fill(theme.chip))
                }

                Spacer()

                IndexOpenBook()
                    .stroke(theme.cardArt, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 112, height: 64)
            }
            .padding(20)
            .frame(height: 150)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(theme.card)
                    .shadow(color: theme.cardShadow, radius: 14, y: 8)
            )
            .overlay(alignment: .topTrailing) {
                Image(systemName: "moon")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(theme.cardArt)
                    .padding(18)
            }
            .overlay(alignment: .top) {
                Image(systemName: "sparkle")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.cardArt)
                    .offset(x: 30, y: 20)
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "sparkle")
                    .font(.system(size: 8))
                    .foregroundStyle(theme.cardArt)
                    .padding(20)
            }
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("أكمل القراءة، \(reading.title)، \(reading.progress)")
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.fieldText.opacity(0.6))

            TextField(
                "",
                text: $viewModel.searchText,
                prompt: Text(theme.placeholder).foregroundStyle(theme.fieldText.opacity(0.55))
            )
            .font(AppFont.bayn(.thmanyahRegular, size: 15, style: fontStyle))
            .foregroundStyle(theme.fieldText)
            .submitLabel(.search)
            .autocorrectionDisabled()
            // الكتابة تبدأ من اليمين دائمًا، حتى لو لغة الجهاز إنجليزي
            .multilineTextAlignment(.trailing)
            .environment(\.layoutDirection, .leftToRight)

            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.fieldText.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("مسح البحث")
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 48)
        .background(Capsule().fill(theme.field))
    }

    private var noResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 28, weight: .light))
            Text("ما لقينا سورة بهذا الاسم")
                .font(AppFont.bayn(.thmanyahMedium, size: 15, style: fontStyle))
        }
        .foregroundStyle(theme.secondaryText)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Surah list

    private var surahList: some View {
        let surahs = viewModel.visibleSurahs

        return LazyVStack(spacing: 0) {
            ForEach(surahs) { surah in
                Button {
                    viewModel.open(surah)
                    onOpenMushaf()
                } label: {
                    IndexSurahRow(surah: surah, theme: theme, fontStyle: fontStyle)
                }
                .buttonStyle(.plain)

                if surah.id != surahs.last?.id {
                    Rectangle()
                        .fill(theme.divider)
                        .frame(height: 1)
                        .padding(.leading, 68)
                        .padding(.trailing, 16)
                }
            }
        }
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(theme.list)
        )
    }
}

// MARK: - Theme (فاتح / داكن)

/// ألوان الفهرس حسب وضع الجهاز، بنفس طريقة BookmarkTheme
struct IndexTheme {
    let isDark: Bool

    // الصفحة
    var background: Color    { isDark ? .Moss : .Parchment }
    var text: Color          { isDark ? .Parchment : .Moss }
    var secondaryText: Color { isDark ? .Parchment.opacity(0.85) : .Moss.opacity(0.5) }
    var burst: Color         { isDark ? .Parchment.opacity(0.45) : .Lilac.opacity(0.5) }
    var underline: Color     { .Lilac }

    // كرت أكمل القراءة
    var card: Color          { isDark ? .Mauve : .Fern }
    var cardCaption: Color   { isDark ? .Parchment.opacity(0.75) : .Lilac }
    var cardArt: Color       { isDark ? .Parchment.opacity(0.85) : .Lilac }
    var cardShadow: Color    { isDark ? .black.opacity(0.35) : .Moss.opacity(0.25) }
    var chip: Color          { isDark ? .Sage : .Parchment }

    // البحث
    var field: Color         { isDark ? .Parchment : .Sage.opacity(0.55) }
    var fieldText: Color     { .Moss }
    var placeholder: String  { "البحث عن سورة" }   // بدون صيغة مذكر أو مؤنث

    // القائمة
    var list: Color          { isDark ? .Fern : .Sage.opacity(0.55) }
    var divider: Color       { isDark ? .Parchment.opacity(0.7) : .Parchment.opacity(0.9) }
    var numberCircle: Color  { .Parchment }
    var numberText: Color    { .Moss }
}

// MARK: - Row

private struct IndexSurahRow: View {
    let surah: Surah
    let theme: IndexTheme
    var fontStyle: QuranFontStyle = .uthmani

    var body: some View {
        HStack(spacing: 14) {
            Text(surah.number.arabicDigits)
                .font(AppFont.bayn(.thmanyahMedium, size: 14, style: fontStyle))
                .foregroundStyle(theme.numberText)
                .frame(width: 38, height: 38)
                .background(Circle().fill(theme.numberCircle))

            Text(surah.name)
                .font(AppFont.bayn(.thmanyahRegular, size: 21, style: fontStyle))
                .foregroundStyle(theme.text)

            Spacer()

            Text("\(surah.ayahCount.arabicDigits) آية")
                .font(AppFont.bayn(.thmanyahRegular, size: 12, style: fontStyle))
                .foregroundStyle(theme.secondaryText)
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("سورة \(surah.name)، \(surah.ayahCount) آية")
    }
}

// MARK: - Drawings

/// الشمس الخفيفة ورا العنوان
private struct IndexTitleBurst: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<26 {
            let a = CGFloat(i) / 26 * 2 * .pi
            let len = i.isMultiple(of: 2) ? r : r * 0.78
            p.move(to: CGPoint(x: c.x + cos(a) * r * 0.12, y: c.y + sin(a) * r * 0.12))
            p.addLine(to: CGPoint(x: c.x + cos(a) * len, y: c.y + sin(a) * len))
        }
        return p
    }
}

/// الخط المرسوم باليد تحت العنوان
private struct IndexTitleUnderline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.maxX, y: r.minY + 2))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.35),
                       control: CGPoint(x: r.midX, y: r.minY + r.height * 0.6))
        p.move(to: CGPoint(x: r.minX + r.width * 0.30, y: r.maxY - 4))
        p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.08, y: r.maxY),
                       control: CGPoint(x: r.minX + r.width * 0.18, y: r.maxY - 6))
        return p
    }
}

/// رسمة الكتاب المفتوح في الكرت
private struct IndexOpenBook: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.midX + x / 180 * r.width, y: r.minY + (y + 44) / 98 * r.height)
        }
        var p = Path()
        for s: CGFloat in [1, -1] {
            p.addLines([pt(0, -30), pt(s * 20, -40), pt(s * 48, -44), pt(s * 78, -36),
                        pt(s * 82, 38), pt(s * 52, 32), pt(s * 22, 36), pt(0, 46)])
        }
        p.move(to: pt(0, -30)); p.addLine(to: pt(0, 46))
        p.addLines([pt(-86, -30), pt(-90, 48), pt(-50, 42), pt(0, 54), pt(50, 42), pt(90, 48), pt(86, -30)])
        for i in 0..<4 {
            let y = CGFloat(-22 + i * 14)
            p.addLines([pt(12, y), pt(32, y - 4), pt(64, y - 3)])
            p.addLines([pt(-12, y), pt(-32, y - 4), pt(-56 + CGFloat(i % 2) * 10, y - 3)])
        }
        return p
    }
}

#Preview("Light") {
    IndexView(mushaf: MushafViewModel())
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    IndexView(mushaf: MushafViewModel())
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
}

extension AppFont {
    /// ثمانية بالوزن المطلوب، أو مقروء إذا اختاره المستخدم من الإعدادات
    static func bayn(_ font: AppFont, size: CGFloat, style: QuranFontStyle) -> Font {
        style == .readable ? AppFont.maqroo.font(size: size) : font.font(size: size)
    }
}
