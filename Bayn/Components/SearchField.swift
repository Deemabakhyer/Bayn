//
//  SearchField.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

struct SearchField: View {

    @State private var searchText = ""

    var body: some View {

        NavigationStack {

            Color.clear
                .searchable(
                    text: $searchText,
                    prompt: "بحث"
                )
        }
        .tint(.blue)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

#Preview {
    SearchField()
}
