//
//  Ayah.swift
//  Bayn
//

import Foundation

/// آية وحدة
struct Ayah: Identifiable, Hashable {
    let sura: Int          // رقم السورة
    let number: Int        // رقم الآية داخل السورة
    let text: String       // النص العثماني (للعرض)
    let simpleText: String // النص الإملائي بالتشكيل (لنتائج البحث)
    let searchText: String // نفس النص بدون تشكيل وبعد توحيد الحروف (للمقارنة في البحث)

    var id: String { "\(sura):\(number)" }
}

extension Int {
    /// يحول الرقم لأرقام عربية: 12 ← ١٢
    var arabicDigits: String {
        String(String(self).map { char in
            guard let digit = char.wholeNumberValue,
                  let scalar = Unicode.Scalar(UInt32(0x0660 + digit)) else { return char }
            return Character(scalar)
        })
    }
}
