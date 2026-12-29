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
    /// كلمات كل آية بالنص العثماني (مثل ما تنقسم في أسطر المصحف)
    private var uthmaniWordsByID: [String: [String]] = [:]
    /// لكل آية: كل كلمة عثمانية وش يقابلها من كلمات النص الإملائي (يتحسب أول ما نحتاجه)
    @ObservationIgnored private var wordMapCache: [String: [Range<Int>]] = [:]
    
    /// القارئ
    let audio = AudioPlayerViewModel()
    /// المايك: يتابع قراءة المستخدم
    let recitation = RecitationViewModel()
    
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
    var showTashkeel: Bool {
        if UserDefaults.standard.object(forKey: "bayn.showTashkeel") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "bayn.showTashkeel")
    }

    var fontStyle: QuranFontStyle {
        let raw = UserDefaults.standard.string(forKey: "bayn.fontStyle") ?? QuranFontStyle.uthmani.rawValue
        return QuranFontStyle(rawValue: raw) ?? .uthmani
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

    /// السطر بالخط اللي اختاره المستخدم. إذا تغير النص (خط مقروء أو بدون تشكيل)
    /// نحسب أماكن الآيات من جديد على النص الجديد، عشان العين والتلوين والضغط يجون في مكانهم
    func resolvedLine(_ line: MushafLine) -> MushafLine {
        let rebuilt: (text: String, segments: [MushafLine.Segment])?
        if fontStyle == .readable {
            if showTashkeel {
                rebuilt = rebuildLine(line, lookup: simpleByID, cacheTag: "s",
                                      transform: { Self.kasraUnderLetter($0) }, useBracketMarkers: true)
            } else {
                rebuilt = rebuildLine(line, lookup: simpleCleanByID, cacheTag: "c",
                                      transform: { $0 }, useBracketMarkers: true)
            }
        } else if !showTashkeel {
            rebuilt = rebuildLine(line, lookup: simpleCleanByID, cacheTag: "c",
                                  transform: { $0 }, useBracketMarkers: false)
        } else {
            return line
        }
        // إذا ما قدرنا نبنيه (نادر): نخلي السطر الأصلي، أحسن من نص ما يطابق أماكنه
        guard let rebuilt else { return line }

        return MushafLine(
            page: line.page,
            number: line.number,
            kind: line.kind,
            sura: line.sura,
            text: rebuilt.text,
            centered: line.centered,
            segments: rebuilt.segments
        )
    }

    /// يبني نص السطر من النص الإملائي، ومعه أماكن الآيات في النص الجديد.
    /// أرقام الكلمات (firstWord و wordCount) تبقى نفس أرقام العثماني، عشان القارئ والمايك والعين
    private func rebuildLine(
        _ line: MushafLine,
        lookup: [String: String],
        cacheTag: String,
        transform: (String) -> String,
        useBracketMarkers: Bool
    ) -> (text: String, segments: [MushafLine.Segment])? {
        guard line.kind == .text, !line.segments.isEmpty, !lookup.isEmpty else { return nil }
        let ns = line.text as NSString
        let markers = extractVerseMarkers(from: line.text)
        var text = ""
        var length = 0   // طول النص بوحدات NSString
        var segments: [MushafLine.Segment] = []
        segments.reserveCapacity(line.segments.count)

        for (idx, segment) in line.segments.enumerated() {
            guard let sourceAyah = lookup[segment.ayahID] else {
                print("⚠️ ما لقيت الآية \(segment.ayahID) في النص الإملائي")   // 🔎 مؤقت
                return nil
            }
            let simpleWords = sourceAyah.split(whereSeparator: \.isWhitespace).map(String.init)
            let map = wordMap(for: segment.ayahID, simpleWords: simpleWords, cacheTag: cacheTag)

            // كلمات الجزء: كل كلمة عثمانية ياخذ اللي يقابلها من الإملائي.
            // إذا كلمة عثمانية وحدة تقابل كلمتين (مثل «يَٰٓأَيُّهَا» و«يا أيها») نربطهم بمسافة رفيعة
            // عشان تنحسب كلمة وحدة وما تتزحزح أرقام الكلمات اللي بعدها
            var groups: [String] = []
            let uthmani = uthmaniWordsByID[segment.ayahID] ?? []
            for u in segment.firstWord..<(segment.firstWord + segment.wordCount) where u < map.count {
                let range = map[u]
                if !range.isEmpty {
                    groups.append(simpleWords[range].joined(separator: "\u{2009}"))
                } else if u < uthmani.count, Self.skeleton(uthmani[u]).isEmpty {
                    // علامة بدون حروف (مثل ۞): نخليها زي ما هي، عشان أرقام الكلمات ما تتزحزح
                    groups.append(uthmani[u])
                }
            }
            let sliceText = groups.isEmpty ? "" : transform(groups.joined(separator: " "))

            let rangeMarker = extractMarker(in: segment.fullRange, from: ns)
            let fallbackMarker: String? = (idx < markers.count && segment.wordCount > 0) ? markers[idx] : nil
            var marker = ""
            if let rawMarker = rangeMarker ?? fallbackMarker {
                if useBracketMarkers {
                    let num = Self.arabicNumber(rawMarker)
                    if num > 0 { marker = " (\(Self.easternArabicDigits(num)))" }
                } else {
                    marker = " \(rawMarker)"
                }
            }
            let combined = sliceText.isEmpty ? marker.trimmingCharacters(in: .whitespaces) : sliceText + marker

            // بين الأجزاء مسافة
            if !combined.isEmpty, !text.isEmpty {
                text += " "
                length += 1
            }
            let start = length
            let sliceLength = (sliceText as NSString).length
            let fullLength = (combined as NSString).length
            segments.append(MushafLine.Segment(
                ayahID: segment.ayahID,
                textRange: NSRange(location: start, length: sliceLength),
                fullRange: NSRange(location: start, length: fullLength),
                firstWord: segment.firstWord,
                wordCount: segment.wordCount
            ))
            text += combined
            length += fullLength
        }

        return text.isEmpty ? nil : (text, segments)
    }

    /// لكل كلمة عثمانية في الآية: وش يقابلها من كلمات النص الإملائي.
    /// النصين أحياناً يقسمون الكلمات بشكل مختلف («يَٰٓأَيُّهَا» كلمة، «يا أيها» كلمتين)،
    /// فنطابقهم بالحروف. إذا كلمتين عثمانيتين تقابل كلمة وحدة، الكلمة تروح لأول وحدة منهم
    private func wordMap(for ayahID: String, simpleWords: [String], cacheTag: String) -> [Range<Int>] {
        let key = cacheTag + ayahID
        if let cached = wordMapCache[key] { return cached }
        let uthmani = uthmaniWordsByID[ayahID] ?? []
        let map = Self.alignWords(uthmani.map(Self.skeleton), simpleWords.map(Self.skeleton))
        wordMapCache[key] = map
        return map
    }

    /// الحروف بس، بعد ما نوحد الرسم: بدون ألفات وهمزات، والياء والواو الصغيرة حروف عادية
    private static func skeleton(_ word: String) -> [Unicode.Scalar] {
        var result: [Unicode.Scalar] = []
        for scalar in word.unicodeScalars {
            switch scalar.value {
            case 0x0621, 0x0622, 0x0623, 0x0625, 0x0627, 0x0671, 0x0654, 0x0655: continue
            case 0x0624, 0x06E5: result.append("و")
            case 0x0626, 0x0649, 0x06E6, 0x06E7: result.append("ي")
            case 0x0629: result.append("ه")
            case 0x0628...0x064A: result.append(scalar)
            default: continue
            }
        }
        return result
    }

    /// يطابق كلمات العثماني (u) مع الإملائي (s) بأقل اختلاف في الحروف.
    /// الكلمة ممكن تقابل كلمة، أو كلمتين أو ثلاث، أو العكس
    private static func alignWords(_ u: [[Unicode.Scalar]], _ s: [[Unicode.Scalar]]) -> [Range<Int>] {
        let n = u.count, m = s.count
        guard n > 0 else { return [] }
        guard m > 0 else { return Array(repeating: 0..<0, count: n) }
        let steps = [(1, 1), (1, 2), (2, 1), (1, 3), (3, 1), (1, 0), (0, 1)]
        let inf = Double.greatestFiniteMagnitude
        var cost = Array(repeating: Array(repeating: inf, count: m + 1), count: n + 1)
        var from = Array(repeating: Array(repeating: (0, 0), count: m + 1), count: n + 1)
        cost[0][0] = 0
        let band = max(12, abs(n - m) + 4)
        for i in 0...n {
            // الفرق بين ترتيب الكلمتين ما يكون كبير، فنشوف حول القطر بس (أسرع للآيات الطويلة)
            for j in 0...m where abs(i - j) <= band && cost[i][j] < inf {
                for (du, ds) in steps where i + du <= n && j + ds <= m {
                    let a = u[i..<(i + du)].flatMap { $0 }
                    let b = s[j..<(j + ds)].flatMap { $0 }
                    var c = Double(editDistance(a, b)) / Double(max(a.count, b.count, 1))
                    if du == 0 || ds == 0 { c = 1.5 }            // كلمة ما لها مقابل
                    else if du + ds > 2 { c += 0.1 }              // نفضّل كلمة بكلمة
                    if cost[i][j] + c < cost[i + du][j + ds] {
                        cost[i + du][j + ds] = cost[i][j] + c
                        from[i + du][j + ds] = (du, ds)
                    }
                }
            }
        }
        // نرجع من الآخر ونوزع الكلمات
        var map = Array(repeating: 0..<0, count: n)
        var i = n, j = m
        while i > 0 || j > 0 {
            let (du, ds) = from[i][j]
            if du == 0 && ds == 0 { break }
            if du > 0 {
                // لأول كلمة عثمانية فيها حروف (علامة الحزب ۞ مثلاً ما فيها حروف)
                let owner = ((i - du)..<i).first { !u[$0].isEmpty } ?? (i - du)
                map[owner] = (j - ds)..<j
            }
            i -= du
            j -= ds
        }
        return map
    }

    private static func editDistance(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count)
        var cur = prev
        for i in 1...a.count {
            cur[0] = i
            for j in 1...b.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            swap(&prev, &cur)
        }
        return prev[b.count]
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
                .map { MushafLayout.naturalWidth(of: lines[$0].text, fontName: quranFontName, fontSize: 20) }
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
            if audio.isActive {
                audio.stop()
            } else {
                recitation.stop()   // المايك والقارئ ما يشتغلون مع بعض
                startListening()
            }
        case .record:
            if recitation.isActive {
                recitation.stop()
            } else {
                audio.stop()        // المايك يوقف القارئ
                startRecitation()
            }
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
        recitation.stop()
        goTo(id)
        selectAyah(id)   // <- هذا السطر الجديد
    }
    
    // MARK: - القارئ
    
    /// الأدوات اللي تطلع مفعلة في السايد بار (السماعة وقت القارئ، والمايك وقت التسميع)
    var displayedTools: Set<ReadingTool> {
        var tools = activeTools
        if audio.isActive { tools.insert(.listen) }
        if recitation.isActive { tools.insert(.record) }
        return tools
    }
    
    /// الآية اللي يبدأ منها القارئ أو المايك: المحددة، وإذا ما فيه، أول آية تبدأ في الصفحة
    private var startAyahID: String? {
        if let selectedAyahID { return selectedAyahID }
        guard let number = currentPage, number >= 1, number <= pages.count else { return nil }
        let page = pages[number - 1]
        return page.ayahs.first { pageOfAyah[$0.id] == number }?.id ?? page.ayahs.first?.id
    }
    
    private func startListening() {
        guard let id = startAyahID, let start = AudioPlayerViewModel.split(id) else { return }
        audio.play(sura: start.sura, ayah: start.ayah)
    }
    
    /// المايك: يعطيه أسطر المصحف بالترتيب من آية البداية لين آخر المصحف
    /// (أجزاء الآيات اللي قبل آية البداية في نفس السطر ما تدخل)
    private func startRecitation() {
        guard let id = startAyahID, let startPage = pageOfAyah[id] else { return }
        let order = Dictionary(uniqueKeysWithValues: allAyahs.enumerated().map { ($1.id, $0) })
        guard let startIndex = order[id] else { return }
        var lines: [RecitationViewModel.Line] = []
        for page in pages[(startPage - 1)...] {
            for line in page.lines where line.kind == .text {
                let ns = line.text as NSString
                let parts = line.segments.compactMap { segment -> RecitationViewModel.Part? in
                    guard segment.wordCount > 0, let index = order[segment.ayahID], index >= startIndex else { return nil }
                    let words = MushafLine.wordRanges(in: segment.textRange, of: ns).map { ns.substring(with: $0) }
                    // إذا بعد الجزء علامة ۝ فهو آخر الآية
                    let endsAyah = NSMaxRange(segment.fullRange) > NSMaxRange(segment.textRange)
                    return RecitationViewModel.Part(ayahID: segment.ayahID, firstWord: segment.firstWord,
                                                    words: words, endsAyah: endsAyah)
                }
                if !parts.isEmpty { lines.append(RecitationViewModel.Line(page: page.number, parts: parts)) }
            }
        }
        recitation.start(lines: lines)
    }
    
    /// يقلب الصفحة لمكان الكلمة اللي يقرأها القارئ أو المستخدم
    func followReciter() {
        if recitation.isActive {
            follow(ayahID: recitation.currentAyahID, word: recitation.currentWords?.lowerBound ?? 0)
        } else {
            follow(ayahID: audio.currentAyahID, word: audio.currentWords?.lowerBound ?? 0)
        }
    }
    
    private func follow(ayahID: String?, word: Int) {
        guard let ayahID, let parts = wordPages[ayahID] else { return }
        let page = parts.last { $0.firstWord <= word }?.page ?? parts[0].page
        if currentPage != page { currentPage = page }
    }
    
    /// الكلمات الملونة الحين (من المايك: جزء الآية في السطر الحالي، أو من القارئ)
    var trackedAyahID: String? {
        recitation.isActive ? recitation.currentAyahID : audio.currentAyahID
    }

    var trackedWords: Range<Int>? {
        recitation.isActive ? recitation.currentWords : audio.currentWords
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
            simpleCleanByID = Self.withoutBismillah(Self.parseLines(simpleCleanText))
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
        // Tanzil يحط البسملة داخل أول آية في كل سورة (غير الفاتحة والتوبة)، والمصحف يكتبها سطر لحالها،
        // فنشيلها عشان ما تتكرر أول السورة بالخط المقروء
        simpleByID = Self.withoutBismillah(simple)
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
        var uthmaniWords: [String: [String]] = [:]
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
            let lineNS = text as NSString
            for segment in segments {
                uthmaniWords[segment.ayahID, default: []]
                    .append(contentsOf: MushafLine.wordRanges(in: segment.textRange, of: lineNS).map { lineNS.substring(with: $0) })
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
        uthmaniWordsByID = uthmaniWords
        
        // 🔎 مؤقت: نتأكد إن ملفات النص الإملائي فيها كل الآيات
        for (name, file) in [("quran-simple", simpleByID), ("quran-simple-clean", simpleCleanByID)] {
            let missing = ayahs.map(\.id).filter { file[$0] == nil }
            if !missing.isEmpty {
                print("⚠️ \(name): ناقص \(missing.count) آية، أولها: \(missing.prefix(5))")
            }
        }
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
            // رقم السورة: نتجاهل أي حرف زايد قبله بالغلط (مثل «س1»)
            guard parts.count == 3, let s = Int(String(parts[0].filter(\.isNumber))), let a = Int(parts[1]) else { continue }
            result["\(s):\(a)"] = String(parts[2])
        }
        return result
    }
    
    /// يشيل البسملة من أول آية في كل سورة (غير الفاتحة والتوبة)
    private static func withoutBismillah(_ ayahs: [String: String]) -> [String: String] {
        var result = ayahs
        for (id, text) in ayahs where id.hasSuffix(":1") && id != "1:1" && id != "9:1" {
            result[id] = dropBismillah(text)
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
