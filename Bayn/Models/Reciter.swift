//
//  Reciter.swift
//  Bayn
//
//  القراء اللي عندهم توقيت لكل كلمة في Quran.com (عشان تتلون الكلمة وهو يقرأ)
//

import Foundation

struct Reciter: Identifiable, Hashable {
    /// رقم التلاوة في Quran.com
    let id: Int
    let name: String
    let style: String

    static let all: [Reciter] = [
        Reciter(id: 6,  name: "الحصري", style: "مرتّل"),
        Reciter(id: 12, name: "الحصري", style: "المعلّم"),
        Reciter(id: 7,  name: "مشاري العفاسي", style: "مرتّل"),
        Reciter(id: 9,  name: "المنشاوي", style: "مرتّل"),
        Reciter(id: 2,  name: "عبد الباسط عبد الصمد", style: "مرتّل"),
        Reciter(id: 4,  name: "أبو بكر الشاطري", style: "مرتّل"),
        Reciter(id: 10, name: "سعود الشريم", style: "مرتّل")
    ]

    /// القارئ الأساسي: الحصري مرتّل
    static let defaultReciter = all[0]
}
