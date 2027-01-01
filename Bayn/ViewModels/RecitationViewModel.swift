//
//  RecitationViewModel.swift
//  Bayn
//
//  المايك: يسمع قراءة المستخدم بموديل ترتيل (WhisperKit) ويتابعه سطر بسطر.
//  - السطر اللي يقرأه الحين: يتلون جزء الآية اللي يقرأها في هذا السطر بلون Highlight
//  - لما يخلص السطر: يحكم عليه، والكلمات الغلط (بدال كلمة ثانية، ناقصة، أو حركتها غلط)
//    تتلون أحمر وهو يقرأ السطر اللي بعده
//  - آخر سطر: يتحكم عليه لما يسكت ثانية ونص
//  - إذا رجع وصحح كلمة في نفس السطر: ما تتلون أحمر
//  - إذا رجع لسطر قبل في نفس الصفحة (قال ٣ كلمات ورا بعض منه): يرجع معه ويحكم عليه من جديد
//  - مع العين: السطر يظهر أول ما يقول آخر كلمة فيه
//  - التلوين ينتقل للسطر الجديد أول ما يقول آخر كلمة في السطر الحالي
//  - حركة آخر حرف في الكلمة اللي يوقف عليها (آخر الآية أو علامة وقف) ما نحكم عليها
//  - الحروف المقطعة (الٓمٓ، يسٓ...): الموديل يكتبها بأشكال كثيرة، فنقبل أي شي ينقال مكانها،
//    وتطلع حمراء بس إذا نطّها
//  - الصوت ما ينقص إلا وهو ساكت (عشان ما تنقص كلمة من نصها)
//

import Foundation
import AVFoundation
import Observation
import UIKit
import WhisperKit

@MainActor
@Observable
final class RecitationViewModel {

    enum State { case idle, loading, listening }

    /// جزء من آية في سطر من أسطر المصحف
    struct Part {
        let ayahID: String
        /// رقم أول كلمة من الجزء داخل الآية (يبدأ من صفر)
        let firstWord: Int
        let words: [String]
        /// الجزء هذا آخر الآية (بعده علامة ۝)
        let endsAyah: Bool
    }

    /// سطر من أسطر المصحف
    struct Line {
        let page: Int
        let parts: [Part]
    }

    // MARK: - اللي تشوفه الشاشة
    private(set) var state: State = .idle
    /// جزء الآية اللي يقرأه الحين في السطر الحالي
    private(set) var currentAyahID: String?
    private(set) var currentWords: Range<Int>?
    /// الكلمات الغلط لكل آية (رقم الكلمة داخل الآية)
    private(set) var wrongWords: [String: Set<Int>] = [:]
    /// كلمات الأسطر اللي خلصها (تظهر مع العين)
    private(set) var revealedWords: [String: Set<Int>] = [:]

    var isActive: Bool { state != .idle }

    /// عشان الصفحة تعرف إن الجزء تغير (وتقلب إذا لزم)
    var currentWordKey: String? {
        guard let currentAyahID, let currentWords else { return nil }
        return "\(currentAyahID)#\(currentWords.lowerBound)"
    }

    // MARK: - داخلي
    private struct Expected {
        let ayahID: String
        let wordIndex: Int
        let key: WordKey
        /// يقدر يوقف عليها (آخر الآية أو عليها علامة وقف): ما نحكم على حركة آخر حرف
        let canStop: Bool
        let text: String   // 🔎 مؤقت: للطباعة
    }

    private struct LineSpan {
        let page: Int
        let start: Int
        let end: Int   // بعد آخر كلمة
        let parts: [(ayahID: String, range: Range<Int>, start: Int, end: Int)]
    }

    @ObservationIgnored private var kit: WhisperKit?
    /// تحميل الموديل: مرة وحدة بس، حتى لو ضغط المايك أكثر من مرة وهو يحمّل
    /// (قبل كان ينبني موديلين مع بعض ويطيح التطبيق من الذاكرة)
    @ObservationIgnored private var loadTask: Task<WhisperKit, Error>?
    @ObservationIgnored private var memoryObserver: NSObjectProtocol?

