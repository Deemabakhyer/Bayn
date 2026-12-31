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
			// يسامح في الحروف اللي تتلخبط (عسر القراءة)
			let ayahs = viewModel.searchAyahsForgiving(searchText, scope: scope)

			VStack(alignment: .leading, spacing: 14) {
				searchBar
				scopeSelector

				ScrollView {
					LazyVStack(alignment: .leading, spacing: 12) {
						ForEach(surahs) { surah in
							Button {
								viewModel.goToSurah(surah.number)
							} label: {
								surahRow(surah)
							}
							.buttonStyle(.plain)
						}

						if let status = statusText(
							query: query,
							total: ayahs.total,
							approximate: ayahs.approximate,
							hasSurahs: !surahs.isEmpty
						) {
							Text(status)
								.font(.custom(viewModel.uiFontName, size: 15))
								.foregroundStyle(Color("Font").opacity(0.7))
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(.top, surahs.isEmpty ? 0 : 6)
						}

						ForEach(ayahs.results) { ayah in
							Button {
								viewModel.goTo(ayah.id)
							} label: {
								ayahRow(ayah, query: query, approximate: ayahs.approximate)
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

		private var searchBar: some View {
			HStack(spacing: 8) {
				Image(systemName: "magnifyingglass")
					.foregroundStyle(Color("Font").opacity(0.55))

				RightAlignedTextField(
					text: $searchText,
					placeholder: "اكتب كلمة أو اسم سورة",
					fontName: viewModel.uiFontName,
					fontSize: 19
				)

				if !searchText.isEmpty {
					Button {
						searchText = ""
					} label: {
						Image(systemName: "xmark.circle.fill")
							.font(.system(size: 20))
							.foregroundStyle(Color("Font").opacity(0.45))
					}
					.buttonStyle(.plain)
					.accessibilityLabel("مسح")
				}
			}
			.padding(.horizontal, 18)
			.frame(height: 52)
			.background(Capsule().fill(cardColor))
		}

		private var scopeSelector: some View {
			HStack(spacing: 10) {
				scopeButton("كل القرآن", value: .all)
				scopeButton("السورة الحالية", value: .currentSurah)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}

		private func scopeButton(_ title: String, value: MushafViewModel.SearchScope) -> some View {
			let isOn = scope == value
			return Button {
				withAnimation(.smooth) { scope = value }
			} label: {
				Text(title)
					.font(.custom(viewModel.uiFontName, size: 14))
					.foregroundStyle(isOn ? Color.Parchment : Color("Font"))
					.padding(.horizontal, 26)
					.frame(height: 50)
					.background(Capsule().fill(isOn ? Color.accent : cardColor))
			}
			.buttonStyle(.plain)
		}

		private func surahRow(_ surah: Surah) -> some View {
			HStack {
				Text("سورة \(surah.name)")
					.font(.custom(FontChoice.shared.resolve("thmanyahsans-Bold"), size: 17))
					.foregroundStyle(Color("Font"))
				Spacer()
				Text("\(surah.ayahCount.arabicDigits) آية")
					.font(.custom(viewModel.uiFontName, size: 13))
					.foregroundStyle(Color("Font").opacity(0.55))
			}
			.padding(18)
			.background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(cardColor))
		}

		private func ayahRow(_ ayah: Ayah, query: String, approximate: Bool) -> some View {
			VStack(alignment: .leading, spacing: 8) {
				HStack {
					Text("سورة \(viewModel.surah(ayah.sura)?.name ?? "")")
						.font(.custom(FontChoice.shared.resolve("thmanyahsans-Bold"), size: 15))
						.foregroundStyle(Color("Font"))
					Spacer()
					Text("الآية \(ayah.number.arabicDigits)")
						.font(.custom(viewModel.uiFontName, size: 13))
						.foregroundStyle(Color("Font").opacity(0.55))
				}

				Text(highlightedAyah(ayah, query: query, approximate: approximate))
					.font(.custom(viewModel.quranFontName, size: 25))
					.lineSpacing(6)
					.foregroundStyle(Color("Font"))
					.multilineTextAlignment(.leading)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(18)
			.background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(cardColor))
		}

		// MARK: - النصوص

		private func statusText(query: String, total: Int, approximate: Bool, hasSurahs: Bool) -> String? {
			if query.count >= 2, total > 0 {
				let label = resultsLabel(total)
				return approximate ? "ما لقينا نفس الكتابة، هذي \(label) قريبة منها" : label
			}
			if query.count == 1 { return "اكتب حرفين أو أكثر" }
			if query.count >= 2, !hasSurahs { return "ما فيه نتائج، جرب كلمة ثانية من الآية" }
			return nil
		}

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

		private func highlightedAyah(_ ayah: Ayah, query rawQuery: String, approximate: Bool = false) -> AttributedString {
			let shownWords = ayah.text.split(separator: " ").map(String.init)
			let searchWords: [String] = ayah.simpleText.split(separator: " ").map { word in
				approximate ? MushafViewModel.looseKey(String(word)) : MushafViewModel.normalize(String(word))
			}
			let query: String = approximate ? MushafViewModel.looseKey(rawQuery) : rawQuery
			let queryCount = max(1, query.split(separator: " ").count)

			var matched = Set<Int>()
			if !query.isEmpty, searchWords.count >= queryCount {
				for i in 0...(searchWords.count - queryCount) {
					let chunk = searchWords[i..<(i + queryCount)].joined(separator: " ")
					if chunk.contains(query) {
						matched.formUnion(i..<(i + queryCount))
					}
				}
			}
			if shownWords.count != searchWords.count {
				matched = []
			}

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
				if matched.contains(i) {
					word.backgroundColor = Color.accent.opacity(0.22)
				}
				result += word
				if i < end - 1 { result += AttributedString(" ") }
			}
			if end < shownWords.count { result += AttributedString(" …") }
			return result
		}
	}

	// MARK: - خانة كتابة تبدأ من اليمين دايماً

	struct RightAlignedTextField: UIViewRepresentable {

		@Binding var text: String
		let placeholder: String
		let fontName: String
		let fontSize: CGFloat

		func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

		func makeUIView(context: Context) -> AutoFocusTextField {
			let field = AutoFocusTextField()
			field.textAlignment = .right
			field.semanticContentAttribute = .forceRightToLeft
			field.returnKeyType = .search
			field.delegate = context.coordinator
			field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
			field.setContentHuggingPriority(.defaultLow, for: .horizontal)
			field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
			applyStyle(to: field)
			return field
		}

		func updateUIView(_ field: AutoFocusTextField, context: Context) {
			if field.text != text {
				field.text = text
			}
			applyStyle(to: field)
		}

		private func applyStyle(to field: AutoFocusTextField) {
			let font = UIFont(name: fontName, size: fontSize) ?? .systemFont(ofSize: fontSize)
			let color = UIColor(named: "Font") ?? .label
			field.font = font
			field.textColor = color
			field.tintColor = UIColor(named: "Accent") ?? .tintColor
			field.attributedPlaceholder = NSAttributedString(
				string: placeholder,
				attributes: [.font: font, .foregroundColor: color.withAlphaComponent(0.45)]
			)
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

	final class AutoFocusTextField: UITextField {
		private var didFocusOnce = false

		override func didMoveToWindow() {
			super.didMoveToWindow()
			if window != nil, !didFocusOnce {
				didFocusOnce = true
				DispatchQueue.main.async { [weak self] in
					self?.becomeFirstResponder()
				}
			}
		}
	}

	#Preview {
		SearchField(viewModel: MushafViewModel())
	}
