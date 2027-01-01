//
//  MushafReflow.swift
//  Bayn
//
//  Created by Fatemah Alsafiah on 29/12/2026.
//
 import SwiftUI

 private struct PageWord {
     let ayahID: String
     /// ترتيب الكلمة داخل الآية (للتظليل مع القارئ)
     let index: Int
     let text: String
     var marker: String
 }

 extension MushafViewModel {

     private var usesOriginalText: Bool { fontStyle == .uthmani && showTashkeel }

     /// سطر من الـ١٥ بالخط والتشكيل المختار، ومعه مواقع الآيات الصحيحة في النص الجديد
     func displayLine(_ line: MushafLine) -> MushafLine {
         guard line.kind == .text, !usesOriginalText else { return line }
         // الخط داخل المفتاح: النص يتغير حسب العلامات اللي يعرفها كل خط
         let key = "\(line.id)|\(fontStyle.rawValue)|\(customFontName)|\(showTashkeel)"
         if let cached = lineCache[key] { return cached }
         let built = makeLine(words(of: line), from: line, centered: line.centered)
         lineCache[key] = built
         return built
     }

     /// البسملة بدون بقية الآية الأولى
     func bismillahText(_ line: MushafLine) -> String {
         // البسملة من الفاتحة (أول آية في باقي السور صارت بدون بسملة في النص الإملائي)
         displayText(for: line.text, ayahID: "1:1")
     }

     /// يعيد لف أسطر الصفحة على العرض المتاح
     func reflow(_ lines: [MushafLine], width: CGFloat, fontSize: CGFloat, wordSpacing: CGFloat) -> [MushafLine] {
         // أول سطر (رقم الصفحة المطبوعة + رقم السطر) يميز الصفحة: الصفحة المطبوعة اللي فيها أكثر من سورة
         // تنقسم لأكثر من صفحة، فرقم الصفحة المطبوعة لحاله ما يكفي
         let key = "\(lines.first?.id ?? "")|\(width)|\(fontSize)|\(wordSpacing)|\(fontStyle.rawValue)|\(customFontName)|\(showTashkeel)"
         if let cached = reflowCache[key] { return cached }
         if reflowCache.count > 30 { reflowCache = [:] }
         let built = reflowLines(lines, width: width, fontSize: fontSize, wordSpacing: wordSpacing)
         reflowCache[key] = built
         return built
     }

     private func reflowLines(_ lines: [MushafLine], width: CGFloat, fontSize: CGFloat, wordSpacing: CGFloat) -> [MushafLine] {
         var result: [MushafLine] = []
         var pending: [PageWord] = []
         var template: MushafLine?

         func wrap() {
             guard let template, !pending.isEmpty else { return }
             // نقيس كل كلمة مرة وحدة ونجمع (أسرع بكثير من قياس السطر كامل مع كل كلمة)
             let space = MushafLayout.naturalWidth(of: " ", fontName: quranFontName, fontSize: fontSize) + wordSpacing
             func wordWidth(_ word: PageWord) -> CGFloat {
                 let text = word.text + (word.marker.isEmpty ? "" : "\u{00A0}" + word.marker)
                 return MushafLayout.naturalWidth(of: text, fontName: quranFontName, fontSize: fontSize)
                     + (word.marker.isEmpty || word.text.isEmpty ? 0 : wordSpacing)
             }
             var current: [PageWord] = []
             var currentWidth: CGFloat = 0
             for word in pending {
                 let w = wordWidth(word)
                 let needed = current.isEmpty ? w : currentWidth + space + w
                 if needed > width * 0.98, !current.isEmpty {
                     result.append(makeLine(current, from: template, centered: true))
                     current = [word]
                     currentWidth = w
                 } else {
                     current.append(word)
                     currentWidth = needed
                 }
             }
             result.append(makeLine(current, from: template, centered: true))
             pending = []
         }

         for line in lines {
             guard line.kind == .text else {
                 wrap()
                 result.append(line)
                 continue
             }
             template = line
             for word in words(of: line) {
                 // علامة آية لحالها تلتصق بآخر كلمة قبلها
                 if word.text.isEmpty, let last = pending.indices.last, pending[last].ayahID == word.ayahID {
                     pending[last].marker = word.marker
                 } else {
                     pending.append(word)
                 }
             }
         }
         wrap()
         return result
     }

     private func words(of line: MushafLine) -> [PageWord] {
         let ns = line.text as NSString
         var result: [PageWord] = []

         for segment in line.segments {
             var strings = MushafLine.wordRanges(in: segment.textRange, of: ns).map { ns.substring(with: $0) }

             if !usesOriginalText {
                 let all = ayahWords(segment.ayahID)
                 if !all.isEmpty {
                     // عدد كلمات النص الإملائي يختلف أحياناً عن العثماني (مثل «يَٰٓأَيُّهَا» و«يا أيها»)،
                     // فنطابقهم كلمة كلمة: كل كلمة عثمانية تاخذ اللي يقابلها بالضبط.
                     // الكلمتين اللي تقابل كلمة وحدة نربطهم بمسافة رفيعة عشان تنحسب كلمة وحدة،
                     // وكذا أرقام الكلمات تبقى نفس العثماني (القارئ والمايك والعين يعتمدون عليها)
                     let map = wordMap(for: segment.ayahID, simpleWords: all,
                                       cacheTag: "\(fontStyle.rawValue)\(showTashkeel)")
                     let uthmani = uthmaniWordsByID[segment.ayahID] ?? []
                     // المسافة الرفيعة اللي يعرفها الخط (فرح مثلاً ما فيه العادية)
                     let joiner = Self.wordJoiner(for: quranFontName)
                     strings = (segment.firstWord..<(segment.firstWord + segment.wordCount)).map { u in
                         if u < map.count, !map[u].isEmpty {
                             return all[map[u]].joined(separator: joiner)
                         }
                         // علامة بدون حروف (مثل ۞) نخليها زي ما هي
                         return u < uthmani.count ? uthmani[u] : ""
                     }
                 }
             }

             for (offset, string) in strings.enumerated() {
                 result.append(PageWord(ayahID: segment.ayahID, index: segment.firstWord + offset,
                                        text: string, marker: ""))
             }

             let markerStart = NSMaxRange(segment.textRange)
             let markerLength = NSMaxRange(segment.fullRange) - markerStart
             guard markerLength > 0 else { continue }
             var marker = ns.substring(with: NSRange(location: markerStart, length: markerLength))
                 .trimmingCharacters(in: .whitespaces)
             guard !marker.isEmpty else { continue }
             if fontStyle == .readable {
                 marker = "(" + marker.replacingOccurrences(of: "\u{06DD}", with: "") + ")"
             }

             if let last = result.indices.last, result[last].ayahID == segment.ayahID {
                 result[last].marker = marker
             } else {
                 result.append(PageWord(ayahID: segment.ayahID, index: segment.firstWord, text: "", marker: marker))
             }
         }
         return result
     }

     private func ayahWords(_ id: String) -> [String] {
         var words = displayText(for: "", ayahID: id).split(whereSeparator: \.isWhitespace).map(String.init)
         // النص الإملائي فيه البسملة داخل الآية الأولى
         if id.hasSuffix(":1"), id != "1:1", words.count > 4,
            Self.normalize(words.prefix(4).joined(separator: " ")) == "بسم الله الرحمن الرحيم" {
             words.removeFirst(4)
         }
         return words
     }

     private func makeLine(_ words: [PageWord], from template: MushafLine, centered: Bool) -> MushafLine {
         var text = ""
         var segments: [MushafLine.Segment] = []
         var i = 0

         while i < words.count {
             let id = words[i].ayahID
             let firstWord = words[i].index
             if !text.isEmpty { text += " " }
             let start = text.utf16.count
             var textEnd = start
             var count = 0

             while i < words.count, words[i].ayahID == id {
                 let word = words[i]
                 if !word.text.isEmpty {
                     if text.utf16.count > start { text += " " }
                     text += word.text
                     textEnd = text.utf16.count
                     count += 1
                 }
                 if !word.marker.isEmpty {
                     if text.utf16.count > start { text += "\u{00A0}" }
                     text += word.marker
                 }
                 i += 1
             }

             segments.append(MushafLine.Segment(
                 ayahID: id,
                 textRange: NSRange(location: start, length: textEnd - start),
                 fullRange: NSRange(location: start, length: text.utf16.count - start),
                 firstWord: firstWord,
                 wordCount: count
             ))
         }

         return MushafLine(page: template.page, number: template.number, kind: .text, sura: template.sura,
                           text: text, centered: centered, segments: segments)
     }
 }
