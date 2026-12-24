//
//  Fonts.swift
//  Bayn
//
//  Created by deema bakhyer on 24/12/2026.
//
import SwiftUI

enum AppFont: String {
    // Replace these with the PostScript names (see below)
    case thmanyahRegular = "thmanyahsans-Regular"
    case thmanyahMedium  = "thmanyahsans-Medium"
    case thmanyahLight   = "thmanyahsans-Light"
    case thmanyahBold    = "thmanyahsans-Bold"
    case thmanyahBlack   = "thmanyahsans-Black"
    case hafs    = "HAFS_NAME_HERE"
    case maqroo  = "MAQROO_NAME_HERE"
}

extension View {
    func appFont(_ font: AppFont, size: CGFloat) -> some View {
        self.font(.custom(font.rawValue, size: size))
    }
}
