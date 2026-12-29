import SwiftUI

// MARK: - Shared Keys

private enum BaynStorageKeys {
    static let showTashkeel = "bayn.showTashkeel"
    static let fontStyle = "bayn.fontStyle"
    static let fontSize = "bayn.fontSize"
    static let lineSpacing = "bayn.lineSpacing"
    static let wordSpacing = "bayn.wordSpacing"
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

// MARK: - View

struct BaynSettingsView: View {
    @State private var viewModel: BaynSettingsViewModel
    var onBack: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(BaynStorageKeys.showTashkeel) private var storedShowTashkeel: Bool = true
    @AppStorage(BaynStorageKeys.fontStyle) private var storedFontStyleRaw: String = QuranFontStyle.uthmani.rawValue
    @AppStorage(BaynStorageKeys.fontSize) private var storedFontSize: Int?
    @AppStorage(BaynStorageKeys.lineSpacing) private var storedLineSpacing: Double?
    @AppStorage(BaynStorageKeys.wordSpacing) private var storedWordSpacing: Double?

    @State private var uthmaniPreviewHeight: CGFloat?
    @State private var maqrooCompensation: CGFloat = 1.0
    @State private var fontSizeDraft: String = ""
    @FocusState private var isFontSizeFocused: Bool

    init(
        initialState: BaynSettingsState = BaynSettingsState(),
        onBack: (() -> Void)? = nil
    ) {
        let vm = BaynSettingsViewModel()
        vm.state = initialState
        _viewModel = State(initialValue: vm)
        self.onBack = onBack
    }

    private var fontStyle: QuranFontStyle { viewModel.state.fontStyle }
    private var isDark: Bool { colorScheme == .dark }

    private var cardTitleFontSize: CGFloat {
        fontStyle == .readable ? 20 : 16
    }

    private var screenBackground: Color { isDark ? .Moss : .Parchment }
    private var cardBackground: Color { isDark ? .Fern : .Sage }
    private var accent: Color { isDark ? .Lilac : .Mauve }
    private var trackBackground: Color { isDark ? Color.Parchment.opacity(0.92) : Color.Parchment }
    private var selectedSegmentFill: Color { isDark ? .Fern : .Sage.opacity(0.85) }
    private var primaryText: Color { isDark ? .Parchment : .Moss }
    private var selectedSegmentText: Color { isDark ? .Parchment : .Moss }
    private var unselectedSegmentText: Color { isDark ? .Moss : .Moss.opacity(0.55) }

    private var fontStyleBinding: Binding<QuranFontStyle> {
        Binding(
            get: { viewModel.state.fontStyle },
            set: { newValue in
                viewModel.state.fontStyle = newValue
                storedFontStyleRaw = newValue.rawValue
                maqrooCompensation = 1.0
                uthmaniPreviewHeight = nil
            }
        )
    }

    private var showTashkeelBinding: Binding<Bool> {
        Binding(
            get: { viewModel.state.showTashkeel },
            set: { newValue in
                viewModel.state.showTashkeel = newValue
                storedShowTashkeel = newValue
            }
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            backgroundLayer

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    headerBar
                        .padding(.top, 8)
                        .padding(.bottom, 6)

                    fontSizeCard
                    segmentedCard(
                        title: "الخط",
                        options: QuranFontStyle.allCases,
                        selection: fontStyleBinding,
                        label: \.title
                    )
                    sliderCard(
                        title: "تباعد الأسطر",
                        value: $viewModel.state.lineSpacing,
                        range: 0...24,
                        step: 1,
                        valueText: String(format: "%.0f", viewModel.state.lineSpacing)
                    )
                    sliderCard(
                        title: "تباعد الكلمات",
                        value: $viewModel.state.wordSpacing,
                        range: 0...16,
                        step: 1,
                        valueText: String(format: "%.0f", viewModel.state.wordSpacing)
                    )
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Locale(identifier: "ar"))
        .onAppear(perform: restoreSettings)
        .onChange(of: viewModel.state.fontSize) { _, size in
            storedFontSize = size
        }
        .onChange(of: viewModel.state.lineSpacing) { _, spacing in
            storedLineSpacing = Double(spacing)
        }
        .onChange(of: viewModel.state.wordSpacing) { _, spacing in
            storedWordSpacing = Double(spacing)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("تم") {
                    commitFontSizeDraft()
                    isFontSizeFocused = false
                }
            }
        }
    }

