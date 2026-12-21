//
//  ReadingTool.swift
//  Bayn
//
//  Created by deema bakhyer on 21/12/2026.
//

import Foundation
enum ReadingTool: String, CaseIterable, Hashable {

    case ruler
    case listen
    case record
    case focus
    case bookmark
    case settings
    case search

    var icon: String {
        switch self {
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

        case .settings:
            "slider.horizontal.3"

        case .search:
            "magnifyingglass"
        }
    }
}
