//
//  BookmarkViewModel.swift
//  Bayn
//
//  Created by Fatemah Alsafiah on 30/12/2026.
//


import Foundation

/// يجهز بيانات صفحة المرجعيات من MushafViewModel
@MainActor
struct BookmarkViewModel {
    let mushaf: MushafViewModel

    var fontStyle: QuranFontStyle { mushaf.fontStyle }

    /// العلامات المحفوظة، الأحدث أول
    var bookmarks: [Bookmark] {
        var result: [Bookmark] = []
        for id in mushaf.bookmarkList {
            guard let ayah = mushaf.ayah(id) else { continue }
            result.append(Bookmark(id: id,
                                   surah: mushaf.surah(ayah.sura)?.name ?? "",
                                   ayahNumber: ayah.number,
                                   text: verseText(ayah),
                                   isLatest: result.isEmpty))
        }
        return result
    }

    func refresh() {
        mushaf.reloadSettings()
    }

    func open(_ bookmark: Bookmark) {
        mushaf.openBookmark(bookmark.id)
    }

    /// النص المناسب للخط: العثماني له نصه الخاص، ومقروء يستخدم الإملائي
    private func verseText(_ ayah: Ayah) -> String {
        if !mushaf.showTashkeel {
            return mushaf.displayText(for: ayah.simpleText)
        }
        return fontStyle == .uthmani ? ayah.text : ayah.simpleText
    }
}