    init() {
        // إذا الجهاز قرب تخلص ذاكرته: نوقف المايك ونفك الموديل بدل ما ينقفل التطبيق
        memoryObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                print("⚠️ الذاكرة قربت تخلص: وقفنا المايك")
                self.stop()
                self.kit = nil
                self.loadTask = nil
            }
        }
    }
    @ObservationIgnored private var loopTask: Task<Void, Never>?
    @ObservationIgnored private var expected: [Expected] = []
    @ObservationIgnored private var lines: [LineSpan] = []
    /// الأسطر اللي لسه ما حطيناها (نضيفها لما يقرب يخلص)
    @ObservationIgnored private var upcoming: ArraySlice<Line> = []

    /// السطر اللي يقرأه الحين
    @ObservationIgnored private var currentLine = 0
    /// من وين يبدأ الصوت اللي نعطيه للموديل
    @ObservationIgnored private var clipStart = 0
    /// أول كلمة من المصحف ممكن تكون في أول الصوت (نطابق منها)
    @ObservationIgnored private var clipAlignFrom = 0
    /// أول سطر موجود في الصوت
    @ObservationIgnored private var clipFirstLine = 0
    /// أبعد كلمة وصل لها في السطر الحالي
    @ObservationIgnored private var bestLast: Int?
    @ObservationIgnored private var lastProgress = ContinuousClock.now
    /// وين كان الصوت لما تقدم آخر مرة
    @ObservationIgnored private var lastProgressSample = 0
    @ObservationIgnored private var judgedWrong: Set<Int> = []
    /// كل الكلمات قبل هذا خلصها (تظهر مع العين، حتى لو رجع يعيد)
    @ObservationIgnored private var revealedUpTo = 0

    private static let sampleRate = 16_000
    /// كل كم تقريباً نحدث التتبع
    private static let interval: Duration = .milliseconds(400)
    /// سكوت بعد آخر كلمة في السطر = خلّص
    private static let endOfLineSilence: Duration = .milliseconds(1500)
    /// الموديل ما يقبل أطول من ٣٠ ثانية
    private static let hardLimitSeconds = 28
    /// كم كلمة ورا بعض لازم يقولها من سطر قبل عشان نرجع له
    private static let backWords = 3

    // MARK: - التحكم

    /// `lines` = أسطر المصحف بالترتيب من الآية اللي يبدأ منها
    func start(lines newLines: [Line]) {
        stop()
        guard !newLines.isEmpty else { return }
        state = .loading
        upcoming = ArraySlice(newLines)
        appendLines(count: 40)

        loopTask = Task { [weak self] in
            guard let self else { return }
            guard await AVAudioApplication.requestRecordPermission() else {
                print("⚠️ المستخدم ما سمح بالمايك")
                self.stop()
                return
            }
            // بدون مايك (مثل بعض أجهزة المحاكي) تشغيل التسجيل يطيّح التطبيق
            guard AVAudioSession.sharedInstance().isInputAvailable else {
                print("⚠️ ما فيه مايك متاح")
                self.stop()
                return
            }
            do {
                let kit = try await self.loadModel()
                guard !Task.isCancelled else { return }
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
                try session.setActive(true)
                guard !Task.isCancelled else { return }
                try kit.audioProcessor.startRecordingLive(inputDeviceID: nil, callback: nil)
                self.clipStart = kit.audioProcessor.audioSamples.count
                self.lastProgressSample = self.clipStart
                self.lastProgress = .now
                self.state = .listening
                self.publish()   // التلوين يطلع لما يبدأ يسمع
                await self.listenLoop(kit)
            } catch {
                print("⚠️ المايك ما اشتغل: \(error)")
                self.stop()
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
        if state == .listening {
            kit?.audioProcessor.stopRecording()
            // نرجع الصوت للتشغيل العادي عشان القارئ يشتغل بعد المايك
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        }
        state = .idle
        currentAyahID = nil
        currentWords = nil
        wrongWords = [:]
        revealedWords = [:]
        expected = []
        lines = []
        upcoming = []
        currentLine = 0
        clipStart = 0
        clipAlignFrom = 0
        clipFirstLine = 0
        bestLast = nil
        lastProgressSample = 0
        judgedWrong = []
        revealedUpTo = 0
    }

    // MARK: - الموديل

    /// يحمّل موديل ترتيل اللي داخل التطبيق (مرة وحدة)
    private func loadModel() async throws -> WhisperKit {
        if let kit { return kit }
        if let loadTask { return try await loadTask.value }
        let task = Task { try await Self.makeKit() }
        loadTask = task
        do {
            let loaded = try await task.value
            kit = loaded
            return loaded
        } catch {
            loadTask = nil
            throw error
        }
    }

    private static func makeKit() async throws -> WhisperKit {
        guard let folder = Self.modelFolder() else {
            throw NSError(domain: "Bayn", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "ما لقيت ملفات الموديل داخل التطبيق"])
        }
        let config = WhisperKitConfig(
            modelFolder: folder.path,
            tokenizerFolder: folder,
            verbose: false,
            prewarm: true,
            load: true,
            download: false
        )
        return try await WhisperKit(config)
    }

    /// مكان الموديل داخل التطبيق: المجلد اللي فيه AudioEncoder.mlmodelc
    private static func modelFolder() -> URL? {
        if let url = Bundle.main.url(forResource: "AudioEncoder", withExtension: "mlmodelc") {
            return url.deletingLastPathComponent()
        }
        guard let root = Bundle.main.resourceURL,
              let items = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return nil }
        for case let url as URL in items where url.lastPathComponent == "AudioEncoder.mlmodelc" {
            return url.deletingLastPathComponent()
        }
        return nil
    }

    private var decodeOptions: DecodingOptions {
        DecodingOptions(
            verbose: false,
            task: .transcribe,
            language: "ar",
            temperature: 0,
            usePrefillPrompt: true,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )
    }

    private func transcribe(_ kit: WhisperKit, _ samples: ArraySlice<Float>) async -> [WordKey]? {
        guard let results = try? await kit.transcribe(audioArray: Array(samples), decodeOptions: decodeOptions) else {
            return nil
        }
        return results.map(\.text).joined(separator: " ")
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter(Self.hasArabicLetter)
            .map(WordKey.init)
    }

    // MARK: - 🔎 طباعة مؤقتة للتجربة (بنشيلها بعدين)

    private func debugTick(clipSeconds: Double, took: Duration, heard: [WordKey], result: AlignResult) {
        guard currentLine < lines.count else { return }
        let line = lines[currentLine]
        let ms = took.components.seconds * 1000 + took.components.attoseconds / 1_000_000_000_000_000
        let expectedText = expected[line.start..<line.end].map(\.text).joined(separator: " ")
        let reached = result.last.map { "\(expected[$0].text) (سطر \(lineIndex(of: $0) + 1))" } ?? "ولا كلمة"
        let wrong = result.wrong.sorted().map { expected[$0].text }.joined(separator: " ، ")
        print("""
        🎙 سطر \(currentLine + 1) | الصوت \(String(format: "%.1f", clipSeconds)) ث | الموديل أخذ \(ms) مللي ث
           سمع: \(heard.map(\.raw).joined(separator: " "))
           المتوقع: \(expectedText)
           وصل لـ: \(reached) | غلط للحين: \(wrong.isEmpty ? "ولا شي" : wrong)
        """)
    }

    // MARK: - السماع

    private func listenLoop(_ kit: WhisperKit) async {
        while !Task.isCancelled, state == .listening {
            try? await Task.sleep(for: Self.interval)
            guard !Task.isCancelled, state == .listening, currentLine < lines.count else { return }

            let samples = kit.audioProcessor.audioSamples
            let end = samples.count
            let start = max(min(clipStart, end), end - Self.sampleRate * Self.hardLimitSeconds)
            guard end - start > Self.sampleRate / 2 else { continue }
            let began = ContinuousClock.now   // 🔎 مؤقت
            guard let heard = await transcribe(kit, samples[start..<end]),
                  !Task.isCancelled, state == .listening else { continue }
            let took = ContinuousClock.now - began   // 🔎 مؤقت

            // نطابق الصوت مع كلمات المصحف من أول الصوت لين بعد السطر الحالي بسطرين (لقدام بس)
            let limit = lines[min(currentLine + 2, lines.count - 1)].end
            let result = align(heard, from: clipAlignFrom, to: limit)
            debugTick(clipSeconds: Double(end - start) / Double(Self.sampleRate),
                      took: took, heard: heard, result: result)   // 🔎 مؤقت

            // رجع يعيد سطر قبل؟
            if goBackIfRereading(heard: heard, result: result, samples: samples, clipFrom: start, end: end) {
                publish()
                continue
            }

            if let last = result.last, last > (bestLast ?? -1) {
                bestLast = last
                lastProgress = .now
                lastProgressSample = end
            }

            // قال آخر كلمة في السطر: يظهر مع العين على طول (الأحمر يجي بعد ما يتحكم عليه)
            let line = lines[currentLine]
            if (bestLast ?? -1) >= line.end - 1 {
                revealedUpTo = max(revealedUpTo, line.end)
            }

            // خلص السطر؟ قال أول كلمة من اللي بعده، أو وصل آخر كلمة وسكت
            let passed = (result.last ?? -1) >= line.end
            let silent = (bestLast ?? -1) >= line.end - 1
                && ContinuousClock.now - lastProgress > Self.endOfLineSilence
            if passed || silent {
                let next = passed ? lineIndex(of: result.last!) : currentLine + 1
                finishLines(upTo: next, result: result)
            }

            cutIfPossible(result: result, heardCount: heard.count, samples: samples, clipFrom: start, end: end)

            publish()
            if currentLine > lines.count - 10 { appendLines(count: 20) }
        }
    }

    /// يحكم على الأسطر اللي خلصها (من السطر الحالي لين قبل `next`) وينتقل لـ `next`
    private func finishLines(upTo next: Int, result: AlignResult) {
        let next = min(max(next, currentLine + 1), lines.count)
        let judgedEnd = lines[next - 1].end
        // الكلمات اللي قرأها هالمرة: حكمها الجديد يحل محل القديم (لو كان راجع يعيد)
        let inRange = { (i: Int) in i >= self.lines[self.currentLine].start && i < judgedEnd }
        let readFrom = (result.heardAt.keys.filter(inRange) + result.wrong.filter(inRange)).min()
            ?? lines[currentLine].start
        judgedWrong = judgedWrong.filter { $0 < readFrom || $0 >= judgedEnd }
        for index in result.wrong where index >= readFrom && index < judgedEnd {
            judgedWrong.insert(index)
        }
        // 🔎 مؤقت
        let newWrong = judgedWrong.filter { $0 >= readFrom && $0 < judgedEnd }.sorted()
        print("✅ خلص السطر \(currentLine + 1)\(next - currentLine > 1 ? " لين \(next)" : "")"
              + " | الأحمر: \(newWrong.isEmpty ? "ولا شي" : newWrong.map { expected[$0].text }.joined(separator: " ، "))")

        currentLine = next
        revealedUpTo = max(revealedUpTo, judgedEnd)
        bestLast = nil
        lastProgress = .now
    }

    /// إذا قال ٣ كلمات ورا بعض من سطر قبل في نفس الصفحة: نرجع له ونحكم عليه من جديد
    private func goBackIfRereading(heard: [WordKey], result: AlignResult,
                                   samples: ContiguousArray<Float>, clipFrom: Int, end: Int) -> Bool {
        guard currentLine < lines.count else { return false }
        // الكلام اللي بعد آخر كلمة تطابقت بس (الكلام اللي قبلها هو قراءته العادية)
        let after = (result.heardAt.values.max() ?? -1) + 1
        guard heard.count - after >= Self.backWords else { return false }
        let page = lines[currentLine].page
        let firstLine = lines[..<currentLine].lastIndex { $0.page != page }.map { $0 + 1 } ?? 0
        guard firstLine < currentLine else { return false }
        let from = lines[firstLine].start
        let to = lines[currentLine].start

        for k in after...(heard.count - Self.backWords) {
            guard let idx = (from..<to).first(where: { idx in
                idx + Self.backWords <= expected.count
                    && (0..<Self.backWords).allSatisfy { heard[k + $0].sameWord(as: expected[idx + $0].key) }
            }) else { continue }

            let target = lineIndex(of: idx)
            print("↩️ رجع يعيد من السطر \(target + 1)")   // 🔎 مؤقت
            currentLine = target
            // الصوت الجديد يبدأ من السكتة اللي قبل ما بدأ يعيد (تقريباً)
            let estimate = clipFrom + (end - clipFrom) * k / max(heard.count, 1)
            let cut = Self.pause(in: samples, clipFrom: clipFrom, from: estimate - Self.sampleRate * 3 / 2,
                                 to: estimate + Self.sampleRate / 5)
                ?? Self.quietestPoint(in: samples, from: max(clipFrom, estimate - Self.sampleRate * 8 / 10),
                                      to: min(end, estimate + Self.sampleRate / 5))
                ?? estimate
            clipStart = max(clipStart, cut)
            clipAlignFrom = max(lines[target].start, idx - 3)
            clipFirstLine = target
            bestLast = nil
            lastProgress = .now
            lastProgressSample = end
            return true
        }
        return false
    }

    /// يقص الصوت اللي قبل السطر الحالي، بس في سكتة (ما يقص من نص كلمة)
    private func cutIfPossible(result: AlignResult, heardCount: Int,
                               samples: ContiguousArray<Float>, clipFrom: Int, end: Int) {
        guard currentLine < lines.count else { return }
        let lineStart = lines[currentLine].start
        guard currentLine > clipFirstLine else { return }

        var cut: Int?
        var atPause = true
        if let k = result.heardAt.filter({ $0.key >= lineStart }).min(by: { $0.key < $1.key })?.value,
           heardCount > 0 {
            // بدأ السطر الجديد: نقدّر وين بدأت أول كلمة منه، وندور على سكتة قبلها
            let estimate = clipFrom + (end - clipFrom) * k / heardCount
            cut = Self.pause(in: samples, clipFrom: clipFrom, from: estimate - Self.sampleRate * 3 / 2,
                             to: estimate + Self.sampleRate / 5)
            if cut == nil {
                // ما وقف بين السطرين: نقص من أقصر سكتة بين كلمتين، عشان يبقى الصوت قصير والموديل سريع
                atPause = false
                cut = Self.quietestPoint(in: samples, from: max(clipFrom, estimate - Self.sampleRate * 8 / 10),
                                         to: min(end - Self.sampleRate / 2, estimate + Self.sampleRate / 5))
            }
        } else {
            // خلص السطر وسكت: نقص في نص **أول** سكتة بعد آخر كلمة قالها
            // (لو بدأ يقرأ اللي بعده، ما نقص كلامه الجديد)
            cut = Self.pause(in: samples, clipFrom: clipFrom,
                             from: lastProgressSample - Self.sampleRate / 2, to: end, earliest: true)
        }
        guard let cut, cut > clipStart else { return }
        print("✂️ قص الصوت قبل السطر \(currentLine + 1)")   // 🔎 مؤقت
        clipStart = cut
        // نطابق من أول السطر الجديد. لو قصينا بين كلمتين (مو في سكتة) ممكن يبقى في أول الصوت
        // طرف كلمة وحدة من السطر اللي قبل، فنرجع كلمة وحدة بس.
        // (قبل كنا نرجع ٣ كلمات، فإذا تكررت كلمات مثل «الرحمن الرحيم» تطابقت مع السطر الغلط)
        clipAlignFrom = max(0, atPause ? lineStart : lineStart - 1)
        clipFirstLine = currentLine
    }

    // MARK: - السكتات

    /// أقرب سكتة (٢٠٠ مللي ثانية على الأقل) لآخر المدى بين `from` و`to`، ويرجع نصها.
    /// السكتة = صوت أهدى بكثير من الكلام اللي في الصوت كله
    private static func pause(in samples: ContiguousArray<Float>, clipFrom: Int, from: Int, to: Int,
                              earliest: Bool = false) -> Int? {
        let frame = sampleRate / 20   // ٥٠ مللي ثانية
        let from = max(from, clipFrom, 0)
        let to = min(to, samples.count)
        guard to - from >= frame * 4, samples.count - clipFrom >= frame * 4 else { return nil }

        func level(_ at: Int) -> Float {
            var sum: Float = 0
            for i in at..<(at + frame) { sum += abs(samples[i]) }
            return sum / Float(frame)
        }
        // مستوى الكلام: أعلى ٢٠٪ في الصوت كله
        var levels: [Float] = []
        var at = clipFrom
        while at + frame <= samples.count {
            levels.append(level(at))
            at += frame
        }
        levels.sort()
        let speech = levels[Int(Double(levels.count - 1) * 0.8)]
        let threshold = speech * 0.15

        if earliest {
            // نمشي من أول المدى لآخره: أول ٤ أجزاء هادية ورا بعض
            var runStart: Int?
            var count = 0
            at = from
            while at + frame <= to {
                if level(at) < threshold {
                    if runStart == nil { runStart = at }
                    count += 1
                } else {
                    if count >= 4, let runStart { return (runStart + at) / 2 }
                    runStart = nil
                    count = 0
                }
                at += frame
            }
            if count >= 4, let runStart { return (runStart + at) / 2 }
            return nil
        }

        // نمشي من آخر المدى لأوله وندور على ٤ أجزاء هادية ورا بعض
        var runEnd: Int?
        var count = 0
        at = to - frame
        while at >= from {
            if level(at) < threshold {
                if runEnd == nil { runEnd = at + frame }
                count += 1
            } else {
                if count >= 4, let runEnd { return (at + frame + runEnd) / 2 }
                runEnd = nil
                count = 0
            }
            at -= frame
        }
        if count >= 4, let runEnd { return (max(at + frame, from) + runEnd) / 2 }
        return nil
    }

    /// أهدى لحظة (أقل صوت) بين `from` و`to`
    private static func quietestPoint(in samples: ContiguousArray<Float>, from: Int, to: Int) -> Int? {
        let frame = sampleRate / 10       // ١٠٠ مللي ثانية
        let step = sampleRate / 50        // نتحرك ٢٠ مللي ثانية
        guard from >= 0, to <= samples.count, to - from > frame else { return nil }
        var best: (at: Int, level: Float)?
        var at = from
        while at + frame <= to {
            var sum: Float = 0
            for i in at..<(at + frame) { sum += abs(samples[i]) }
            if best == nil || sum < best!.level { best = (at + frame / 2, sum) }
            at += step
        }
        return best?.at
    }

    private func lineIndex(of word: Int) -> Int {
        lines.firstIndex { word < $0.end } ?? lines.count
    }

    // MARK: - المقارنة

    private struct AlignResult {
        var wrong: Set<Int> = []
        var last: Int?
        /// كل كلمة من المصحف تطابقت: رقمها في الكلام اللي سمعه
        var heardAt: [Int: Int] = [:]
    }

    /// يمشي على الكلمات اللي سمعها ويطابقها مع كلمات المصحف (لقدام بس)
    private func align(_ heard: [WordKey], from start: Int, to limit: Int) -> AlignResult {
        var r = AlignResult()
        var i = start
        /// قال شي مكان الحروف المقطعة اللي عند `i`
        var saidMuqattaa = false

        for (k, h) in heard.enumerated() {
            // ٠. الحروف المقطعة: أي شي ينقال مكانها نقبله، لين يقول الكلمة اللي بعدها
            if i < limit, expected[i].key.isMuqattaa {
                let nextMatches = (i + 1..<min(i + 3, limit)).contains { h.sameWord(as: expected[$0].key) }
                if !nextMatches {
                    saidMuqattaa = true
                    r.last = i
                    r.heardAt[i] = k
                    continue
                }
                if !saidMuqattaa { r.wrong.insert(i) }   // نطّها
                i += 1
                saidMuqattaa = false
            }

            // ١. الكلمة الجاية (أو اللي بعدها بكلمة أو كلمتين: يعني نطّ كلمات)
            if let j = (i..<min(i + 3, limit)).first(where: { h.sameWord(as: expected[$0].key) }) {
                for skipped in i..<j where !expected[skipped].key.letters.isEmpty {
                    r.wrong.insert(skipped)   // الكلمات اللي نطّها = ناقصة
                }
                if h.sameVowels(as: expected[j].key, atStop: expected[j].canStop) { r.wrong.remove(j) } else { r.wrong.insert(j) }
                r.last = j
                r.heardAt[j] = k
                i = j + 1
                continue
            }

            // ١ب. الموديل كتب كلمتين كلمة وحدة (مثل «مِن قَبۡلِكَ» ← «مَقَبْلِكَ» لأن النون مخفية)
            if i + 1 < limit, h.sameWord(asJoined: expected[i].key, expected[i + 1].key) {
                r.wrong.remove(i)
                r.wrong.remove(i + 1)
                r.last = i + 1
                r.heardAt[i] = k
                r.heardAt[i + 1] = k
                i += 2
                continue
            }

            // ٢. رجع وصحح كلمة غلط قبل شوي
            if let b = (max(start, i - 3)..<i).reversed().first(where: { idx in
                r.wrong.contains(idx) && h.sameWord(as: expected[idx].key)
                    && h.sameVowels(as: expected[idx].key, atStop: expected[idx].canStop)
            }) {
                r.wrong.remove(b)
                continue
            }

            // ٣. التتبع ضاع (الموديل فوّت كلمات أو بدأ من نص السطر): ندور أبعد،
            //    بشرط إن كلمتين ورا بعض يطابقون
            if k + 1 < heard.count,
               let j = (min(i + 3, limit)..<min(i + 15, limit)).first(where: { idx in
                   idx + 1 < limit && h.sameWord(as: expected[idx].key)
                       && heard[k + 1].sameWord(as: expected[idx + 1].key)
               }) {
                r.last = j
                r.heardAt[j] = k
                i = j + 1
                saidMuqattaa = false
                continue
            }

            // ٤. قال كلمة بدال الكلمة الصح (نتأكد إن اللي بعدها يطابق الكلمة اللي بعدها)
            if k + 1 < heard.count, i + 1 < limit, !expected[i].key.isMuqattaa,
               heard[k + 1].sameWord(as: expected[i + 1].key) {
                r.wrong.insert(i)
                r.last = i
                r.heardAt[i] = k
                i += 1
                continue
            }

            // ٥. غير كذا: كلمة زايدة (مثل البسملة)، أو آخر كلمة لسه ما خلصها، فنتجاهلها
        }
        return r
    }

    /// يحدّث اللي تشوفه الصفحة
    private func publish() {
        // الأحمر: بس الأسطر اللي خلصها
        var wrongMap: [String: Set<Int>] = [:]
        for i in judgedWrong where i < expected.count {
            wrongMap[expected[i].ayahID, default: []].insert(expected[i].wordIndex)
        }
        // مع العين: تظهر الأسطر اللي خلصها
        var revealedMap: [String: Set<Int>] = [:]
        for i in 0..<min(revealedUpTo, expected.count) {
            revealedMap[expected[i].ayahID, default: []].insert(expected[i].wordIndex)
        }
        if wrongMap != wrongWords { wrongWords = wrongMap }
        if revealedMap != revealedWords { revealedWords = revealedMap }

        // التلوين: جزء الآية اللي يقرأه في السطر الحالي.
        // إذا قال آخر كلمة في السطر، ينتقل على طول لأول السطر اللي بعده
        guard currentLine < lines.count else { return }
        var shown = currentLine
        if let b = bestLast, b >= lines[currentLine].end - 1, currentLine + 1 < lines.count {
            shown += 1
        }
        let line = lines[shown]
        let position = shown == currentLine ? max(bestLast ?? line.start, line.start) : line.start
        let part = line.parts.first { position < $0.end } ?? line.parts[line.parts.count - 1]
        if currentAyahID != part.ayahID { currentAyahID = part.ayahID }
        if currentWords != part.range { currentWords = part.range }
    }

    private func appendLines(count: Int) {
        for line in upcoming.prefix(count) {
            let lineStart = expected.count
            var parts: [(ayahID: String, range: Range<Int>, start: Int, end: Int)] = []
            for part in line.parts {
                let begin = expected.count
                for (offset, word) in part.words.enumerated() {
                    expected.append(Expected(ayahID: part.ayahID, wordIndex: part.firstWord + offset,
                                             key: WordKey(word),
                                             canStop: (part.endsAyah && offset == part.words.count - 1) || Self.hasStopMark(word),
                                             text: word))
                }
                parts.append((part.ayahID, part.firstWord..<(part.firstWord + part.words.count), begin, expected.count))
            }
            if !parts.isEmpty {
                lines.append(LineSpan(page: line.page, start: lineStart, end: expected.count, parts: parts))
            }
        }
        upcoming = upcoming.dropFirst(count)
    }

    /// علامات الوقف الصغيرة (ۖ ۗ ۘ ۙ ۚ ۛ ۜ)
    private nonisolated static func hasStopMark(_ word: String) -> Bool {
        word.unicodeScalars.contains { (0x06D6...0x06DC).contains($0.value) }
    }

    private nonisolated static func hasArabicLetter(_ word: String) -> Bool {
        word.unicodeScalars.contains { (0x0621...0x064A).contains($0.value) || $0.value == 0x0671 }
    }
}