    private func restoreSettings() {
        if let style = QuranFontStyle(rawValue: storedFontStyleRaw) {
            viewModel.state.fontStyle = style
        } else {
            storedFontStyleRaw = viewModel.state.fontStyle.rawValue
        }
        viewModel.state.showTashkeel = storedShowTashkeel

        if let size = storedFontSize {
            viewModel.setFontSize(size)
        }
        if let spacing = storedLineSpacing {
            viewModel.state.lineSpacing = CGFloat(spacing)
        }
        if let spacing = storedWordSpacing {
            viewModel.state.wordSpacing = CGFloat(spacing)
        }
        fontSizeDraft = viewModel.arabicFontSizeLabel
    }

    private var backgroundLayer: some View {
        ZStack {
            screenBackground.ignoresSafeArea()

            RadialGradient(
                colors: [
                    cardBackground.opacity(isDark ? 0.35 : 0.45),
                    .clear
                ],
                center: .bottom,
                startRadius: 12,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            BackButton()
                .simultaneousGesture(
                    TapGesture().onEnded {
                        onBack?()
                    }
                )

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("الإعدادات")
                    .font(AppFont.ui(size: fontStyle == .readable ? 38 : 32, style: fontStyle))
                    .foregroundStyle(primaryText)
                    .environment(\.layoutDirection, .rightToLeft)
                    .multilineTextAlignment(.trailing)
                    .background(alignment: .top) {
                        BurstAccent()
                            .stroke(accent.opacity(0.6), lineWidth: 1)
                            .frame(width: 96, height: 54)
                            .offset(y: -14)
                    }

                Capsule()
                    .fill(accent.opacity(0.8))
                    .frame(width: 170, height: 2.5)
            }
        }
        .frame(maxWidth: .infinity)
        .navigationBarBackButtonHidden(true)
    }

    private var fontSizeCard: some View {
        let baseSize = CGFloat(viewModel.state.fontSize)
        let previewFontSize = fontStyle == .readable ? baseSize * maqrooCompensation : baseSize

        return VStack(alignment: .trailing, spacing: 18) {
            Text("حجم الخط")
                .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                .foregroundStyle(primaryText.opacity(0.9))
                .frame(maxWidth: .infinity, alignment: .trailing)

            Text(formattedPreviewText)
                .font(AppFont.quranPreview(size: previewFontSize, style: fontStyle))
                .foregroundStyle(primaryText)
                .lineSpacing(viewModel.state.lineSpacing)
                .environment(\.layoutDirection, .rightToLeft)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.vertical, 4)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    guard newHeight > 1 else { return }
                    if fontStyle == .uthmani {
                        uthmaniPreviewHeight = newHeight
                    } else if let target = uthmaniPreviewHeight, target > 1 {
                        let ratio = target / newHeight
                        let clamped = min(max(ratio, 0.75), 1.6)
                        if abs(clamped - 1.0) > 0.01 {
                            maqrooCompensation *= clamped
                        }
                    }
                }
                .onChange(of: viewModel.state.fontSize) { _, _ in
                    maqrooCompensation = 1.0
                    uthmaniPreviewHeight = nil
                    if !isFontSizeFocused {
                        fontSizeDraft = viewModel.arabicFontSizeLabel
                    }
                }

