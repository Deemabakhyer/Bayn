//
//  PageView.swift
//  Bayn
//

import SwiftUI

/// صفحة وحدة من المصحف: ١٥ سطر مثل المطبوع، أو نص ملفوف يتمرر إذا المستخدم غير الحجم أو التباعد
struct PageView: View {

    let page: Page
    var viewModel: MushafViewModel

    @Environment(\.colorScheme) private var colorScheme
    /// السطر اللي عليه المسطرة (إذا ما فيه آية محددة)
    @State private var rulerLine: Int?
    /// السحب من البسملة بدأ (عشان الاهتزاز يصير مرة وحدة)
    @GestureState private var isDraggingFromBismillah = false

    private var isDarkMode: Bool { colorScheme == .dark }

    private var userFontSize: Int { viewModel.userFontSize }
    private var lineSpacing: CGFloat { viewModel.lineSpacing }
    private var wordSpacing: CGFloat { viewModel.wordSpacing }

    private var isCustomLayout: Bool {
        userFontSize != BaynSettingsState.defaultFontSize || lineSpacing > 0 || wordSpacing > 0
    }

    /// حجم الإعدادات نسبة للحجم الافتراضي، مضروب في الحجم المناسب للشاشة
    private var fontSize: CGFloat {
        viewModel.fontSize * CGFloat(userFontSize) / CGFloat(BaynSettingsState.defaultFontSize)
    }

    private var rowHeight: CGFloat {
        // ارتفاع السطر يكبر ويصغر بنفس نسبة الخط، مبتدئ من ارتفاع صفحة المصحف (١٥ سطر).
        // (قبل كان حجم الخط × ١.٥٥، وهذا أصغر بكثير من ارتفاع الصفحة، فالأسطر تتلاصق لما يكبر الخط)
        viewModel.lineHeight * CGFloat(userFontSize) / CGFloat(BaynSettingsState.defaultFontSize)
    }

    private var rowSpacing: CGFloat { isCustomLayout ? lineSpacing : 0 }

    /// متى تبدأ الأسطر من فوق الصفحة بدل النص: في جزء عم، السورة اللي ما تكفي في صفحة،
    /// في صفحتها الأولى وفي تكملتها. (السورة اللي تكفي في صفحة، حتى لو جمعنا تكملتها، تبقى في النص)
    private var startsAtTop: Bool {
        guard page.juz == 30 else { return false }
        // تكملة سورة بدأت في الصفحة اللي قبل
        if page.lines.first?.kind != .surahTitle { return true }
        // السورة تبدأ هنا وتكمل في الصفحة اللي بعدها (index يبدأ من ١)
        guard page.index < viewModel.pages.count else { return false }
        return viewModel.pages[page.index].lines.first?.kind != .surahTitle
    }

    /// هامش سفلي إضافي فقط في وضع التمرير المخصص حتى لا يختفي آخر سطر خلف المشغل
    private var playerBottomClearance: CGFloat {
        (isCustomLayout && viewModel.barsVisible && viewModel.audio.isActive) ? 16 : 0
    }

