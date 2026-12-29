	//
		//  MushafViewModel.swift
		//  Bayn
		//

		import SwiftUI
		import Observation

		@Observable
		final class MushafViewModel {
			
			// MARK: - البيانات
			private(set) var surahs: [Surah] = []
			private(set) var pages: [Page] = []
			private var allAyahs: [Ayah] = []
			private var pageOfAyah: [String: Int] = [:]
			/// كل آية: في أي صفحة تبدأ كل مجموعة من كلماتها (عشان نقلب الصفحة مع القارئ)
			private var wordPages: [String: [(page: Int, firstWord: Int)]] = [:]
			private var simpleCleanByID: [String: String] = [:]
			private var simpleByID: [String: String] = [:]
			
			/// القارئ
			let audio = AudioPlayerViewModel()
			
			// MARK: - حالة الشاشة
			var currentPage: Int? = 1
			/// طلب قفز لصفحة بعيدة (من الفهرس أو البحث أو المرجعيات).
			/// تغيير currentPage لحاله ما يحرك الصفحات إذا كانت الصفحة بعيدة، فالمصحف يقفز لها بـ scrollTo
			var scrollTarget: Int?
			var barsVisible = true
			private(set) var selectedAyahID: String?
			private(set) var activeTools: Set<ReadingTool> = []
			var isSearchPresented = false
			/// الأحدث أول
			private(set) var bookmarkList: [String] = []
			var bookmarks: Set<String> { Set(bookmarkList) }
			
			/// يفتح شاشة الإعدادات (يتربط بعدين)
			var onOpenSettings: () -> Void = {}
			
			// MARK: - الخطوط
			// قيم مخزنة (مو computed) عشان الشاشة تتحدث لما تتغير
			private(set) var showTashkeel = UserDefaults.standard.object(forKey: "bayn.showTashkeel") as? Bool ?? true
			private(set) var fontStyle = QuranFontStyle(rawValue: UserDefaults.standard.string(forKey: "bayn.fontStyle") ?? "") ?? .uthmani
			private(set) var userFontSize = UserDefaults.standard.object(forKey: "bayn.fontSize") as? Int ?? BaynSettingsState.defaultFontSize
			private(set) var lineSpacing = CGFloat(UserDefaults.standard.double(forKey: "bayn.lineSpacing"))
			private(set) var wordSpacing = CGFloat(UserDefaults.standard.double(forKey: "bayn.wordSpacing"))

			/// يقرأ الإعدادات من جديد ويحدث اللي تغير بس
			func reloadSettings() {
				let defaults = UserDefaults.standard
				let size = defaults.object(forKey: "bayn.fontSize") as? Int ?? BaynSettingsState.defaultFontSize
				let lines = CGFloat(defaults.double(forKey: "bayn.lineSpacing"))
				let words = CGFloat(defaults.double(forKey: "bayn.wordSpacing"))
				if size != userFontSize { userFontSize = size }
				if lines != lineSpacing { lineSpacing = lines }
				if words != wordSpacing { wordSpacing = words }

				let tashkeel = defaults.object(forKey: "bayn.showTashkeel") as? Bool ?? true
				let style = QuranFontStyle(rawValue: defaults.string(forKey: "bayn.fontStyle") ?? "") ?? .uthmani
				guard tashkeel != showTashkeel || style != fontStyle else { return }
				showTashkeel = tashkeel
				fontStyle = style
				// الخط أو النص تغير: نعيد حساب الحجم المناسب للشاشة
				lineWidthsAt20 = []
				let fitted = fittedSize
				fittedSize = .zero
				fit(to: fitted)
			}

			private static let maqrooPostScriptName = "Maqroo-Regular"

			var quranFontName: String {
				fontStyle == .readable ? Self.maqrooPostScriptName : "KFGQPCHAFSUthmanicScript-Regula"
			}

			let uiFontName = "thmanyahsans-Regular"
			/// حجم الخط: يتحسب مرة وحدة عشان أطول سطر في المصحف يدخل في عرض الشاشة، والـ١٥ سطر تدخل في طولها
			private(set) var fontSize: CGFloat = 20
			/// طول السطر الواحد (طول الشاشة مقسوم على ١٥)
			private(set) var lineHeight: CGFloat = 40
			private var fittedSize: CGSize = .zero
			/// عرض عينة من أسطر المصحف على حجم ٢٠ (يتحسب مرة وحدة)
			@ObservationIgnored private var lineWidthsAt20: [CGFloat] = []
			
			private let bookmarksKey = "bookmarks"
			
			init() {
				bookmarkList = UserDefaults.standard.stringArray(forKey: bookmarksKey) ?? []
				loadQuran()
				audio.ayahCount = { [weak self] in self?.surah($0)?.ayahCount ?? 0 }
				audio.surahName = { [weak self] in self?.surah($0)?.name ?? "" }
			}
			
			// MARK: - أسئلة الشاشة
			
			func surah(_ number: Int) -> Surah? {
				guard number >= 1, number <= surahs.count else { return nil }
				return surahs[number - 1]
			}
			
			func isActive(_ tool: ReadingTool) -> Bool {
				activeTools.contains(tool)
			}
			
			func isSelected(_ ayahID: String) -> Bool {
				selectedAyahID == ayahID
			}
			
			/// العين: تخفي كل آيات الصفحة، أو الآية المحددة بس
			func hiddenIDs(on page: Page) -> Set<String> {
				guard activeTools.contains(.focus) else { return [] }
				if let selected = selectedAyahID { return [selected] }
				return Set(page.ayahs.map(\.id))
			}
			
			var isSelectedBookmarked: Bool {
				guard let id = selectedAyahID else { return false }
				return bookmarks.contains(id)
			}

			func displayText(for text: String, ayahID: String? = nil) -> String {
				if !showTashkeel {
					if let ayahID, let clean = simpleCleanByID[ayahID] {
						return clean
					}
					return stripDiacritics(text)
				}
				if fontStyle == .readable {
					if let ayahID, let simple = simpleByID[ayahID] {
						return Self.kasraUnderLetter(simple)
					}
					return Self.kasraUnderLetter(text)
				}
				return text
			}

			func resolvedLine(_ line: MushafLine) -> MushafLine {
				let updatedText: String
				if fontStyle == .readable {
					let lookup: [String: String] = showTashkeel ? simpleByID : simpleCleanByID
					let transform: (String) -> String
					if showTashkeel {
						transform = { Self.kasraUnderLetter($0) }
					} else {
						transform = { $0 }
					}
					let fallback: String = showTashkeel ? Self.kasraUnderLetter(line.text) : stripDiacritics(line.text)
					if let rebuilt = rebuildLineText(from: line, lookup: lookup, transform: transform, useBracketMarkers: true) {
						updatedText = rebuilt
					} else {
						updatedText = fallback
					}
				} else if !showTashkeel {
					let identity: (String) -> String = { $0 }
					if let rebuilt = rebuildLineText(from: line, lookup: simpleCleanByID, transform: identity, useBracketMarkers: false) {
						updatedText = rebuilt
					} else {
						updatedText = stripDiacritics(line.text)
					}
				} else {
					return line
				}

				return MushafLine(
					page: line.page,
					number: line.number,
					kind: line.kind,
					sura: line.sura,
					text: updatedText,
					centered: line.centered,
					segments: line.segments
				)
			}

			private func rebuildLineText(
				from line: MushafLine,
				lookup: [String: String],
				transform: (String) -> String,
				useBracketMarkers: Bool
			) -> String? {
				guard line.kind == .text, !line.segments.isEmpty, !lookup.isEmpty else { return nil }
				let ns = line.text as NSString
				let markers = extractVerseMarkers(from: line.text)
				var parts: [String] = []
				parts.reserveCapacity(line.segments.count)

				for (idx, segment) in line.segments.enumerated() {
					guard let sourceAyah = lookup[segment.ayahID] else { return nil }
					let words = sourceAyah.split(whereSeparator: \.isWhitespace).map(String.init)
					let start = min(max(0, segment.firstWord), words.count)
					let end = min(start + max(0, segment.wordCount), words.count)
					let sliceText: String
					if start < end {
						sliceText = words[start..<end].joined(separator: " ")
					} else {
						sliceText = ""
					}

					let rangeMarker = extractMarker(in: segment.fullRange, from: ns)
					let fallbackMarker: String?
					if idx < markers.count && segment.wordCount > 0 {
						fallbackMarker = markers[idx]
					} else {
						fallbackMarker = nil
					}
					let rawMarker: String? = rangeMarker ?? fallbackMarker

					let marker: String
					if useBracketMarkers {
						if let rawMarker {
							let num = Self.arabicNumber(rawMarker)
							if num > 0 {
								marker = " (\(Self.easternArabicDigits(num)))"
							} else {
								marker = ""
							}
						} else {
							marker = ""
						}
					} else if let rawMarker {
						marker = " \(rawMarker)"
					} else {
						marker = ""
					}

					let transformedSlice: String
					if sliceText.isEmpty {
						transformedSlice = ""
					} else {
						transformedSlice = transform(sliceText)
					}

					let combined: String
					if transformedSlice.isEmpty {
						combined = marker.trimmingCharacters(in: .whitespaces)
					} else {
						combined = transformedSlice + marker
					}
					if !combined.isEmpty {
						parts.append(combined)
					}
				}

				if parts.isEmpty { return nil }
				return parts.joined(separator: " ")
			}

			private static func easternArabicDigits(_ number: Int) -> String {
				let digits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
				var result = ""
				for ch in String(number) {
					if let idx = ch.wholeNumberValue, digits.indices.contains(idx) {
						result.append(digits[idx])
					} else {
						result.append(ch)
					}
				}
				return result
			}

			private func extractVerseMarkers(from text: String) -> [String] {
				guard let regex = try? NSRegularExpression(pattern: "\u{06DD}[\u{0660}-\u{0669}]+") else { return [] }
				let ns = text as NSString
				return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map {
					ns.substring(with: $0.range)
				}
			}

			private func extractMarker(in fullRange: NSRange, from ns: NSString) -> String? {
				guard fullRange.location != NSNotFound,
					  fullRange.length > 0,
					  NSMaxRange(fullRange) <= ns.length else { return nil }
				let slice = ns.substring(with: fullRange)
				guard let regex = try? NSRegularExpression(pattern: "\u{06DD}[\u{0660}-\u{0669}]+"),
					  let match = regex.firstMatch(in: slice, range: NSRange(location: 0, length: (slice as NSString).length)) else {
					return nil
				}
				return (slice as NSString).substring(with: match.range)
			}

			private func stripDiacritics(_ text: String) -> String {
				String(text.unicodeScalars.filter { !Self.isDiacritic($0) }.map(Character.init))
			}
			
			// MARK: - حجم الخط
			
			/// يحسب حجم الخط وطول السطر على مقاس الشاشة
			func fit(to size: CGSize) {
				guard size.width > 0, size.height > 0, size != fittedSize, !pages.isEmpty else { return }
				fittedSize = size
				
				if lineWidthsAt20.isEmpty {
					// عينة سطر من كل ٨ أسطر تكفي، وتخلي فتح التطبيق سريع
					let lines = pages.flatMap(\.lines).filter { $0.kind == .text && !$0.centered }
					lineWidthsAt20 = stride(from: 0, to: lines.count, by: 8)
						.map { MushafLayout.naturalWidth(of: displayLine(lines[$0]).text, fontName: quranFontName, fontSize: 20) }
						.sorted()
				}
				
				let width = size.width - MushafLayout.sidePadding * 2
				let height = size.height - MushafLayout.topArea - MushafLayout.bottomArea
				lineHeight = floor(height / 15)
				
				// الحجم يتحسب على أغلب الأسطر (٨٥٪) عشان ما تطلع فراغات كبيرة بين الكلمات.
				// الأسطر القليلة الأطول يصغر خطها شوي لحالها عشان تدخل
				let typical = lineWidthsAt20.isEmpty ? 1 : lineWidthsAt20[Int(Double(lineWidthsAt20.count - 1) * 0.85)]
				let byWidth = 20 * width / typical
				let byHeight = lineHeight / MushafLayout.lineHeightRatio
				fontSize = floor(min(byWidth, byHeight) * 10) / 10
			}
			
			// MARK: - أفعال المستخدم
			
			/// تاب على الصفحة: يلغي التحديد إذا فيه آية محددة، وإلا يظهر/يخفي الأشرطة
			func tapPage() {
				if selectedAyahID != nil {
					selectedAyahID = nil
				} else {
					barsVisible.toggle()
				}
			}
			
			/// ضغط طويل على آية
			func selectAyah(_ id: String) {
				selectedAyahID = id
				barsVisible = true
			}
			
			func clearSelection() {
				selectedAyahID = nil
			}
			
			/// ضغط زر في السايد بار
			func tapTool(_ tool: ReadingTool) {
				switch tool {
				case .ruler, .focus:
					if activeTools.contains(tool) {
						activeTools.remove(tool)
					} else {
						// المسطرة والعين: وحدة بس منهم
						activeTools.remove(tool == .ruler ? .focus : .ruler)
						activeTools.insert(tool)
					}
				case .listen:
					if audio.isActive { audio.stop() } else { startListening() }
				case .record:
					// يشتغل بعد ربط المودل
					break
				case .bookmark:
					toggleBookmark()
				case .settings:
					onOpenSettings()
				case .search:
					isSearchPresented = true
				}
			}
			
			private func toggleBookmark() {
				guard let id = selectedAyahID else { return }
				if bookmarkList.contains(id) {
					bookmarkList.removeAll { $0 == id }
				} else {
					bookmarkList.insert(id, at: 0)
				}
				UserDefaults.standard.set(bookmarkList, forKey: bookmarksKey)
			}
			
			func ayah(_ id: String) -> Ayah? {
				allAyahs.first { $0.id == id }
			}
			
			
			func openBookmark(_ id: String) {
				audio.stop()   // عشان القارئ ما يقلب الصفحة لمكانه
				goTo(id)
				selectAyah(id)   // <- هذا السطر الجديد
			}
			
			// MARK: - القارئ
			
			/// الأدوات اللي تطلع مفعلة في السايد بار (السماعة مفعلة وقت القراءة)
			var displayedTools: Set<ReadingTool> {
				audio.isActive ? activeTools.union([.listen]) : activeTools
			}
			
			/// يبدأ من الآية المحددة، وإذا ما فيه، من أول آية تبدأ في الصفحة
			private func startListening() {
				var id = selectedAyahID
				if id == nil, let number = currentPage, number >= 1, number <= pages.count {
					let page = pages[number - 1]
					id = page.ayahs.first { pageOfAyah[$0.id] == number }?.id ?? page.ayahs.first?.id
				}
				guard let id, let start = AudioPlayerViewModel.split(id) else { return }
				audio.play(sura: start.sura, ayah: start.ayah)
			}
			
			/// يقلب الصفحة لمكان الكلمة اللي يقرأها القارئ
			func followReciter() {
				guard let id = audio.currentAyahID, let parts = wordPages[id] else { return }
				let word = audio.currentWords?.lowerBound ?? 0
				let page = parts.last { $0.firstWord <= word }?.page ?? parts[0].page
				if currentPage != page { currentPage = page }
			}
			
			/// يروح لصفحة الآية (من نتائج البحث)
			func goTo(_ ayahID: String) {
				if let page = pageOfAyah[ayahID] {
					currentPage = page
					scrollTarget = page
				}
				isSearchPresented = false
			}
			
			// MARK: - البحث
			
			enum SearchScope { case all, currentSurah }
			
			/// سورة الصفحة الحالية
			var currentSurahNumber: Int? {
				guard let number = currentPage, number >= 1, number <= pages.count else { return nil }
				return pages[number - 1].lines.first(where: { $0.kind == .text })?.sura
			}
			
			/// الآيات اللي فيها الكلمة (أول ١٠٠ نتيجة + العدد الكامل)
			func searchAyahs(_ query: String, scope: SearchScope) -> (results: [Ayah], total: Int) {
				let q = Self.normalize(query).trimmingCharacters(in: .whitespaces)
				guard q.count >= 2 else { return ([], 0) }
				let surah = scope == .currentSurah ? currentSurahNumber : nil
				let matches = allAyahs.filter { ayah in
					(surah == nil || ayah.sura == surah) && ayah.searchText.contains(q)
				}
				return (Array(matches.prefix(100)), matches.count)
			}
			
			/// السور اللي اسمها فيه الكلمة ("البقرة" أو "سورة البقرة")
			func searchSurahs(_ query: String) -> [Surah] {
				var q = Self.normalize(query).trimmingCharacters(in: .whitespaces)
				if q.hasPrefix("سوره ") { q = String(q.dropFirst(5)) }
				guard q.count >= 2 else { return [] }
				return surahs.filter { Self.normalize($0.name).contains(q) }
			}
			
			/// يروح لأول صفحة في السورة
			func goToSurah(_ number: Int) {
				goTo("\(number):1")
			}
			
			/// يشيل التشكيل ويوحد الحروف (أ إ آ ٱ ← ا، ى ← ي، ة ← ه)
			nonisolated static func normalize(_ text: String) -> String {
				String(text.compactMap { char -> Character? in
					let n = normalizeChar(char)
					return n.unicodeScalars.allSatisfy(isDiacritic) ? nil : n
				})
			}
			
			/// نفس التوحيد بس حرف بحرف (عشان نلون الكلمة في النتائج)
			nonisolated static func normalizeChar(_ char: Character) -> Character {
				let base = char.unicodeScalars.filter { !isDiacritic($0) }
				guard let first = base.first else { return char }
				switch first {
				case "أ", "إ", "آ", "ٱ": return "ا"
				case "ى": return "ي"
				case "ة": return "ه"
				default: return Character(first)
				}
			}
			
			nonisolated private static func isDiacritic(_ scalar: Unicode.Scalar) -> Bool {
				switch scalar.value {
				case 0x064B...0x065F, 0x0670, 0x0640, 0x06D6...0x06ED: return true
				default: return false
				}
			}
			
			// MARK: - قراءة الملفات
			
			private func loadQuran() {
				guard
					let hafsURL = Bundle.main.url(forResource: "quran-hafs", withExtension: "txt"),
					let linesURL = Bundle.main.url(forResource: "quran-lines", withExtension: "txt"),
					let simpleURL = Bundle.main.url(forResource: "quran-simple", withExtension: "txt"),
					let dataURL = Bundle.main.url(forResource: "quran-data", withExtension: "xml"),
					let hafsText = try? String(contentsOf: hafsURL, encoding: .utf8),
					let linesText = try? String(contentsOf: linesURL, encoding: .utf8),
					let simpleFile = try? String(contentsOf: simpleURL, encoding: .utf8),
					let data = try? String(contentsOf: dataURL, encoding: .utf8)
				else {
					print("⚠️ ما لقيت ملفات القرآن في Resources")
					return
				}

				if let simpleCleanURL = Bundle.main.url(forResource: "quran-simple-clean", withExtension: "txt"),
				   let simpleCleanText = try? String(contentsOf: simpleCleanURL, encoding: .utf8) {
					simpleCleanByID = Self.parseLines(simpleCleanText)
				}
				
				// ١. السور
				surahs = Self.matches(#"<sura index="(\d+)" ayas="(\d+)" start="(\d+)" name="([^"]+)""#, in: data)
					.compactMap { row in
						guard let n = Int(row[0]), let count = Int(row[1]), let start = Int(row[2]) else { return nil }
						return Surah(number: n, name: row[3], ayahCount: count, startIndex: start)
					}
				
				// ٢. الآيات (النص العثماني للعرض، والإملائي للبحث)
				let hafs = Self.parseLines(hafsText)
				let simple = Self.parseLines(simpleFile)
				simpleByID = simple
				var ayahs: [Ayah] = []
				var ayahByID: [String: Ayah] = [:]
				ayahs.reserveCapacity(6236)
				for surah in surahs {
					for number in 1...surah.ayahCount {
						let id = "\(surah.number):\(number)"
						var c = Self.kasraUnderLetter(simple[id] ?? "")
						// Tanzil يحط البسملة داخل الآية الأولى، نشيلها من نص البحث
						if number == 1 && surah.number != 1 && surah.number != 9 {
							c = Self.dropBismillah(c)
						}
						let ayah = Ayah(sura: surah.number, number: number, text: hafs[id] ?? "",
										simpleText: c, searchText: Self.normalize(c))
						ayahs.append(ayah)
						ayahByID[id] = ayah
					}
				}
				allAyahs = ayahs
				
				// ٣. الأجزاء
				let juzStarts = Self.matches(#"<juz index="(\d+)" sura="(\d+)" aya="(\d+)""#, in: data)
					.compactMap { row -> Int? in
						guard let s = Int(row[1]), let a = Int(row[2]), let surah = surah(s) else { return nil }
						return surah.startIndex + a - 1
					}
				
				// ٤. الصفحات وأسطرها (من نص مجمع الملك فهد)
				var linesByPage: [Int: [MushafLine]] = [:]
				var wordsSoFar: [String: Int] = [:]
				var wordMap: [String: [(page: Int, firstWord: Int)]] = [:]
				for raw in linesText.split(whereSeparator: \.isNewline) {
					let parts = raw.split(separator: "|", maxSplits: 6, omittingEmptySubsequences: false)
					guard parts.count == 7,
						  let page = Int(parts[0]), let number = Int(parts[1]),
						  let kind = MushafLine.Kind(rawValue: String(parts[2])),
						  let sura = Int(parts[3]), let startAya = Int(parts[4]) else { continue }
					let text = String(parts[6])
					let segments = kind == .text ? Self.segments(in: text, sura: sura, startAya: startAya, wordsSoFar: &wordsSoFar) : []
					for segment in segments where segment.wordCount > 0 && wordMap[segment.ayahID]?.last?.page != page {
						wordMap[segment.ayahID, default: []].append((page, segment.firstWord))
					}
					linesByPage[page, default: []].append(
						MushafLine(page: page, number: number, kind: kind, sura: sura, text: text,
								   centered: parts[5] == "1", segments: segments)
					)
				}
				
				var builtPages: [Page] = []
				var map: [String: Int] = [:]
				for number in linesByPage.keys.sorted() {
					let lines = linesByPage[number] ?? []
					var ids: [String] = []
					for line in lines {
						for segment in line.segments where ids.last != segment.ayahID {
							ids.append(segment.ayahID)
							if map[segment.ayahID] == nil { map[segment.ayahID] = number }
						}
					}
					let pageAyahs = ids.compactMap { ayahByID[$0] }
					let first = pageAyahs.first.flatMap { ayah in surah(ayah.sura).map { $0.startIndex + ayah.number - 1 } } ?? 0
					let juz = (juzStarts.lastIndex { $0 <= first } ?? 0) + 1
					builtPages.append(Page(number: number, lines: lines, ayahs: pageAyahs, juz: juz))
				}
				pages = builtPages
				pageOfAyah = map
				wordPages = wordMap
				
				if pages.count != 604 || ayahs.count != 6236 {
					print("⚠️ عدد الصفحات أو الآيات غلط: \(pages.count) / \(ayahs.count)")
				}
			}
			
			/// يقسم السطر لأجزاء آيات: كل علامة ۝ رقم تنهي آية، واللي بعدها الآية اللي بعدها
			private static func segments(in text: String, sura: Int, startAya: Int,
										 wordsSoFar: inout [String: Int]) -> [MushafLine.Segment] {
				let ns = text as NSString
				guard let regex = try? NSRegularExpression(pattern: "\u{06DD}[\u{0660}-\u{0669}]+") else { return [] }
				var result: [MushafLine.Segment] = []
				var cursor = 0
				var aya = startAya
				
				for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
					let textRange = trimmed(NSRange(location: cursor, length: match.range.location - cursor), in: ns)
					let start = textRange.length > 0 ? textRange.location : match.range.location
					let id = "\(sura):\(aya)"
					let count = MushafLine.wordRanges(in: textRange, of: ns).count
					result.append(MushafLine.Segment(
						ayahID: id,
						textRange: textRange,
						fullRange: NSRange(location: start, length: NSMaxRange(match.range) - start),
						firstWord: wordsSoFar[id, default: 0],
						wordCount: count
					))
					wordsSoFar[id, default: 0] += count
					aya = arabicNumber(ns.substring(with: match.range)) + 1
					cursor = NSMaxRange(match.range)
				}
				
				let rest = trimmed(NSRange(location: cursor, length: ns.length - cursor), in: ns)
				if rest.length > 0 {
					let id = "\(sura):\(aya)"
					let count = MushafLine.wordRanges(in: rest, of: ns).count
					result.append(MushafLine.Segment(ayahID: id, textRange: rest, fullRange: rest,
													 firstWord: wordsSoFar[id, default: 0], wordCount: count))
					wordsSoFar[id, default: 0] += count
				}
				return result
			}
			
			private static func trimmed(_ range: NSRange, in ns: NSString) -> NSRange {
				var start = range.location
				var end = NSMaxRange(range)
				let spaces: Set<unichar> = [0x20, 0xA0]
				while start < end, spaces.contains(ns.character(at: start)) { start += 1 }
				while end > start, spaces.contains(ns.character(at: end - 1)) { end -= 1 }
				return NSRange(location: start, length: end - start)
			}
			
			/// "۝١٤" ← 14
			private static func arabicNumber(_ text: String) -> Int {
				var value = 0
				for scalar in text.unicodeScalars where (0x0660...0x0669).contains(scalar.value) {
					value = value * 10 + Int(scalar.value - 0x0660)
				}
				return value
			}
			
			/// خط مقروء: الكسرة مع الشدة تنزل تحت الحرف بدل ما تصغر داخل الشدة
			/// (حرف مخفي CGJ بين الكسرة والشدة، مثل التجربة اللي اعتمدناها)
			private static func kasraUnderLetter(_ text: String) -> String {
				text.replacingOccurrences(of: "\u{0651}\u{0650}", with: "\u{0650}\u{034F}\u{0651}", options: .literal)
					.replacingOccurrences(of: "\u{0650}\u{0651}", with: "\u{0650}\u{034F}\u{0651}", options: .literal)
			}
			
			/// يقرأ سطور الملف: "سورة|آية|نص" ويرجعها حسب "سورة:آية"
			private static func parseLines(_ text: String) -> [String: String] {
				var result: [String: String] = [:]
				for raw in text.split(whereSeparator: \.isNewline) {
					// نشيل الرمز المخفي (BOM) اللي يكون أحياناً في أول الملف
					let line = String(String.UnicodeScalarView(raw.unicodeScalars.filter { $0 != "\u{FEFF}" }))
					guard !line.hasPrefix("#") else { continue }
					let parts = line.split(separator: "|", maxSplits: 2)
					guard parts.count == 3, let s = Int(parts[0]), let a = Int(parts[1]) else { continue }
					result["\(s):\(a)"] = String(parts[2])
				}
				return result
			}
			
			/// يشيل أول ٤ كلمات إذا كانت البسملة
			private static func dropBismillah(_ text: String) -> String {
				let words = text.split(separator: " ")
				guard words.count > 4,
					  normalize(words.prefix(4).joined(separator: " ")) == "بسم الله الرحمن الرحيم"
						else { return text }
				return words.dropFirst(4).joined(separator: " ")
			}
			
			private static func matches(_ pattern: String, in text: String) -> [[String]] {
				guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
				let ns = text as NSString
				return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
					(1..<match.numberOfRanges).map { ns.substring(with: match.range(at: $0)) }
				}
			}
		}
