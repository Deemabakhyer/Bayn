//
//  MushafLineView.swift
//  Bayn
//
//  يرسم سطر وحد من أسطر المصحف: مشدود من اليمين لليسار مثل المطبوع، أو في النص إذا كان قصير
//

import SwiftUI
import UIKit
import CoreText

// MARK: - مقاسات الصفحة

enum MushafLayout {
    static let sidePadding: CGFloat = 16   // يمين ويسار
    static let topArea: CGFloat = 34       // السطر الصغير فوق (اسم السورة والجزء)
    static let bottomArea: CGFloat = 30    // رقم الصفحة تحت

    /// عرض السطر بدون شد
    static func naturalWidth(of text: String, fontName: String, fontSize: CGFloat) -> CGFloat {
        let line = CTLineCreateWithAttributedString(attributed(text, fontName: fontName, fontSize: fontSize,
                                                               color: UIColor.black.cgColor))
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    /// طول السطر بالنسبة لحجم الخط. الحركات اللي فوق وتحت تقدر تطلع شوي برا السطر مثل المصحف المطبوع
    static let lineHeightRatio: CGFloat = 1.55

    /// كم يطلع رسم السطر برا مكانه من فوق وتحت (عشان الحركات ما تنقص)
    static func overdraw(lineHeight: CGFloat) -> CGFloat { lineHeight * 0.35 }

    static func attributed(_ text: String, fontName: String, fontSize: CGFloat, color: CGColor) -> NSAttributedString {
        let font = UIFont(name: fontName, size: fontSize) ?? .systemFont(ofSize: fontSize)
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ])
        fixThinSpaces(in: result, fontName: fontName, fontSize: fontSize)
        return result
    }

    /// المسافة الرفيعة اللي تربط كلمتين («يا موسى»): إذا الخط ما فيه رسمتها، نرسمها بخط الجوال
    /// عشان ما يخرب قياس السطر وشده
    static func fixThinSpaces(in text: NSMutableAttributedString, fontName: String, fontSize: CGFloat) {
        let ns = text.string as NSString
        let thinSpaces: Set<unichar> = [0x2009, 0x202F, 0x2006, 0x2005, 0x200A]
        var system: UIFont?
        for i in 0..<ns.length {
            let unit = ns.character(at: i)
            guard thinSpaces.contains(unit), !MushafViewModel.font(fontName, has: UInt32(unit)) else { continue }
            if system == nil { system = .systemFont(ofSize: fontSize) }
            text.addAttribute(.font, value: system!, range: NSRange(location: i, length: 1))
        }
    }
}

// MARK: - السطر

struct MushafLineView: UIViewRepresentable {

    let line: MushafLine
    let fontName: String
    let fontSize: CGFloat
    /// مسافة إضافية بين الكلمات (من الإعدادات)
    let wordSpacing: CGFloat
    let isDark: Bool
    /// لون النص (في المسطرة بالوضع الداكن يصير غامق على بطاقة فاتحة)
    let textColorName: String
    /// لون الخط من الإعدادات (إذا المستخدم غيره)
    var customTextColor: UIColor? = nil
    /// الحروف الصعبة: كل حرف بلونه
    var letterColors: [Character: UIColor] = [:]
    let hiddenIDs: Set<String>
    let highlightedIDs: Set<String>
    /// الآيات المحفوظة في المرجعيات: يطلع فوق رقمها أيقونة علامة
    let bookmarkedIDs: Set<String>
    /// الكلمة اللي ينطقها القارئ الحين
    let spokenAyahID: String?
    let spokenWords: Range<Int>?
    /// المايك: الكلمات الغلط (أحمر)، والكلمات اللي قرأها (تظهر مع العين). رقم الكلمة داخل الآية
    var wrongWords: [String: Set<Int>] = [:]
    var revealedWords: [String: Set<Int>] = [:]

    /// المسطرة شغالة: السحب لفوق وتحت ينقلها
    let rulerDragEnabled: Bool
    let slotHeight: CGFloat

    var onTap: (_ ayahID: String?) -> Void
    var onLongPress: (_ ayahID: String) -> Void
    /// كم سطر تحرك الإصبع من هذا السطر (موجب لتحت)
    var onRulerDrag: (_ lineOffset: Int) -> Void

    func makeUIView(context: Context) -> LineDrawingView {
        let view = LineDrawingView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.contentMode = .redraw
        return view
    }

