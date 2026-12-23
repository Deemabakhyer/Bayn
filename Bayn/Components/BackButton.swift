//
//  BackButton.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

struct BackButton: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {

        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .tint(.accent)
    }
}

#Preview {
    BackButton()
}
