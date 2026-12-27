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
        let firstWord: Int       // رقم أول كلمة من الآية في هذا السطر (من صفر)، عشان تتبع القارئ
        let wordCount: Int
    }

    /// مكان كل كلمة داخل جزء من النص (الكلمات بينها مسافات)
    static func wordRanges(in range: NSRange, of text: NSString) -> [NSRange] {
        var result: [NSRange] = []
        var start: Int?
        for i in range.location..<NSMaxRange(range) {
            let c = text.character(at: i)
            if c == 0x20 || c == 0xA0 {
                if let s = start { result.append(NSRange(location: s, length: i - s)); start = nil }
            } else if start == nil {
                start = i
            }
        }
        if let s = start { result.append(NSRange(location: s, length: NSMaxRange(range) - s)) }
        return result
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
