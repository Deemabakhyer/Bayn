//
//  IndexViewModel.swift
//  Bayn
//
//  Created by Renad Almuhaysini on 18/07/1448 AH.
//

import Foundation
import Observation

@MainActor
@Observable
final class IndexViewModel {

    var searchText = ""

    /// نفس بيانات المصحف (١١٤ سورة) عشان ما نقرأ الملفات مرتين
    private let mushaf: MushafViewModel

    init(mushaf: MushafViewModel) {
        self.mushaf = mushaf
    }

    var surahs: [Surah] { mushaf.surahs }

    /// السور اللي تطلع في القائمة: بالاسم ("البقرة" أو "سورة البقره") أو بالرقم ("٢")
    var visibleSurahs: [Surah] {
        var query = MushafViewModel.normalize(searchText).trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return surahs }

        if let number = Int(IndexModel.westernDigits(query)) {
            return surahs.filter { String($0.number).hasPrefix(String(number)) }
        }

        if query.hasPrefix("سوره") {
            query = String(query.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            if query.isEmpty { return surahs }
        }
        return surahs.filter { MushafViewModel.normalize($0.name).contains(query) }
    }

    var showsNoResults: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty && visibleSurahs.isEmpty
    }

    /// السورة والآية في الصفحة الحالية من المصحف
    var continueReading: ContinueReading? {
        guard let number = mushaf.currentPage,
              number >= 1, number <= mushaf.pages.count else { return nil }
        let page = mushaf.pages[number - 1]

        guard let suraNumber = page.lines.first(where: { $0.kind == .text })?.sura ?? page.ayahs.first?.sura,
              let surah = mushaf.surah(suraNumber) else { return nil }

        let ayah = page.ayahs.first(where: { $0.sura == suraNumber })?.number ?? 1
        return ContinueReading(surah: surah, ayah: ayah, page: number)
    }

    // MARK: - Actions

    /// يفتح السورة في المصحف
    func open(_ surah: Surah) {
        searchText = ""
        mushaf.goToSurah(surah.number)
    }
}
