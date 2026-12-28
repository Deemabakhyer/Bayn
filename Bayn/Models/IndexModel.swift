//
//  IndexModel.swift
//  Bayn
//
//  Created by Renad Almuhaysini on 18/07/1448 AH.
//

import Foundation

/// كرت "أكمل من حيث توقفت"
struct ContinueReading: Equatable {
    let surah: Surah
    let ayah: Int        // أول آية في الصفحة اللي وقفت عندها
    let page: Int

    var title: String { "سورة \(surah.name)" }
    var progress: String { "الآية \(ayah.arabicDigits) من \(surah.ayahCount.arabicDigits)" }
}

/// يحفظ آخر صفحة قرأتها عشان ترجع لها لو سكّرت التطبيق
enum ReadingProgress {
    private static let key = "lastReadPage"

    static var savedPage: Int? {
        let page = UserDefaults.standard.integer(forKey: key)
        return page > 0 ? page : nil
    }

    static func save(page: Int?) {
        guard let page, page > 0 else { return }
        UserDefaults.standard.set(page, forKey: key)
    }
}

enum IndexModel {

    /// يحول الأرقام العربية لإنجليزية عشان البحث برقم السورة (١٢ ← 12)
    nonisolated static func westernDigits(_ text: String) -> String {
        String(text.map { char in
            guard let value = char.wholeNumberValue else { return char }
            return Character(String(value))
        })
    }
}
