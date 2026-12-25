//
//  Surah.swift
//  Bayn
//

import Foundation

/// سورة
struct Surah: Identifiable, Hashable {
    let number: Int      // رقم السورة
    let name: String     // اسمها
    let ayahCount: Int   // عدد آياتها
    let startIndex: Int  // ترتيب أول آية فيها من بين كل آيات القرآن (يبدأ من 0)

    var id: Int { number }
}