// MARK: - مقارنة الكلمة

/// الكلمة بعد ما نوحد الرسم العثماني والإملائي:
/// - الحروف: بدون ألفات (عشان «الصرط» العثماني = «الصراط»)، والهمزات والتاء المربوطة موحدة
/// - الحركات: الفتحة والضمة والكسرة والتنوين بالترتيب (السكون والشدة وعلامات الرسم والوقف نتجاهلها)
struct WordKey: Equatable {
    let letters: [Unicode.Scalar]
    let vowels: [Character]
    /// حروف مقطعة (مثل الٓمٓ): عليها علامة المد وما فيها حركات
    let isMuqattaa: Bool
    let raw: String   // 🔎 مؤقت: الكلمة زي ما كتبها الموديل

    init(_ word: String) {
        raw = word
        var letters: [Unicode.Scalar] = []
        var vowels: [Character] = []
        var hasMadda = false
        for scalar in word.unicodeScalars {
            switch scalar.value {
            // الحركات اللي نقارنها
            case 0x064E: vowels.append("a")            // فتحة
            case 0x064F: vowels.append("u")            // ضمة
            case 0x0650: vowels.append("i")            // كسرة
            case 0x064B, 0x08F0: vowels.append("A")    // تنوين فتح
            case 0x064C, 0x08F1: vowels.append("U")    // تنوين ضم
            case 0x064D, 0x08F2: vowels.append("I")    // تنوين كسر
            case 0x0653: hasMadda = true               // علامة المد
            // ألفات وهمزات بدون كرسي: نشيلها
            case 0x0627, 0x0622, 0x0623, 0x0625, 0x0671, 0x0621, 0x0654, 0x0655:
                continue
            // نوحدها
            case 0x0624: letters.append("و")
            case 0x0626, 0x0649: letters.append("ي")
            case 0x0629: letters.append("ه")
            // حرف عربي عادي
            case 0x0628...0x064A:
                letters.append(scalar)
            // الباقي (سكون، شدة، الألف الصغيرة، علامات الوقف، التطويل...) نتجاهله
            default:
                continue
            }
        }
        self.letters = letters
        self.vowels = vowels
        self.isMuqattaa = hasMadda && vowels.isEmpty && !letters.isEmpty
    }

