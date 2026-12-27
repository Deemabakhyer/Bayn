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
    let continueReading: ContinueReading
    private let surahs: [Surah]

    init() {
        self.surahs = IndexModel.surahs
        self.continueReading = IndexModel.lastRead
    }

    /// السور اللي تطلع في القائمة (تتفلتر مع البحث)
    var visibleSurahs: [Surah] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return surahs }
        return surahs.filter { $0.name.contains(q) }
    }
}
