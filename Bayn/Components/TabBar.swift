//
//  TabBar.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

enum AppTab: String, CaseIterable, Hashable {

    case index = "الفهرس"
    case quran = "القرآن الكريم"
    case bookmarks = "المرجعيات"

    var icon: String {
        switch self {
        case .index:
            "list.bullet"

        case .quran:
            "book"

        case .bookmarks:
            "bookmark"
        }
    }
}

struct RootView: View {

    @State private var selection: AppTab = .bookmarks

    var body: some View {

        TabView(selection: $selection) {

            Tab(
                AppTab.index.rawValue,
                systemImage: AppTab.index.icon,
                value: AppTab.index
            ) {
                ContentView()
            }

            Tab(
                AppTab.quran.rawValue,
                systemImage: AppTab.quran.icon,
                value: AppTab.quran
            ) {
                ContentView()

            }

            Tab(
                AppTab.bookmarks.rawValue,
                systemImage: AppTab.bookmarks.icon,
                value: AppTab.bookmarks
            ) {
                ContentView()
            }
        }
        .tint(.accent)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

#Preview {
    RootView()
}
