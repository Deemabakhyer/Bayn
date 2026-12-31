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
    /// ترتيب الصفحة في التطبيق (مو رقمها في المصحف، لأن الصفحات اللي فيها أكثر من سورة صارت تنقسم)
    private static let key = "lastReadPageIndex"
    /// المفتاح القديم: كان يحفظ رقم صفحة المصحف
    private static let oldKey = "lastReadPage"

    static var savedPage: Int? {
        let page = UserDefaults.standard.integer(forKey: key)
        return page > 0 ? page : nil
    }

    /// رقم صفحة المصحف المحفوظ من النسخة القديمة (مرة وحدة)
    static func takeOldMushafPage() -> Int? {
        let page = UserDefaults.standard.integer(forKey: oldKey)
        UserDefaults.standard.removeObject(forKey: oldKey)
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
