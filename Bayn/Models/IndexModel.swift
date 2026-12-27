//
//  IndexModel.swift
//  Bayn
//
//  Created by Renad Almuhaysini on 18/07/1448 AH.
//

import Foundation

/// كرت "أكمل من حيث توقفت"
struct ContinueReading {
    let surah: Surah
    let ayah: Int        // الآية اللي وقف عندها

    var title: String { "سورة \(surah.name)" }
    var progress: String { "الآية \(ayah.arabicDigits) من \(surah.ayahCount.arabicDigits)" }
}

/// بيانات مؤقتة للواجهة (Front end فقط)
enum IndexModel {

    static let surahs: [Surah] = [
        Surah(number: 1,  name: "الفاتحة",   ayahCount: 7,   startIndex: 0),
        Surah(number: 2,  name: "البقرة",    ayahCount: 286, startIndex: 7),
        Surah(number: 3,  name: "آل عمران",  ayahCount: 200, startIndex: 293),
        Surah(number: 4,  name: "النساء",    ayahCount: 176, startIndex: 493),
        Surah(number: 5,  name: "المائدة",   ayahCount: 120, startIndex: 669),
        Surah(number: 6,  name: "الأنعام",   ayahCount: 165, startIndex: 789),
        Surah(number: 7,  name: "الأعراف",   ayahCount: 206, startIndex: 954),
        Surah(number: 8,  name: "الأنفال",   ayahCount: 75,  startIndex: 1160),
        Surah(number: 9,  name: "التوبة",    ayahCount: 129, startIndex: 1235),
        Surah(number: 10, name: "يونس",      ayahCount: 109, startIndex: 1364),
    ]

    static let lastRead = ContinueReading(surah: surahs[0], ayah: 4)
}