    /// نفس الكلمة؟ نسمح بحرف زايد أو ناقص واحد في الكلمات الطويلة، عشان فروق الرسم
    /// (مثل «الصلوة» و«الصلاة»)، وبنون ناقصة في أي كلمة (النون المخفية مثل «أُنزِلَ» ← «أُزْلَ»).
    /// بس حرف بدال حرف (مثل ذ بدال د) نحسبه غلط
    func sameWord(as other: WordKey) -> Bool {
        Self.close(letters, other.letters)
    }

    /// الكلمة هذي = كلمتين من المصحف ورا بعض؟
    func sameWord(asJoined first: WordKey, _ second: WordKey) -> Bool {
        letters.count >= 3 && Self.close(letters, first.letters + second.letters)
    }

    private static func close(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Bool {
        if a == b { return true }
        let (short, long) = a.count < b.count ? (a, b) : (b, a)
        guard long.count == short.count + 1 else { return false }
        // الحرف الزايد: أي حرف إذا الكلمة طويلة، أو نون في أي كلمة
        var i = 0
        var extra: Unicode.Scalar?
        for scalar in long {
            if i < short.count && scalar == short[i] { i += 1 } else if extra == nil { extra = scalar } else { return false }
        }
        guard i == short.count else { return false }
        return short.count >= 3 || (extra == "ن" && !short.isEmpty)
    }

    /// نفس الحركات؟ إذا الموديل ما كتب حركات ما نحكم عليها.
    /// `atStop` = وقف عليها، فحركة آخر حرف ما تنحسب
    func sameVowels(as expected: WordKey, atStop: Bool = false) -> Bool {
        if vowels.isEmpty || vowels == expected.vowels { return true }
        if atStop {
            let e = expected.vowels.dropLast()
            let h = vowels.count == expected.vowels.count ? vowels.dropLast() : vowels[...]
            return h.count != e.count || h == e
        }
        if vowels.count == expected.vowels.count { return false }
        // عدد الحركات مختلف (غالباً الموديل ما كتب كل الحركات): نقارن حركة آخر حرف بس
        return vowels.last == expected.vowels.last
    }
}
