import SwiftUI

// MARK: - View

struct BaynSettingsView: View {
    @State private var viewModel: BaynSettingsViewModel
    var onBack: (() -> Void)?
    
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var uthmaniPreviewHeight: CGFloat?
    @State private var maqrooCompensation: CGFloat = 1.0
    @State private var fontSizeDraft: String = ""
    @FocusState private var isFontSizeFocused: Bool
    
    init(
        initialState: BaynSettingsState = BaynSettingsState(),
        onBack: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: BaynSettingsViewModel(initialState: initialState))
        self.onBack = onBack
    }
    
    private var fontStyle: QuranFontStyle { viewModel.state.fontStyle }
    private var cardStyle: SettingsCardStyle { SettingsCardStyle(isDark: isDark, fontStyle: fontStyle) }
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
                maqrooCompensation = 1.0
                uthmaniPreviewHeight = nil
            }
        )
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            backgroundLayer
            
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        headerBar
                            .padding(.top, 8)
                            .padding(.bottom, 6)
                        
                        fontSizeCard
                            .tourCard(.fontSize)
                        
                        // الخط: إعداد واحد (العثماني = المصحف عثماني والتطبيق ثمانية، أو أي خط ثاني للتطبيق كله)
                        QuranFontCard(style: cardStyle) { style in
                            if viewModel.state.fontStyle != style { fontStyleBinding.wrappedValue = style }
                        }
                        .tourCard(.fontType)
                        sliderCard(
                            title: "تباعد الأسطر",
                            value: $viewModel.state.lineSpacing,
                            range: 0...24,
                            step: 1,
                            valueText: String(format: "%.0f", viewModel.state.lineSpacing)
                        )
                        .tourCard(.lineSpacing)
                        sliderCard(
                            title: "تباعد الكلمات",
                            value: $viewModel.state.wordSpacing,
                            range: 0...16,
                            step: 1,
                            valueText: String(format: "%.0f", viewModel.state.wordSpacing)
                        )
                        .tourCard(.wordSpacing)
                        // المظهر، وألوان كل وضع لحاله، والحروف الصعبة
                        AppearanceCard(style: cardStyle)
                            .tourCard(.appearance)
                        ReadingColorsCard(style: cardStyle)
                            .tourCard(.colors)
                        LetterColorsCard(style: cardStyle)
                            .tourCard(.letters)
                        
                        // صفحات ثانية
                        SettingsLinkRow(style: cardStyle, title: "إحصائياتي", icon: "chart.bar.fill") {
                            StatsView(fontStyle: fontStyle)
                        }
                        .tour(.stats).id(TourStep.stats)
                        SettingsLinkRow(style: cardStyle, title: "عن بيّن", icon: "info.circle") {
                            AboutView(fontStyle: fontStyle)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
                
                .task(id: AppTour.shared.step) {
                    guard let step = AppTour.shared.step,
                          step.rawValue > TourStep.tashkeel.rawValue,
                          step.rawValue <= TourStep.stats.rawValue else { return }
                    try? await Task.sleep(for: .milliseconds(300))
                    withAnimation(.easeInOut(duration: 0.6)) {
                        proxy.scrollTo(step, anchor: .center)
                    }
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.locale, Locale(identifier: "ar"))
        .onAppear {
            fontSizeDraft = viewModel.arabicFontSizeLabel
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
            
            // نفس عنوان الفهرس: الشعاع خفيف ورا العنوان
            Text("الإعدادات")
                .offset(x: 21, y: -13)
                .font(AppFont.ui(size: fontStyle == .readable ? 38 : 32, style: fontStyle))
                .foregroundStyle(primaryText)
                .background(titleOrnament)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .frame(maxWidth: .infinity)
        .navigationBarBackButtonHidden(true)
    }
    
    /// الشعاع ورا العنوان (نفس الفهرس والمرجعيات)
    private var titleOrnament: some View {
        Image("SurahOrnament")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(accent)
            .frame(width: 139, height: 100)
            .opacity(0.15)
            .offset(x: 26, y: 3)
            .accessibilityHidden(true)
    }
    
    private var fontSizeCard: some View {
        let baseSize = CGFloat(viewModel.state.fontSize)
        let previewFontSize = fontStyle == .readable ? baseSize * maqrooCompensation : baseSize
        
        return VStack(alignment: .trailing, spacing: 18) {
            Text("حجم الخط")
                .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                .foregroundStyle(primaryText.opacity(0.9))
                .frame(maxWidth: .infinity, alignment: .trailing)
            
            // بالعلامات اللي يعرفها الخط المختار (عشان ما تنفصل الحروف)
            Text(MushafViewModel.fittedToChosenFont(viewModel.formattedPreviewText))
                .font(AppFont.quranPreview(size: previewFontSize, style: fontStyle))
                .foregroundStyle(primaryText)
                .lineSpacing(viewModel.state.lineSpacing)
                .environment(\.layoutDirection, .leftToRight)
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
                .tourCard(.preview)
            
            HStack {
                Button {
                    viewModel.decrementFontSize()
                    fontSizeDraft = viewModel.arabicFontSizeLabel
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.Moss)
                        .frame(width: 56, height: 44)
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
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 56)
            .background(Capsule().fill(trackBackground))
            
            Divider()
                .background(primaryText.opacity(0.18))
            
            HStack {
                Toggle("", isOn: $viewModel.state.showTashkeel)
                    .labelsHidden()
                    .tint(accent)
                
                Spacer()
                
                Text("إظهار الحركات")
                    .font(AppFont.ui(size: cardTitleFontSize, style: fontStyle))
                    .foregroundStyle(primaryText.opacity(0.9))
                    .environment(\.layoutDirection, .leftToRight)
            }
            .tourCard(.tashkeel)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(cardBackground.opacity(isDark ? 0.85 : 0.7))
        )
    }
    
    private func commitFontSizeDraft() {
        viewModel.commitFontSize(fontSizeDraft)
        fontSizeDraft = viewModel.arabicFontSizeLabel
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
                            .environment(\.layoutDirection, .leftToRight)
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
