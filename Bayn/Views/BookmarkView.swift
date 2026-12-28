import SwiftUI

// MARK: - 1. Model
struct Bookmark: Identifiable {
    let id: String      // "سورة:آية"
    let surah: String
    let ayahNumber: Int
    let text: String
    let isLatest: Bool
}

// MARK: - 2. Shared style
struct BookmarkTheme {
    let isDark: Bool
    
    // Page
    var background: Color { isDark ? .Moss : .Parchment }
    var text: Color { isDark ? .Parchment : .Moss }
    var accent: Color { isDark ? .Lilac : .Mauve }
    
    // Regular card
    var card: Color { isDark ? .Fern : .white.opacity(0.7) }
    var label: Color { isDark ? .Parchment : .Moss.opacity(0.5) }
    
    // Latest card
    var latestCard: Color { .Mauve }
    var latestText: Color { .Parchment }
    var latestIcon: Color { isDark ? .Parchment : .white }
    var latestDetail: Color { isDark ? .Parchment : .Lilac }
}

extension Font {
    static func maqroo(_ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .custom("Maqroo-Regular", size: size, relativeTo: style)
    }
}

// MARK: - 3. The page
struct BookmarksView: View {
    var viewModel: MushafViewModel
    var onOpen: () -> Void = {}
    @Environment(\.colorScheme) private var colorScheme
    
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
            VStack(spacing: 15) {
                title
                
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
        .environment(\.layoutDirection, .rightToLeft)
    }
    
    // MARK: - Title
    private var title: some View {
        Text("المرجعيات")
            .offset(x: -10, y: -19)
            .font(.maqroo(35, relativeTo: .largeTitle))
            .foregroundStyle(theme.text)
            .background { ornament }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
    
    private var ornament: some View {
        Image("SurahOrnament")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(theme.accent)
            .frame(width: 139, height: 80)
            .opacity(0.15)
            .offset(x: -15, y: -18)
            .accessibilityHidden(true)
    }
    
    // MARK: - List
    private var list: some View {
        ForEach(bookmarks) { bookmark in
            Button {
                viewModel.openBookmark(bookmark.id)
                onOpen()
            } label: {
                BookmarkCard(bookmark: bookmark, theme: theme)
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
                .font(.maqroo(20, relativeTo: .title3))
                .foregroundStyle(theme.text)
            
            Text("لحفظ آية، اضغط عليها مطولًا ثم اختر أيقونة العلامة")
                .font(.maqroo(14, relativeTo: .subheadline))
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
    
    private var latest: Bool { bookmark.isLatest }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            
            Text(bookmark.text)
                .font(.maqroo(20, relativeTo: .body))
                .foregroundStyle(latest ? theme.latestText : theme.text)
                .lineSpacing(8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(latest ? theme.latestCard : theme.card,
                    in: RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .combine)
        .accessibilityValue(latest ? "أحدث مرجعية" : "")
    }
    
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "bookmark.fill")
                .foregroundStyle(latest ? theme.latestIcon : theme.accent)
                .accessibilityHidden(true)
            
            Text("\(bookmark.surah) · الآية \(bookmark.ayahNumber.arabicDigits)")
                .font(.maqroo(13, relativeTo: .caption))
                .foregroundStyle(latest ? theme.latestDetail : theme.label)
            
            Spacer()
            
            if latest {
                Image(systemName: "sparkle")
                    .font(.caption)
                    .foregroundStyle(theme.latestDetail)
                    .accessibilityHidden(true)
            }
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
