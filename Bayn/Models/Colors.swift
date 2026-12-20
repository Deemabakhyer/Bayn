//
//  Colors.swift
//  MyApp
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

extension Color {
    // Light mode
    static let Parchment  = Color(hex: "#F4F0E4")
    static let Sage       = Color(hex: "#D9D7C5")
    static let Mauve      = Color(hex: "#685975")
    // Dark mode
    static let Moss       = Color(hex: "#1A1E1D")
    static let Fern      = Color(hex: "#353E31")
    static let Lilac = Color(hex: "#B1A3C0")
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        self.init(
            red: Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8) & 0xFF) / 255,
            blue: Double(int & 0xFF) / 255
        )
    }
}
