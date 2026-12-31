//
//  Page.swift
//  Bayn
//

import Foundation

/// صفحة من صفحات المصحف (١ إلى ٦٠٤)
struct Page: Identifiable, Hashable {
    /// ترتيب الصفحة في التطبيق (من ١). الصفحة اللي فيها أكثر من سورة تنقسم، فكل سورة في صفحة لحالها
    let index: Int
    let number: Int             // رقم الصفحة في المصحف المطبوع (يطلع تحت الصفحة)
    let lines: [MushafLine]     // أسطر الصفحة مثل المصحف المطبوع
    let ayahs: [Ayah]           // آيات الصفحة
    let juz: Int                // رقم الجزء

    var id: Int { index }
}