    var body: some View {
        VStack(spacing: 0) {

            // فوق: رأس السورة إذا بدأت من أول الصفحة، وإلا اسم السورة والجزء
            ZStack {
                if page.lines.first?.kind == .surahTitle,
                   let suraNumber = page.lines.first?.sura,
                   let surah = viewModel.surah(suraNumber) {
                    SurahHeader(surah: surah, juz: page.juz, uiFontName: viewModel.uiFontName,
                                quranFontName: viewModel.quranFontName, nameSize: 30)
                } else if let suraNumber = page.lines.first(where: { $0.kind == .text })?.sura,
                          let surah = viewModel.surah(suraNumber) {
                    PageTopRow(surahName: surah.name, juz: page.juz, fontName: viewModel.uiFontName,
                               settingsVisible: viewModel.barsVisible)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: page.lines.first?.kind == .surahTitle ? 56 : MushafLayout.topArea)

            // الأسطر
            GeometryReader { geo in
                content(width: geo.size.width, height: geo.size.height)
                    .frame(width: geo.size.width, height: geo.size.height,
                           alignment: startsAtTop ? .top : .center)
            }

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
    }

    @ViewBuilder
    private func content(width: CGFloat, height: CGFloat) -> some View {
        let effectiveWidth = max(width, 1)
        if isCustomLayout {
            let lines = viewModel.reflow(page.lines, width: effectiveWidth, fontSize: fontSize,
                                         wordSpacing: wordSpacing)
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    rows(lines)
                        .padding(.vertical, MushafLayout.overdraw(lineHeight: rowHeight))
                        // إذا الآيات أقصر من الصفحة (مثل الفاتحة وأول البقرة) تبقى في النص، مو فوق
                        .frame(maxWidth: .infinity, minHeight: height, alignment: startsAtTop ? .top : .center)
                        // الضغط على مكان فاضي: ورا الأسطر (مو فوقها)، عشان ضغطة السطر توصل له وتنقل المسطرة
                        .background {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { viewModel.tapPage() }
                        }
                        // مسافة على اليمين واليسار عشان بطاقة المسطرة (أعرض من السطر شوي) ما تنقص
                        .padding(.horizontal, 14)
                }
                .padding(.horizontal, -14)
                // أول ما يبدأ المستخدم يمرر الصفحة، الأشرطة تختفي (قبل كان صعب يسكرها والصفحة تتمرر)
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting, viewModel.barsVisible, viewModel.selectedAyahID == nil {
                        viewModel.barsVisible = false
                    }
                }
                // الصفحة (والمسطرة) تمشي مع القارئ
                .onChange(of: viewModel.audio.currentWords) {
                    guard let index = spokenLine(in: lines) else { return }
                    followRuler(to: index)
                    withAnimation { proxy.scrollTo("row-\(index)", anchor: .center) }
                }
                // ونفس الشي مع المايك
                .onChange(of: viewModel.recitation.currentWordKey) {
                    guard let index = spokenLine(in: lines) else { return }
                    followRuler(to: index)
                    withAnimation { proxy.scrollTo("row-\(index)", anchor: .center) }
                }
            }
        } else {
            let lines = page.lines.map { viewModel.displayLine($0) }
            rows(lines)
                // المسطرة تمشي مع القارئ والمايك
                .onChange(of: viewModel.audio.currentWords) {
                    if let index = spokenLine(in: lines) { followRuler(to: index) }
                }
                .onChange(of: viewModel.recitation.currentWordKey) {
                    if let index = spokenLine(in: lines) { followRuler(to: index) }
                }
        }
    }

    /// المسطرة تنتقل للسطر اللي يقرأه القارئ أو المستخدم (إذا ما فيه آية محددة)
    private func followRuler(to index: Int) {
        guard viewModel.isActive(.ruler), viewModel.selectedAyahID == nil, rulerLine != index else { return }
        withAnimation(.smooth(duration: 0.25)) { rulerLine = index }
    }

    private func rows(_ lines: [MushafLine]) -> some View {
        VStack(spacing: rowSpacing) {
            ForEach(lines.indices, id: \.self) { index in
                row(index, in: lines)
                    .frame(height: rowHeight)
                    .id("row-\(index)")
            }
        }
        .background(alignment: .top) { rulerCard(in: lines) }
    }

    /// بطاقة المسطرة: بطاقة وحدة مدورة تغطي كل أسطرها (حتى لو الآية على أكثر من سطر)،
    /// بدون إطار، وتاخذ نص التباعد من فوق وتحت فتبقى بنفس الشكل لما يزيد التباعد
    @ViewBuilder
    private func rulerCard(in lines: [MushafLine]) -> some View {
        let targets = rulerTargets(in: lines)
        if let first = targets.min(), let last = targets.max() {
            let count = CGFloat(last - first + 1)
            let height = count * rowHeight + count * rowSpacing
            RoundedRectangle(cornerRadius: min(24, rowHeight * 0.45), style: .continuous)
                .fill(isDarkMode ? Color("Font") : Color.white)
                .shadow(color: .black.opacity(isDarkMode ? 0.08 : 0.12), radius: 14, y: 5)
                .frame(height: height)
                .padding(.horizontal, -12)
                .offset(y: CGFloat(first) * (rowHeight + rowSpacing) - rowSpacing / 2)
                .animation(.smooth(duration: 0.25), value: first)
                .allowsHitTesting(false)
        }
    }

    // MARK: - السطر

    @ViewBuilder
    private func row(_ index: Int, in lines: [MushafLine]) -> some View {
        let line = lines[index]
        let isTarget = rulerTargets(in: lines).contains(index)
        let isDimmed = viewModel.isActive(.ruler) && !isTarget
        let darkCard = isTarget && isDarkMode

        Group {
            switch line.kind {
            case .surahTitle:
                if index > 0, let surah = viewModel.surah(line.sura) {
                    SurahHeader(
                        surah: surah,
                        juz: page.juz,
                        uiFontName: viewModel.uiFontName,
                        quranFontName: viewModel.quranFontName,
                        nameSize: fontSize * 1.2
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { viewModel.tapPage() }
                } else {
                    // اسم السورة أول الصفحة ينرسم فوق، بس مكانه لازم يبقى (سطر فاضي)،
                    // وإلا الأسطر تطلع سطر لفوق والمسطرة تنرسم على السطر اللي بعد
                    Color.clear
                }

            case .bismillah:
                // البسملة كمان تتلون فيها الحروف الصعبة
                Text(coloredLetters(viewModel.bismillahText(line),
                                    base: darkCard ? Color("Primary") : viewModel.textColor(dark: isDarkMode)))
                    .font(.custom(viewModel.quranFontName, size: fontSize))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    // مع المسطرة: الضغط على البسملة ينقل المسطرة لها
                    .onTapGesture { tap(line: index, ayahID: nil) }
                    // والسحب من البسملة (ضغطة أطول شوي وبعدها سحب) ينزل المسطرة، مثل أسطر الآيات
                    .gesture(bismillahRulerDrag(index: index, in: lines),
                             including: viewModel.isActive(.ruler) && viewModel.selectedAyahID == nil ? .all : .subviews)

            case .text:
                MushafLineView(
                    line: line,
                    fontName: viewModel.quranFontName,
                    fontSize: fontSize,
                    wordSpacing: wordSpacing,
                    isDark: isDarkMode,
                    textColorName: darkCard ? "Primary" : "Font",
                    // لون الخط من الإعدادات (إلا على بطاقة المسطرة الداكنة)
                    customTextColor: darkCard ? nil : viewModel.textUIColor(dark: isDarkMode),
                    letterColors: viewModel.letterColors,
                    hiddenIDs: viewModel.hiddenIDs(on: page),
                    highlightedIDs: highlighted,
                    bookmarkedIDs: viewModel.bookmarks,
                    spokenAyahID: viewModel.trackedAyahID,
                    spokenWords: viewModel.trackedWords,
                    wrongWords: viewModel.recitation.wrongWords,
                    revealedWords: viewModel.recitation.revealedWords,
                    // المسطرة: ضغطة أطول شوي وبعدها سحب (حتى في الصفحة اللي تتمرر)
                    rulerDragEnabled: viewModel.isActive(.ruler) && viewModel.selectedAyahID == nil,
                    slotHeight: rowHeight + rowSpacing,
                    onTap: { ayahID in tap(line: index, ayahID: ayahID) },
                    onLongPress: { ayahID in viewModel.selectAyah(ayahID) },
                    onRulerDrag: { offset in moveRuler(to: index + offset, in: lines) }
                )
                .padding(.vertical, -MushafLayout.overdraw(lineHeight: rowHeight))
            }
        }
        .frame(maxWidth: .infinity)
        .opacity(isDimmed ? (isDarkMode ? 0.35 : 0.28) : 1)
    }

    /// النص بلونه، والحروف الصعبة كل حرف بلونه (مع حركاته)
    private func coloredLetters(_ text: String, base: Color) -> AttributedString {
        let colors = viewModel.letterColors
        var result = AttributedString()
        for char in text {
            var piece = AttributedString(String(char))
            if let first = char.unicodeScalars.first,
               let color = colors[ReadingColors.baseLetter(of: Character(first))] {
                piece.foregroundColor = Color(uiColor: color)
            } else {
                piece.foregroundColor = base
            }
            result += piece
        }
        return result
    }

    /// الآية الملونة: المحددة بس (اللي عليها علامة تطلع لها أيقونة على رقمها بدل التلوين)
    private var highlighted: Set<String> {
        guard !viewModel.isActive(.ruler) else { return [] }
        if let selected = viewModel.selectedAyahID { return [selected] }
        return []
    }

    private func spokenLine(in lines: [MushafLine]) -> Int? {
        guard let id = viewModel.trackedAyahID else { return nil }
        let word = viewModel.trackedWords?.lowerBound ?? 0
        return lines.indices.first { i in
            lines[i].segments.contains {
                $0.ayahID == id && word >= $0.firstWord && word < $0.firstWord + $0.wordCount
            }
        }
    }

    // MARK: - المسطرة

    /// الأسطر اللي عليها المسطرة: أسطر الآية المحددة، أو السطر اللي اختاره المستخدم
    private func rulerTargets(in lines: [MushafLine]) -> Set<Int> {
        guard viewModel.isActive(.ruler) else { return [] }
        if let selected = viewModel.selectedAyahID {
            return Set(lines.indices.filter { i in
                lines[i].segments.contains { $0.ayahID == selected }
            })
        }
        if let rulerLine { return [rulerLine] }
        // تبدأ من البسملة إذا كانت في الصفحة
        return lines.firstIndex { Self.isRulerLine($0) }.map { [$0] } ?? []
    }

    private func tap(line index: Int, ayahID: String?) {
        if viewModel.selectedAyahID != nil {
            viewModel.clearSelection()
        } else {
            // المسطرة ما تنتقل بالضغط، بالسحب بس
            viewModel.barsVisible.toggle()
        }
    }

    /// البسملة مو سطر آيات (ما فيها سحب المسطرة حق الأسطر)، فلها سحب لحالها
    private func bismillahRulerDrag(index: Int, in lines: [MushafLine]) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0))
            // نفس الاهتزاز الخفيف اللي في أسطر الآيات، أول ما يبدأ السحب (مرة وحدة، ويرجع لحاله لما يخلص)
            .updating($isDraggingFromBismillah) { value, started, _ in
                guard case .second(true, _) = value, !started else { return }
                started = true
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            .onChanged { value in
                guard case .second(true, let drag?) = value else { return }
                let slot = rowHeight + rowSpacing
                guard slot > 0 else { return }
                moveRuler(to: index + Int(floor(drag.location.y / slot)), in: lines)
            }
    }

    /// سحب المسطرة: تنتقل لأقرب سطر آيات
    private func moveRuler(to index: Int, in lines: [MushafLine]) {
        guard viewModel.selectedAyahID == nil, !lines.isEmpty else { return }
        let target = min(max(0, index), lines.count - 1)
        if Self.isRulerLine(lines[target]) {
            rulerLine = target
        }
    }

    /// المسطرة تقدر تقف على أسطر الآيات والبسملة
    private static func isRulerLine(_ line: MushafLine) -> Bool {
        line.kind == .text || line.kind == .bismillah
    }
}

// MARK: - السطر الصغير فوق الصفحة

struct PageTopRow: View {
    let surahName: String
    let juz: Int
    let fontName: String
    /// زر الإعدادات ظاهر فوق على اليسار: اسم الجزء يتحرك لليمين عشان ما يكون تحته
    var settingsVisible = false

    var body: some View {
        HStack {
            Text(surahName)
            Spacer()
            Text("الجزء \(juz.arabicDigits)")
                .padding(.trailing, settingsVisible ? 48 : 0)
        }
        .animation(.smooth(duration: 0.25), value: settingsVisible)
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
                    // الشعاع ورا اسم السورة أخف عشان الاسم يبان
                    Image("SurahOrnament")
                        .resizable()
                        .scaledToFit()
                        .frame(width: nameSize * 3.8)
                        .opacity(0.15)
                        .offset(y: 4)
                        .opacity(0.35)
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

#Preview {
    MushafView(viewModel: MushafViewModel())
        .environment(\.layoutDirection, .rightToLeft)
}
