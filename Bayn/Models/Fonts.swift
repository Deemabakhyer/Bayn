//
//  Fonts.swift
//  Bayn
//
//  Created by deema bakhyer on 24/12/2026.
//

import SwiftUI

enum AppFont: String {
    case thmanyahRegular = "thmanyahsans-Regular"
    case thmanyahMedium  = "thmanyahsans-Medium"
    case thmanyahLight   = "thmanyahsans-Light"
    case thmanyahBold    = "thmanyahsans-Bold"
    case thmanyahBlack   = "thmanyahsans-Black"
    case uthmani         = "KFGQPC HAFS Uthmanic Script"
    case maqroo          = "Maqroo"

    func font(size: CGFloat) -> Font {
        // الخط اللي اختاره المستخدم يتطبق على خطوط التطبيق (مو الخط العثماني)
        .custom(self == .uthmani ? rawValue : FontChoice.shared.resolve(rawValue), size: size)
    }

    static func ui(size: CGFloat, style: QuranFontStyle) -> Font {
        switch style {
        case .readable: return AppFont.maqroo.font(size: size)
        case .uthmani:  return AppFont.thmanyahRegular.font(size: size)
        }
    }

    static func quranPreview(size: CGFloat, style: QuranFontStyle) -> Font {
        switch style {
        case .readable: return AppFont.maqroo.font(size: size)
        case .uthmani:  return AppFont.uthmani.font(size: size)
        }
    }
}

extension View {
    func appFont(_ font: AppFont, size: CGFloat) -> some View {
        self.font(font.font(size: size))
    }
}
