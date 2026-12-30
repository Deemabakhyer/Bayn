//
//  Bookmark.swift
//  Bayn
//
//  Created by Fatemah Alsafiah on 30/12/2026.
//


import Foundation

struct Bookmark: Identifiable {
    let id: String      // "سورة:آية"
    let surah: String
    let ayahNumber: Int
    let text: String
    let isLatest: Bool
}