    func updateUIView(_ view: LineDrawingView, context: Context) {
        view.line = line
        view.fontName = fontName
        view.fontSize = fontSize
        view.wordSpacing = wordSpacing
        view.textColorName = textColorName
        view.customTextColor = customTextColor
        view.letterColors = letterColors
        view.hiddenIDs = hiddenIDs
        view.highlightedIDs = highlightedIDs
        view.bookmarkedIDs = bookmarkedIDs
        view.spokenAyahID = spokenAyahID
        view.spokenWords = spokenWords
        view.wrongWords = wrongWords
        view.revealedWords = revealedWords
        view.onTap = onTap
        view.onLongPress = onLongPress
        view.rulerDragEnabled = rulerDragEnabled
        view.slotHeight = slotHeight
        view.onRulerDrag = onRulerDrag
        view.setNeedsDisplay()
    }
}

final class LineDrawingView: UIView, UIGestureRecognizerDelegate {

    var line: MushafLine?
    var fontName = ""
    var fontSize: CGFloat = 20
    var wordSpacing: CGFloat = 0
    var textColorName = "Font"
    var customTextColor: UIColor?
    var letterColors: [Character: UIColor] = [:]
    var hiddenIDs: Set<String> = []
    var highlightedIDs: Set<String> = []
    var bookmarkedIDs: Set<String> = []
    var spokenAyahID: String?
    var spokenWords: Range<Int>?
    var wrongWords: [String: Set<Int>] = [:]
    var revealedWords: [String: Set<Int>] = [:]
    var onTap: ((String?) -> Void)?
    var onLongPress: ((String) -> Void)?
    var rulerDragEnabled = false
    var slotHeight: CGFloat = 40
    var onRulerDrag: ((Int) -> Void)?

    private var drawnLine: CTLine?
    private var originX: CGFloat = 0
    /// المسطرة: ضغطة أطول شوي وبعدها سحب (عشان التطبيق يفرق بين تمرير الصفحة وتحريك المسطرة)
    private let rulerPress = UILongPressGestureRecognizer()
    /// أشرطة التمرير اللي وقفناها وهو يسحب المسطرة
    private var pausedScrollViews: [UIScrollView] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.4
        rulerPress.addTarget(self, action: #selector(handleRulerPress(_:)))
        rulerPress.minimumPressDuration = 0.25
        rulerPress.allowableMovement = 12
        rulerPress.delegate = self
        addGestureRecognizer(rulerPress)
        // مع المسطرة: الضغطة الطويلة تحرك المسطرة بدل ما تحدد الآية
        longPress.require(toFail: rulerPress)
        addGestureRecognizer(longPress)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: الرسم

    override func draw(_ rect: CGRect) {
        guard let line, let context = UIGraphicsGetCurrentContext() else { return }
        let traits = traitCollection
        let textColor = customTextColor ?? (UIColor(named: textColorName) ?? .label).resolvedColor(with: traits)
        let accent = (UIColor(named: "Accent") ?? .systemPurple).resolvedColor(with: traits)
        let secondary = (UIColor(named: "Secondary") ?? .systemGray5).resolvedColor(with: traits)
        let highlight = (UIColor(named: "Highlight") ?? .systemPurple).resolvedColor(with: traits)

        // النص (والآيات المخفية بلون شفاف)
        let text = NSMutableAttributedString(attributedString:
            MushafLayout.attributed(line.text, fontName: fontName, fontSize: fontSize, color: textColor.cgColor))
        let ns = line.text as NSString
        let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
        // الحروف الصعبة: الحرف وحركاته بلونه (قبل العين والمايك، عشان هم يغطون عليه)
        if !letterColors.isEmpty {
            var i = 0
            while i < ns.length {
                let unit = ns.character(at: i)
                if let scalar = Unicode.Scalar(unit),
                   let color = letterColors[ReadingColors.baseLetter(of: Character(scalar))] {
                    var end = i + 1
                    while end < ns.length, Self.isMark(ns.character(at: end)) { end += 1 }
                    text.addAttribute(colorKey, value: color.cgColor, range: NSRange(location: i, length: end - i))
                    i = end
                } else {
                    i += 1
                }
            }
        }
        for segment in line.segments {
            let wrong = wrongWords[segment.ayahID] ?? []
            let revealed = revealedWords[segment.ayahID] ?? []
            let hidden = hiddenIDs.contains(segment.ayahID)
            guard hidden || !wrong.isEmpty else { continue }
            for (offset, range) in MushafLine.wordRanges(in: segment.textRange, of: ns).enumerated() {
                let word = segment.firstWord + offset
                if hidden && !revealed.contains(word) {
                    // مخفية بالعين وما قرأها للحين (المايك)
                    text.addAttribute(colorKey, value: UIColor.clear.cgColor, range: range)
                } else if wrong.contains(word) {
                    // قرأها غلط (المايك)
                    text.addAttribute(colorKey, value: UIColor.systemRed.cgColor, range: range)
                }
            }
        }
        // علامة الآية المحفوظة تختفي، ومكانها علامة مفرّغة وسطها رقم الآية (تنرسم تحت)
        for segment in line.segments where bookmarkedIDs.contains(segment.ayahID) {
            let range = Self.markerRange(of: segment)
            if range.length > 0 {
                text.addAttribute(colorKey, value: UIColor.clear.cgColor, range: range)
            }
        }

        if wordSpacing > 0 {
            for (i, unit) in line.text.utf16.enumerated() where unit == 0x20 || unit == 0xA0 {
                text.addAttribute(.kern, value: wordSpacing, range: NSRange(location: i, length: 1))
            }
        }

        var ctLine = CTLineCreateWithAttributedString(text)

        // السطر الأطول من العرض: يصغر خطه شوي لحاله عشان يدخل
        let natural = CGFloat(CTLineGetTypographicBounds(ctLine, nil, nil, nil))
        if natural > bounds.width, bounds.width > 0 {
            let smaller = fontSize * bounds.width / natural * 0.995
            text.addAttribute(.font, value: UIFont(name: fontName, size: smaller) ?? .systemFont(ofSize: smaller),
                              range: NSRange(location: 0, length: text.length))
            MushafLayout.fixThinSpaces(in: text, fontName: fontName, fontSize: smaller)
            ctLine = CTLineCreateWithAttributedString(text)
        }

        if !line.centered, let justified = CTLineCreateJustifiedLine(ctLine, 1.0, Double(bounds.width)) {
            ctLine = justified
        }
        drawnLine = ctLine

        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, nil))
        originX = line.centered ? (bounds.width - width) / 2 : 0
        let baseline = (bounds.height + ascent - descent) / 2

