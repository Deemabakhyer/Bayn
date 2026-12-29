//
//  PageView.swift
//  Bayn
//

import SwiftUI

/// صفحة وحدة من المصحف: نفس أسطر المصحف المطبوع (١٥ سطر)
struct PageView: View {

    let page: Page
    var viewModel: MushafViewModel

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("bayn.appearance") private var storedAppearanceRaw: String = AppearanceMode.dark.rawValue
    /// السطر اللي عليه المسطرة (إذا ما فيه آية محددة)
    @State private var rulerLine: Int?

    private var isDarkMode: Bool {
        if let mode = AppearanceMode(rawValue: storedAppearanceRaw) {
            return mode == .dark
        }
        return colorScheme == .dark
    }

    var body: some View {
        let lineHeight = viewModel.lineHeight

        VStack(spacing: 0) {

            // فوق: اسم السورة والجزء (إلا أول صفحة من السورة، فيها الزخرفة)
            Group {
                if page.lines.first?.kind != .surahTitle,
                   let sura = page.lines.first(where: { $0.kind == .text })?.sura,
                   let surah = viewModel.surah(sura) {
                    PageTopRow(surahName: surah.name, juz: page.juz, fontName: viewModel.uiFontName)
                } else {
                    Color.clear
                }
            }
            .frame(height: MushafLayout.topArea)

            Spacer(minLength: 0)

            // الأسطر
            VStack(spacing: 0) {
                ForEach(page.lines.indices, id: \.self) { index in
                    row(index)
                        .frame(height: lineHeight)
                }
            }

            Spacer(minLength: 0)

            // تحت: رقم الصفحة
            Text(page.number.arabicDigits)
                .font(.custom(viewModel.uiFontName, size: 13))
                .foregroundStyle(Color("Font").opacity(0.6))
                .frame(height: MushafLayout.bottomArea)
        }
        .padding(.horizontal, MushafLayout.sidePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // تاب على مكان فاضي في الصفحة
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { viewModel.tapPage() }
        }
        .preferredColorScheme(isDarkMode ? .dark : .light)
    }

    // MARK: - السطر

    @ViewBuilder
    private func row(_ index: Int) -> some View {
        let line = page.lines[index]
        let isTarget = rulerTargets.contains(index)
        let isDimmed = viewModel.isActive(.ruler) && !isTarget
        let darkCard = isTarget && isDarkMode

        Group {
            switch line.kind {
            case .surahTitle:
                if let surah = viewModel.surah(line.sura) {
                    SurahHeader(surah: surah, juz: page.juz, uiFontName: viewModel.uiFontName,
                                quranFontName: viewModel.quranFontName,
                                nameSize: viewModel.fontSize * 1.2)
                        .contentShape(Rectangle())
                        .onTapGesture { viewModel.tapPage() }
                }

            case .bismillah:
                // البسملة: نفس بسملة الفاتحة (أول آية في باقي السور ما فيها بسملة)
                Text(viewModel.displayText(for: line.text, ayahID: "1:1"))
                    .font(.custom(viewModel.quranFontName, size: viewModel.fontSize))
                    .foregroundStyle(Color(darkCard ? "Primary" : "Font"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { viewModel.tapPage() }

            case .text:
                MushafLineView(
                    line: viewModel.resolvedLine(line),
                    fontName: viewModel.quranFontName,
                    fontSize: viewModel.fontSize,
                    isDark: isDarkMode,
                    textColorName: darkCard ? "Primary" : "Font",
                    hiddenIDs: viewModel.hiddenIDs(on: page),
                    highlightedIDs: highlighted,
                    spokenAyahID: viewModel.trackedAyahID,
                    spokenWords: viewModel.trackedWords,
                    wrongWords: viewModel.recitation.wrongWords,
                    revealedWords: viewModel.recitation.revealedWords,
                    rulerDragEnabled: viewModel.isActive(.ruler) && viewModel.selectedAyahID == nil,
                    slotHeight: viewModel.lineHeight,
                    onTap: { ayahID in tap(line: index, ayahID: ayahID) },
                    onLongPress: { ayahID in viewModel.selectAyah(ayahID) },
                    onRulerDrag: { offset in moveRuler(to: index + offset) }
                )
                .padding(.vertical, -MushafLayout.overdraw(lineHeight: viewModel.lineHeight))
            }
        }
        .frame(maxWidth: .infinity)
        .opacity(isDimmed ? 0.35 : 1)
        .background {
            if isTarget {
                // بطاقة المسطرة: تمتد لين أطراف الشاشة مثل التصميم
                RoundedRectangle(cornerRadius: 16)
                    .fill(isDarkMode ? Color("Font") : Color.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    .padding(.horizontal, -12)
            }
        }
    }

    /// الآيات الملونة: المحددة واللي عليها علامة (إذا المسطرة مطفية)
    private var highlighted: Set<String> {
        guard !viewModel.isActive(.ruler) else { return [] }
        var ids = viewModel.bookmarks
        if let selected = viewModel.selectedAyahID { ids.insert(selected) }
        return ids
    }

    // MARK: - المسطرة

    /// الأسطر اللي عليها المسطرة: أسطر الآية المحددة، أو السطر اللي اختاره المستخدم
    private var rulerTargets: Set<Int> {
        guard viewModel.isActive(.ruler) else { return [] }
        if let selected = viewModel.selectedAyahID {
            return Set(page.lines.indices.filter { i in
                page.lines[i].segments.contains { $0.ayahID == selected }
            })
        }
        if let rulerLine { return [rulerLine] }
        return page.lines.firstIndex { $0.kind == .text }.map { [$0] } ?? []
    }

    private func tap(line index: Int, ayahID: String?) {
        if viewModel.selectedAyahID != nil {
            viewModel.clearSelection()
        } else if viewModel.isActive(.ruler) {
            rulerLine = index      // المسطرة تنتقل للسطر اللي انضغط
        } else {
            viewModel.barsVisible.toggle()
        }
    }

    /// سحب المسطرة: تنتقل لأقرب سطر آيات
    private func moveRuler(to index: Int) {
        guard viewModel.selectedAyahID == nil, !page.lines.isEmpty else { return }
        let target = min(max(0, index), page.lines.count - 1)
        if page.lines[target].kind == .text {
            rulerLine = target
        }
    }
}

// MARK: - السطر الصغير فوق الصفحة

struct PageTopRow: View {
    let surahName: String
    let juz: Int
    let fontName: String

    var body: some View {
        HStack {
            Text(surahName)
            Spacer()
            Text("الجزء \(juz.arabicDigits)")
        }
        .font(.custom(fontName, size: 13))
        .foregroundStyle(Color("Font").opacity(0.6))
    }
}

// MARK: - رأس السورة (مؤقت لين يجي التصميم الجديد)

struct SurahHeader: View {
    let surah: Surah
    let juz: Int
    let uiFontName: String
    let quranFontName: String
    let nameSize: CGFloat

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            Text(surah.name)
                .font(.custom(quranFontName, size: nameSize))
                .foregroundStyle(Color("Font"))
                .padding(.horizontal, 10)
                .background {
                    Image("SurahOrnament")
                        .resizable()
                        .scaledToFit()
                        .frame(width: nameSize * 3.8)
                        .offset(y: 4)
                }

            Text("الجزء \(juz.arabicDigits) · \(surah.ayahCount.arabicDigits) آيات")
                .font(.custom(uiFontName, size: 11))
                .foregroundStyle(Color("Font").opacity(0.5))

            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}
