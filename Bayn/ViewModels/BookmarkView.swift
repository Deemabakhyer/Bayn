
//  BookMarkView.swift
//  Bayn
//
//  Created by Eman Hisham Ghamri on 14/07/1448 AH.
//

import SwiftUI

// MARK: - 1. Mock data (temporary, for previews only)
struct Bookmark: Identifiable {
    let id = UUID()
    let surah: String
    let ayahNumber: Int
    let text: String
    var isLatest = false
    
    static let samples: [Bookmark] = [
        Bookmark(surah: "الفاتحة", ayahNumber: 6,
                 text: "اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ",
                 isLatest: true),
        Bookmark(surah: "البقرة", ayahNumber: 2,
                 text: "ذَٰلِكَ الْكِتَابُ لَا رَيْبَ ۛ فِيهِ ۛ هُدًى لِّلْمُتَّقِينَ"),
        Bookmark(surah: "البقرة", ayahNumber: 5,
                 text: "أُولَٰئِكَ عَلَىٰ هُدًى مِّن رَّبِّهِمْ ۖ وَأُولَٰئِكَ هُمُ الْمُفْلِحُونَ")
    ]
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
    
    // Selected card
    var selectedCard: Color { .Mauve }
    var selectedText: Color { .Parchment }
    var selectedIcon: Color { isDark ? .Parchment : .white }
    var selectedDetail: Color { isDark ? .Parchment : .Lilac }
}

extension Font {
    static func maqroo(_ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .custom("Maqroo-Regular", size: size, relativeTo: style)
    }
}


// MARK: - 2. The page
struct BookmarksView: View {
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        let theme = BookmarkTheme(isDark: colorScheme == .dark)
        
        ScrollView {
            VStack(spacing: 15) {
                Text("المرجعيات")
                    .offset(x:-10,y: -19)
                    .font(.maqroo(35, relativeTo: .largeTitle))
                    .foregroundStyle(theme.text)
                    .background {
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
                
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                
                ForEach(Bookmark.samples) { bookmark in
                    BookmarkCard(bookmark: bookmark)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
        }
        .background(theme.background)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - 3. One box
struct BookmarkCard: View {
    let bookmark: Bookmark
    @Environment(\.colorScheme) private var colorScheme
    
    private var number: String {
        bookmark.ayahNumber.formatted(.number.locale(Locale(identifier: "ar_SA")))
    }
    
    var body: some View {
        let theme = BookmarkTheme(isDark: colorScheme == .dark)
        let latest = bookmark.isLatest
        
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(latest ? theme.selectedIcon : theme.accent)
                    .accessibilityHidden(true)
                
                Text("\(bookmark.surah) · الآية \(number)")
                    .font(.maqroo(13, relativeTo: .caption))
                    .foregroundStyle(latest ? theme.selectedDetail : theme.label)
                
                Spacer()
                
                if latest {
                    Image(systemName: "sparkle")
                        .font(.caption)
                        .foregroundStyle(theme.selectedDetail)
                        .accessibilityHidden(true)
                }
            }
            
            Text(bookmark.text)
                .font(.maqroo(20, relativeTo: .body))
                .foregroundStyle(latest ? theme.selectedText : theme.text)
                .lineSpacing(8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(latest ? theme.selectedCard : theme.card,
                    in: RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .combine)
        .accessibilityValue(latest ? "أحدث مرجعية" : "")
    }
}



// MARK: - 4. Previews
#Preview("Light") {
    BookmarksView()
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    BookmarksView()
        .preferredColorScheme(.dark)
}
