//
//  Page.swift
//  Bayn
//

import Foundation

/// صفحة من صفحات المصحف (١ إلى ٦٠٤)
struct Page: Identifiable, Hashable {
    let number: Int             // رقم الصفحة
    let lines: [MushafLine]     // أسطر الصفحة مثل المصحف المطبوع
    let ayahs: [Ayah]           // آيات الصفحة
    let juz: Int                // رقم الجزء

    var id: Int { number }
}