        // خلفية الآية المحددة أو اللي عليها علامة
        for segment in line.segments where highlightedIDs.contains(segment.ayahID) && !hiddenIDs.contains(segment.ayahID) {
            let r = segmentRect(for: segment.fullRange, in: ctLine, baseline: baseline, ascent: ascent, descent: descent)
            accent.withAlphaComponent(0.2).setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 6).fill()
        }

        // الكلمة اللي ينطقها القارئ (أو اللي يقرأها المستخدم بالمايك)
        if let id = spokenAyahID, let words = spokenWords,
           !hiddenIDs.contains(id) || words.allSatisfy({ revealedWords[id]?.contains($0) == true }) {
            for segment in line.segments where segment.ayahID == id {
                let from = max(words.lowerBound, segment.firstWord) - segment.firstWord
                let to = min(words.upperBound, segment.firstWord + segment.wordCount) - segment.firstWord
                guard from < to else { continue }
                let ranges = MushafLine.wordRanges(in: segment.textRange, of: ns)
                guard to <= ranges.count else { continue }
                let start = ranges[from].location
                let range = NSRange(location: start, length: NSMaxRange(ranges[to - 1]) - start)
                let r = segmentRect(for: range, in: ctLine, baseline: baseline, ascent: ascent, descent: descent)
                highlight.withAlphaComponent(0.35).setFill()
                UIBezierPath(roundedRect: r, cornerRadius: 8).fill()
            }
        }

        // غطاء العين: لكل آية غطاء لحالها، والعلامة ۝ تبقى ظاهرة.
        // مع المايك: الكلمات اللي قرأها تنكشف، والغطاء يبقى على الباقي
        for segment in line.segments where hiddenIDs.contains(segment.ayahID) && segment.textRange.length > 0 {
            let revealed = revealedWords[segment.ayahID] ?? []
            var runs: [NSRange] = []
            var current: NSRange?
            for (offset, range) in MushafLine.wordRanges(in: segment.textRange, of: ns).enumerated() {
                if revealed.contains(segment.firstWord + offset) {
                    if let c = current { runs.append(c); current = nil }
                } else if let c = current {
                    current = NSRange(location: c.location, length: NSMaxRange(range) - c.location)
                } else {
                    current = range
                }
            }
            if let c = current { runs.append(c) }
            for run in runs {
                let r = segmentRect(for: run, in: ctLine, baseline: baseline, ascent: ascent, descent: descent)
                    .insetBy(dx: 2, dy: 2)
                secondary.setFill()
                UIBezierPath(roundedRect: r, cornerRadius: min(12, r.height / 2)).fill()
            }
        }

        // رسم السطر
        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        context.textPosition = CGPoint(x: originX, y: bounds.height - baseline)
        CTLineDraw(ctLine, context)
        context.restoreGState()

        // علامة المرجعية: علامة مليانة مكان رقم الآية (بدون رقم).
        // تنرسم داخل مكان الرقم نفسه، فالأسطر تبقى مرتبة وما تتحرك
        for segment in line.segments where bookmarkedIDs.contains(segment.ayahID) {
            let range = Self.markerRange(of: segment)
            guard range.length > 0 else { continue }   // رقم الآية مو في هذا السطر
            let marker = segmentRect(for: range, in: ctLine, baseline: baseline, ascent: ascent, descent: descent)
            let height = min(marker.height, marker.width * 1.5) * 0.72
            let config = UIImage.SymbolConfiguration(pointSize: height * 0.78, weight: .regular)
            guard let icon = UIImage(systemName: "bookmark.fill", withConfiguration: config)?
                .withTintColor(accent, renderingMode: .alwaysOriginal) else { continue }
            let iconRect = CGRect(x: marker.midX - icon.size.width / 2,
                                  y: marker.midY - icon.size.height / 2,
                                  width: icon.size.width, height: icon.size.height)
            icon.draw(in: iconRect)
        }
    }

    /// الحركات والعلامات اللي تنرسم فوق أو تحت الحرف
    private static func isMark(_ unit: unichar) -> Bool {
        (0x064B...0x065F).contains(unit) || unit == 0x0670 || (0x06D6...0x06ED).contains(unit)
            || (0x08D3...0x08FF).contains(unit)
    }

    /// مكان رقم الآية (علامة النهاية) داخل السطر: اللي بعد نص الآية لين آخرها
    private static func markerRange(of segment: MushafLine.Segment) -> NSRange {
        let start = NSMaxRange(segment.textRange)
        return NSRange(location: start, length: max(0, NSMaxRange(segment.fullRange) - start))
    }

    /// مكان جزء من النص في السطر
    private func segmentRect(for range: NSRange, in ctLine: CTLine, baseline: CGFloat,
                      ascent: CGFloat, descent: CGFloat) -> CGRect {
        let a = CTLineGetOffsetForStringIndex(ctLine, range.location, nil)
        let b = CTLineGetOffsetForStringIndex(ctLine, NSMaxRange(range), nil)
        let minX = originX + min(a, b)
        let maxX = originX + max(a, b)
        return CGRect(x: minX - 3, y: baseline - ascent * 0.8, width: maxX - minX + 6,
                      height: ascent * 0.8 + descent * 1.2)
    }

    // MARK: الضغط

    private func ayahID(at point: CGPoint) -> String? {
        guard let line, let drawnLine else { return nil }
        let index = CTLineGetStringIndexForPosition(drawnLine, CGPoint(x: point.x - originX, y: 0))
        return line.segments.first { NSLocationInRange(index, $0.fullRange) }?.ayahID
            ?? line.segments.first { index == NSMaxRange($0.fullRange) }?.ayahID
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        onTap?(ayahID(at: gesture.location(in: self)))
    }

    @objc private func handleRulerPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            // نوقف تمرير الصفحة وتقليبها لين يشيل إصبعه
            pausedScrollViews = []
            var view = superview
            while let current = view {
                if let scroll = current as? UIScrollView, scroll.isScrollEnabled {
                    scroll.isScrollEnabled = false
                    pausedScrollViews.append(scroll)
                }
                view = current.superview
            }
            moveRuler(with: gesture)
        case .changed:
            moveRuler(with: gesture)
        default:
            pausedScrollViews.forEach { $0.isScrollEnabled = true }
            pausedScrollViews = []
        }
    }

    private func moveRuler(with gesture: UIGestureRecognizer) {
        guard slotHeight > 0 else { return }
        let overdraw = (bounds.height - slotHeight) / 2
        let y = gesture.location(in: self).y - overdraw
        onRulerDrag?(Int(floor(y / slotHeight)))
    }

    /// سحب المسطرة يبدأ بس إذا المسطرة شغالة
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === rulerPress else { return true }
        return rulerDragEnabled
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let id = ayahID(at: gesture.location(in: self)) else { return }
        onLongPress?(id)
    }
}
