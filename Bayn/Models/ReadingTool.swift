//
//  ReadingTool.swift
//  Bayn
//
//  Created by deema bakhyer on 21/12/2026.
//

import Foundation
enum ReadingTool: String, CaseIterable, Hashable {

    /// الفهرس صار في الشريط الجانبي (والإعدادات انتقلت لشريط التنقل فوق)
    case index
    case ruler
    case listen
    case record
    case focus
    case bookmark
    case search

    var icon: String {
        switch self {
        case .index:
            "list.bullet"

        case .ruler:
            "ruler"

        case .listen:
            "speaker.wave.2"

        case .record:
            "mic"

        case .focus:
            "eye"

        case .bookmark:
            "bookmark"

        case .search:
            "magnifyingglass"
        }
    }
}