            HStack {
                Button {
                    viewModel.decrementFontSize()
                    fontSizeDraft = viewModel.arabicFontSizeLabel
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.Moss)
                        .frame(width: 56, height: 44)
                        // المربع كله ينضغط، مو بس رسمة الأيقونة (علامة − رفيعة فكانت تحتاج كذا ضغطة)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                TextField("", text: $fontSizeDraft)
                    .font(AppFont.ui(size: 18, style: fontStyle))
                    .foregroundStyle(Color.Moss)
                    .multilineTextAlignment(.center)
                    .keyboardType(.default)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .monospacedDigit()
                    .focused($isFontSizeFocused)
                    .frame(minWidth: 68)
                    .onSubmit {
                        commitFontSizeDraft()
                        isFontSizeFocused = false
                    }
                    .onChange(of: isFontSizeFocused) { _, focused in
                        if !focused {
                            commitFontSizeDraft()
                        }
                    }

                Spacer()

                Button {
                    viewModel.incrementFontSize()
                    fontSizeDraft = viewModel.arabicFontSizeLabel
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.Moss)
                        .frame(width: 56, height: 44)
                        // المربع كله ينضغط، مو بس رسمة الأيقونة (علامة − رفيعة فكانت تحتاج كذا ضغطة)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 56)
            .background(Capsule().fill(trackBackground))

            Divider()
                .background(primaryText.opacity(0.18))

            HStack {
                Toggle("", isOn: showTashkeelBinding)
                    .labelsHidden()
                    .tint(accent)

                Spacer()

                Text("إظهار الحركات")
                    .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                    .foregroundStyle(primaryText.opacity(0.9))
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(cardBackground.opacity(isDark ? 0.85 : 0.7))
        )
    }

    private func commitFontSizeDraft() {
        if let parsed = viewModel.parseFontSizeInput(fontSizeDraft) {
            viewModel.setFontSize(parsed)
        }
        fontSizeDraft = viewModel.arabicFontSizeLabel
    }

    private var formattedPreviewText: AttributedString {
        let base = QuranTextSource.previewText(
            fallback: viewModel.previewText,
            showTashkeel: viewModel.state.showTashkeel,
            fontStyle: viewModel.state.fontStyle
        )

        var text = AttributedString()
        for character in base {
            var piece = AttributedString(String(character))
            if character == " " || character == "\u{00A0}" {
                piece.kern = viewModel.state.wordSpacing
            }
            text += piece
        }
        return text
    }

    private func sliderCard(
        title: String,
        value: Binding<CGFloat>,
        range: ClosedRange<CGFloat>,
        step: CGFloat,
        valueText: String
    ) -> some View {
        VStack(alignment: .trailing, spacing: 14) {
            HStack {
                Text(valueText)
                    .font(AppFont.ui(size: 15, style: fontStyle))
                    .foregroundStyle(primaryText.opacity(0.85))
                    .monospacedDigit()

                Spacer()

                Text(title)
                    .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                    .foregroundStyle(primaryText.opacity(0.9))
            }

            Slider(value: value, in: range, step: step)
                .tint(accent)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(cardBackground.opacity(isDark ? 0.85 : 0.7))
        )
    }

    private func segmentedCard<Option: Identifiable & Equatable>(
        title: String,
        options: [Option],
        selection: Binding<Option>,
        label: KeyPath<Option, String>
    ) -> some View {
        VStack(alignment: .trailing, spacing: 16) {
            Text(title)
                .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                .foregroundStyle(primaryText.opacity(0.9))
                .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(spacing: 0) {
                ForEach(options) { option in
                    let isSelected = selection.wrappedValue == option
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selection.wrappedValue = option
                        }
                    } label: {
                        Text(option[keyPath: label])
                            .font(AppFont.ui(size: 17, style: fontStyle))
                            .foregroundStyle(isSelected ? selectedSegmentText : unselectedSegmentText)
                            .environment(\.layoutDirection, .rightToLeft)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background {
                                if isSelected {
                                    Capsule().fill(selectedSegmentFill)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Capsule().fill(trackBackground))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(cardBackground.opacity(isDark ? 0.85 : 0.7))
        )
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

private struct BurstAccent: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.maxY)
        let rays = 19
        for i in 0..<rays {
            let angle = Double.pi + (Double(i) / Double(rays - 1)) * Double.pi
            let inner: CGFloat = 6
            let outer: CGFloat = (i % 2 == 0)
                ? min(rect.width * 0.48, rect.height * 0.92)
                : min(rect.width * 0.34, rect.height * 0.65)
            let start = CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner)
            let end = CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer)
            path.move(to: start)
            path.addLine(to: end)
        }
        return path
    }
}

#Preview("Dark") {
    BaynSettingsView()
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    BaynSettingsView(
        initialState: BaynSettingsState(
            fontSize: 25,
            fontStyle: .uthmani
        )
    )
    .preferredColorScheme(.light)
}
