import SwiftUI
import TipKit

// MARK: - 2. Shared style
struct BookmarkTheme {
    let isDark: Bool
    
    // Page
    var background: Color { isDark ? .Moss : .Parchment }
    var text: Color { isDark ? .Parchment : .Moss }
    var accent: Color { isDark ? .Lilac : .Mauve }
    
    // Card: كل المرجعيات بنفس اللون (نفس ألوان كروت الفهرس والإعدادات)
    var card: Color { isDark ? .Fern : .Sage.opacity(0.55) }
    var label: Color { isDark ? .Parchment.opacity(0.75) : .Moss.opacity(0.55) }
}

extension Font {
    static func maqroo(_ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .custom("Maqroo-Regular", size: size, relativeTo: style)
    }

    /// خط الواجهة حسب الإعدادات: مقروء إذا اختاره المستخدم، وإلا ثمانية
    static func bayn(_ size: CGFloat, relativeTo style: TextStyle, fontStyle: QuranFontStyle,
                     bold: Bool = false) -> Font {
        switch fontStyle {
        case .readable: .custom("Maqroo-Regular", size: size, relativeTo: style)
        case .uthmani:  .custom(bold ? "thmanyahsans-Bold" : "thmanyahsans-Regular", size: size, relativeTo: style)
        }
    }
}

// MARK: - 3. The page
struct BookmarksView: View {
    var viewModel: MushafViewModel
    var onOpen: () -> Void = {}
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("bayn.fontStyle") private var fontStyleRaw: String = QuranFontStyle.uthmani.rawValue

    private var fontStyle: QuranFontStyle { QuranFontStyle(rawValue: fontStyleRaw) ?? .uthmani }

    private var theme: BookmarkTheme {
        BookmarkTheme(isDark: colorScheme == .dark)
    }
    
    /// العلامات المحفوظة، الأحدث أول
    private var bookmarks: [Bookmark] {
        var result: [Bookmark] = []
        for id in viewModel.bookmarkList {
            guard let ayah = viewModel.ayah(id) else { continue }
            result.append(Bookmark(id: id,
                                   surah: viewModel.surah(ayah.sura)?.name ?? "",
                                   ayahNumber: ayah.number,
                                   text: ayah.simpleText,
                                   isLatest: result.isEmpty))
        }
        return result
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16,) {
                title
                    .padding(.bottom, 20) 
                if bookmarks.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 90)   // مساحة للشريط السفلي
        }
        .background(theme.background)
        .overlay {
                    if AppTour.shared.shouldShow(.bookmarks) {
                        TipView(AppTip(step: .bookmarks))
                            .padding(.horizontal, 32)
                            .task {
                                for await status in AppTip(step: .bookmarks).statusUpdates {
                                    if case .invalidated = status {
                                        AppTour.shared.next(after: .bookmarks)
                                        break
                                    }
                                }
                            }
                    }
                }
        .environment(\.layoutDirection, .rightToLeft)
    }
    
    // MARK: - Title
    private var title: some View {
        Text("المرجعيات")
            .offset(x: 21, y: -13)
            .font(.bayn(30, relativeTo: .largeTitle, fontStyle: fontStyle, bold: true))
            .foregroundStyle(theme.text)
            .background { ornament }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .environment(\.layoutDirection, .rightToLeft)
    }
    
    private var ornament: some View {
        Image("SurahOrnament")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(theme.accent)
            .frame(width: 139, height: 100)
            .opacity(0.15)
            .offset(x: 26, y: 3)
            .accessibilityHidden(true)
    }
    
    // MARK: - List
    private var list: some View {
        ForEach(bookmarks) { bookmark in
            Button {
                viewModel.openBookmark(bookmark.id)
                onOpen()
            } label: {
                BookmarkCard(bookmark: bookmark, theme: theme, fontStyle: fontStyle)
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Empty state
    /// تظهر لما ما يكون فيه أي مرجعية محفوظة، وتشرح طريقة الحفظ
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bookmark")
                .font(.system(size: 40))
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            
            Text("لا توجد مرجعيات محفوظة")
                .font(.bayn(20, relativeTo: .title3, fontStyle: fontStyle))
                .foregroundStyle(theme.text)
            
            Text("لحفظ آية، اضغط عليها مطولًا ثم اختر أيقونة العلامة")
                .font(.bayn(14, relativeTo: .subheadline, fontStyle: fontStyle))
                .foregroundStyle(theme.text.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 120)
    }
}

// MARK: - 4. One card
struct BookmarkCard: View {
    let bookmark: Bookmark
    let theme: BookmarkTheme
    var fontStyle: QuranFontStyle = .uthmani

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            Text(bookmark.text)
                .font(.bayn(20, relativeTo: .body, fontStyle: fontStyle))
                .foregroundStyle(theme.text)
                .lineSpacing(8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "bookmark.fill")
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)

            Text("\(bookmark.surah) · الآية \(bookmark.ayahNumber.arabicDigits)")
                .font(.bayn(13, relativeTo: .caption, fontStyle: fontStyle))
                .foregroundStyle(theme.label)

            Spacer()
        }
    }
}

// MARK: - 5. Previews
#Preview("Light") {
	BookmarksView(viewModel: MushafViewModel())
		.preferredColorScheme(.light)
}

#Preview("Dark") {
	BookmarksView(viewModel: MushafViewModel())
		.preferredColorScheme(.dark)
}
