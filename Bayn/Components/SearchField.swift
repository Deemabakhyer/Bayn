//
//  SearchField.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI
import UIKit

/// بوب أب البحث: بأسماء السور وكلمات الآيات
struct SearchField: View {

    var viewModel: MushafViewModel

    @State private var searchText = ""
    @State private var scope: MushafViewModel.SearchScope = .all

    private let cardColor = Color("Secondary").opacity(0.6)

    var body: some View {

        let query = MushafViewModel.normalize(searchText).trimmingCharacters(in: .whitespaces)
        let surahs = scope == .all ? viewModel.searchSurahs(searchText) : []
        let ayahs = viewModel.searchAyahs(searchText, scope: scope)

        VStack(alignment: .leading, spacing: 14) {

            // خانة البحث
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color("Font").opacity(0.5))

                RightAlignedTextField(text: $searchText, placeholder: "بحث",
                                      fontName: viewModel.uiFontName, fontSize: 17)
            }
            .padding(.horizontal, 18)
            .frame(height: 52)
            .background(Capsule().fill(cardColor))

            // كل القرآن / السورة الحالية
            HStack(spacing: 10) {
                scopeButton("كل القرآن", value: .all)
                scopeButton("السورة الحالية", value: .currentSurah)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {

                    // السور
                    ForEach(surahs) { surah in
                        Button {
                            viewModel.goToSurah(surah.number)
                        } label: {
                            surahRow(surah)
                        }
                        .buttonStyle(.plain)
                    }

                    // عدد النتائج
                    if query.count >= 2, ayahs.total > 0 {
                        Text(resultsLabel(ayahs.total))
                            .font(.custom(viewModel.uiFontName, size: 13))
                            .foregroundStyle(Color("Font").opacity(0.6))
                            .padding(.top, surahs.isEmpty ? 0 : 6)
                    }

                    // الآيات
                    ForEach(ayahs.results) { ayah in
                        Button {
                            viewModel.goTo(ayah.id)
                        } label: {
                            ayahRow(ayah, query: query)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .tint(Color.accent)
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: - أجزاء الشاشة

    private func scopeButton(_ title: String, value: MushafViewModel.SearchScope) -> some View {
        let isOn = scope == value
        return Button {
            withAnimation(.smooth) { scope = value }
        } label: {
            Text(title)
                .font(.custom(viewModel.uiFontName, size: 14))
                .foregroundStyle(isOn ? Color.white : Color("Font"))
                .padding(.horizontal, 26)
                .frame(height: 50)
                .background(Capsule().fill(isOn ? Color.accent : cardColor))
        }
        .buttonStyle(.plain)
    }

    private func surahRow(_ surah: Surah) -> some View {
        HStack {
            Text("سورة \(surah.name)")
                .font(.custom("thmanyahsans-Bold", size: 15))
                .foregroundStyle(Color("Font"))
            Spacer()
            Text("\(surah.ayahCount.arabicDigits) آية")
                .font(.custom(viewModel.uiFontName, size: 13))
                .foregroundStyle(Color("Font").opacity(0.5))
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24).fill(cardColor))
    }

    private func ayahRow(_ ayah: Ayah, query: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("سورة \(viewModel.surah(ayah.sura)?.name ?? "")")
                    .font(.custom("thmanyahsans-Bold", size: 15))
                    .foregroundStyle(Color("Font"))
                Spacer()
                Text("الآية \(ayah.number.arabicDigits)")
                    .font(.custom(viewModel.uiFontName, size: 13))
                    .foregroundStyle(Color("Font").opacity(0.5))
            }

            Text(highlightedAyah(ayah, query: query))
                .font(.custom(viewModel.quranFontName, size: 22))
                .foregroundStyle(Color("Font"))
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24).fill(cardColor))
    }

    // MARK: - النصوص

    /// «نتيجة واحدة / نتيجتان / ٣ نتائج / ١١ نتيجة» + من وين
    private func resultsLabel(_ count: Int) -> String {
        let number: String
        switch count {
        case 1: number = "نتيجة واحدة"
        case 2: number = "نتيجتان"
        case 3...10: number = "\(count.arabicDigits) نتائج"
        default: number = "\(count.arabicDigits) نتيجة"
        }
        return number + (scope == .all ? " من كل القرآن" : " من السورة الحالية")
    }

    /// الآية بخط المصحف، والكلمة اللي انبحث عنها ملونة.
    /// البحث يصير بالنص الإملائي، والكلمة تتلون في النص العثماني بنفس ترتيبها في الآية
    private func highlightedAyah(_ ayah: Ayah, query: String) -> AttributedString {
        let shownWords = ayah.text.split(separator: " ").map(String.init)
        let searchWords = ayah.simpleText.split(separator: " ").map { MushafViewModel.normalize(String($0)) }
        let queryCount = max(1, query.split(separator: " ").count)

        // الكلمات اللي فيها البحث
        var matched = Set<Int>()
        if searchWords.count >= queryCount {
            for i in 0...(searchWords.count - queryCount) {
                let chunk = searchWords[i..<(i + queryCount)].joined(separator: " ")
                if chunk.contains(query) { matched.formUnion(i..<(i + queryCount)) }
            }
        }
        // إذا عدد الكلمات مختلف بين النصين، نعرض الآية بدون تلوين عشان ما نلون كلمة غلط
        if shownWords.count != searchWords.count { matched = [] }

        // الآية الطويلة: كم كلمة حول أول كلمة
        var start = 0
        var end = shownWords.count
        if shownWords.count > 10 {
            let first = matched.min() ?? 0
            start = max(0, first - 3)
            end = min(shownWords.count, first + 6)
        }

        var result = AttributedString()
        if start > 0 { result += AttributedString("… ") }
        for i in start..<end {
            var word = AttributedString(shownWords[i])
            if matched.contains(i) { word.backgroundColor = Color.accent.opacity(0.2) }
            result += word
            if i < end - 1 { result += AttributedString(" ") }
        }
        if end < shownWords.count { result += AttributedString(" …") }
        return result
    }
}

// MARK: - خانة كتابة تبدأ من اليمين دايماً

/// خانة SwiftUI العادية تاخذ اتجاهها من لغة الجهاز، فتطلع يسار. هذي تبدأ من اليمين دايماً
struct RightAlignedTextField: UIViewRepresentable {

    @Binding var text: String
    let placeholder: String
    let fontName: String
    let fontSize: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeUIView(context: Context) -> AutoFocusTextField {
        let field = AutoFocusTextField()
        let font = UIFont(name: fontName, size: fontSize) ?? .systemFont(ofSize: fontSize)
        let color = UIColor(named: "Font") ?? .label

        field.textAlignment = .right
        field.semanticContentAttribute = .forceRightToLeft
        field.font = font
        field.textColor = color
        field.tintColor = UIColor(named: "Accent")
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.font: font, .foregroundColor: color.withAlphaComponent(0.4)]
        )
        field.returnKeyType = .search
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: AutoFocusTextField, context: Context) {
        if field.text != text { field.text = text }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        @objc func textChanged(_ field: UITextField) {
            text.wrappedValue = field.text ?? ""
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }
    }
}

/// يفتح الكيبورد أول ما يطلع البوب أب
final class AutoFocusTextField: UITextField {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { becomeFirstResponder() }
    }
}

#Preview {
    SearchField(viewModel: MushafViewModel())
}
