//
//  MushafLine.swift
//  Bayn
//

import Foundation

/// سطر من أسطر المصحف (كل صفحة ١٥ سطر، والفاتحة وأول البقرة ٨)
struct MushafLine: Identifiable, Hashable {

    enum Kind: String {
        case surahTitle = "S"   // اسم السورة
        case bismillah = "B"    // البسملة
        case text = "T"         // آيات
    }

    /// جزء من آية داخل السطر
    struct Segment: Hashable {
        let ayahID: String
        let textRange: NSRange   // نص الآية بدون علامة النهاية
        let fullRange: NSRange   // مع علامة النهاية ۝ إذا كانت في هذا السطر
    }

    let page: Int
    let number: Int          // رقم السطر في الصفحة
    let kind: Kind
    let sura: Int
    let text: String
    let centered: Bool       // السطر القصير (آخر السورة، والفاتحة وأول البقرة) يكون في النص
    let segments: [Segment]

    var id: String { "\(page):\(number)" }
}
