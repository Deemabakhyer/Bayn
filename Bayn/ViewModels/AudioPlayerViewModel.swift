//
//  AudioPlayerViewModel.swift
//  Bayn
//
//  القارئ: يجيب صوت كل آية مع توقيت كلماتها من Quran.com، ويشغلها ورا بعض،
//  ويعرف أي كلمة ينطقها القارئ الحين (عشان تتلون في الصفحة)
//

import Foundation
import AVFoundation
import MediaPlayer
import Observation

@MainActor
@Observable
final class AudioPlayerViewModel {

    enum State { case idle, loading, playing, paused }

    // MARK: - اللي تشوفه الشاشة
    private(set) var state: State = .idle
    /// الآية اللي يقرأها الحين ("سورة:آية")، وتكون فاضية وقت البسملة
    private(set) var currentAyahID: String?
    /// الكلمات اللي ينطقها الحين داخل الآية (تبدأ من صفر). عادة كلمة وحدة، وأحياناً كلمتين مع بعض
    private(set) var currentWords: Range<Int>?
    /// وين وصل في السورة (من ٠ إلى ١)
    private(set) var progress: Double = 0
    private(set) var errorMessage: String?
    private(set) var reciter: Reciter
    var isReciterPickerPresented = false

    // مشغل مثل شاشة "قيد التشغيل" في الآيفون
    /// الوقت داخل الآية الحالية والمدة كاملة (بالثواني)
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    /// الوقت داخل السورة كاملة وطولها (بالثواني). طول كل آية من توقيت آخر كلمة فيها،
    /// فممكن يختلف ثانية أو ثنتين عن الحقيقي. صفر = ما عندنا توقيت (الشريط يمشي على الآية)
    private(set) var surahTime: Double = 0
    private(set) var surahDuration: Double = 0
    /// سرعة القراءة
    private(set) var rate: Float = 1
    static let rates: [Float] = [0.75, 1, 1.25, 1.5]
    /// تكرار السورة الحالية: لما تخلص آخر آية يرجع لأول السورة
    private(set) var isRepeating = false

    var isActive: Bool { state != .idle }

    /// السطر تحت اسم القارئ في المشغل: "الكهف: ٣٥"
    var nowPlayingSubtitle: String {
        if let errorMessage { return errorMessage }
        if state == .loading { return "جاري التحميل…" }
        guard let id = currentAyahID, let p = Self.split(id) else { return "البسملة" }
        return "\(surahName(p.sura)): \(p.ayah.arabicDigits)"
    }

    /// السطر الصغير تحت اسم القارئ
    var statusText: String {
        if let errorMessage { return errorMessage }
        if state == .loading { return "جاري التحميل…" }
        return reciter.style
    }

    // MARK: - من المصحف
    @ObservationIgnored var ayahCount: (Int) -> Int = { _ in 0 }
    @ObservationIgnored var surahName: (Int) -> String = { _ in "" }

    // MARK: - داخلي
    private struct VerseAudio {
        let ayah: Int
        let url: URL
        /// كل مقطع: [أول كلمة، الكلمة اللي بعد آخر كلمة، بداية بالمللي، نهاية بالمللي]
        let segments: [[Int]]
    }

    private struct Track {
        let sura: Int
        let ayah: Int?          // فاضي = البسملة
        let segments: [[Int]]
    }

    @ObservationIgnored private let player = AVQueuePlayer()
    @ObservationIgnored private var tracks: [ObjectIdentifier: Track] = [:]
    @ObservationIgnored private var lastQueuedSura = 0
    @ObservationIgnored private var isQueueingNext = false
    @ObservationIgnored private var cache: [String: [VerseAudio]] = [:]
    /// طول كل آية في السورة (بالثواني)، حسب "القارئ:السورة". فاضي = ما فيه توقيت كامل
    @ObservationIgnored private var ayahDurations: [String: [Double]] = [:]
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    private let reciterKey = "reciterID"

    init() {
        let saved = UserDefaults.standard.integer(forKey: reciterKey)
        reciter = Reciter.all.first { $0.id == saved } ?? Reciter.defaultReciter

        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 20), queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time) }
        }
        itemObservation = player.observe(\.currentItem, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.itemChanged() }
        }
        // لو قاطع الصوت شي من برا (مكالمة مثلاً) نوقف مؤقت والزر يصير تشغيل
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            MainActor.assumeIsolated {
                guard let self, self.state == .playing else { return }
                self.player.pause()
                self.state = .paused
                self.updateNowPlaying()
            }
        }
        // التكرار: لما تخلص آخر آية في السورة نرجع لأول السورة
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main
        ) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, self.isRepeating,
                      let item = note.object as? AVPlayerItem, item === self.player.currentItem,
                      let track = self.tracks[ObjectIdentifier(item)], let ayah = track.ayah,
                      ayah >= self.ayahCount(track.sura) else { return }
                self.play(sura: track.sura, ayah: 1)
            }
        }
        setupRemoteCommands()
    }

    // MARK: - التحكم

    /// يبدأ القراءة من آية
    /// startAt: من أي ثانية داخل الآية يبدأ (من السحب على الشريط)
    func play(sura: Int, ayah: Int, startAt: Double = 0) {
        stop()
        state = .loading
        errorMessage = nil
        currentAyahID = "\(sura):\(ayah)"
        let reciterID = reciter.id

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let verses = try await self.verses(reciter: reciterID, sura: sura)
                guard !Task.isCancelled else { return }
                // السحب لنص الآية: ما نشغل البسملة قبلها
                self.enqueue(sura: sura, from: ayah, verses: verses, bismillah: startAt == 0)
                self.activateSession()
                self.player.play()
                if startAt > 0 {
                    _ = await self.player.seek(to: CMTime(seconds: startAt, preferredTimescale: 600))
                }
                self.state = .playing
                self.updateNowPlaying()
            } catch {
                guard !Task.isCancelled else { return }
                self.player.removeAllItems()
                self.state = .paused
                self.errorMessage = "تعذر التحميل، تأكد من الإنترنت"
            }
        }
    }

    func togglePause() {
        switch state {
        case .playing:
            player.pause()
            state = .paused
        case .paused:
            if player.currentItem == nil, let id = currentAyahID, let p = Self.split(id) {
                play(sura: p.sura, ayah: p.ayah)      // بعد خطأ تحميل: نحاول مرة ثانية
                return
            }
            activateSession()
            player.play()
            state = .playing
        default:
            return
        }
        updateNowPlaying()
    }

    // MARK: - أزرار المشغل

    /// السرعة التالية: ٠٫٧٥ ← ١ ← ١٫٢٥ ← ١٫٥ ← ٠٫٧٥
    func cycleRate() {
        let i = Self.rates.firstIndex(of: rate) ?? 1
        rate = Self.rates[(i + 1) % Self.rates.count]
        player.defaultRate = rate
        if state == .playing { player.rate = rate }
        updateNowPlaying()
    }

    func toggleRepeat() {
        isRepeating.toggle()
        // لو وقفنا التكرار وهو قريب من آخر السورة: نجهز السورة اللي بعدها عشان يكمل
        if !isRepeating, let track = currentTrack, let ayah = track.ayah,
           ayah >= ayahCount(track.sura) - 1, track.sura == lastQueuedSura,
           lastQueuedSura < 114, !isQueueingNext {
            queueNextSurah()
        }
    }

    /// السحب على خط التقدم (من ٠ إلى ١ داخل الآية)
    func seek(to fraction: Double) {
        guard duration > 0 else { return }
        let target = min(max(fraction, 0), 1) * duration
        currentTime = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    /// السحب على خط تقدم السورة (من ٠ إلى ١): يروح للآية الصح وللثانية الصح داخلها
    func seekInSurah(to fraction: Double) {
        guard let track = currentTrack, let lengths = durations(sura: track.sura) else {
            seek(to: fraction)
            return
        }
        let total = lengths.reduce(0, +)
        guard total > 0 else { return }
        var target = min(max(fraction, 0), 1) * total
        let surahTarget = target
        var ayah = 1
        while ayah < lengths.count, target >= lengths[ayah - 1] {
            target -= lengths[ayah - 1]
            ayah += 1
        }
        if track.ayah == ayah {
            currentTime = target
            player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        } else {
            play(sura: track.sura, ayah: ayah, startAt: target)
        }
        // الشريط يبقى مكان السحب وقت التحميل
        surahTime = surahTarget
        surahDuration = total
    }

    /// طول كل آية في السورة من توقيت آخر كلمة فيها (إذا كل الآيات لها توقيت)
    private func durations(sura: Int) -> [Double]? {
        let key = "\(reciter.id):\(sura)"
        if let known = ayahDurations[key] { return known.isEmpty ? nil : known }
        guard let verses = cache[key] else { return nil }
        var result: [Double] = []
        for (index, verse) in verses.enumerated() {
            guard verse.ayah == index + 1, let end = verse.segments.map({ $0[3] }).max(), end > 0 else {
                ayahDurations[key] = []
                return nil
            }
            result.append(Double(end) / 1000)
        }
        let complete = result.count == ayahCount(sura) && !result.isEmpty
        ayahDurations[key] = complete ? result : []
        return complete ? result : nil
    }

    /// الآية اللي قبل (ولو مشى من الآية أكثر من ثانيتين يرجع لأولها)
    func previousAyah() {
        if currentTime > 2 { seek(to: 0); return }
        guard let id = currentAyahID, let p = Self.split(id) else { return }
        if p.ayah > 1 {
            play(sura: p.sura, ayah: p.ayah - 1)
        } else if p.sura > 1 {
            play(sura: p.sura - 1, ayah: max(ayahCount(p.sura - 1), 1))
        }
    }

    func nextAyah() {
        guard let id = currentAyahID, let p = Self.split(id) else {
            player.advanceToNextItem()      // من البسملة لأول آية
            return
        }
        if p.ayah < ayahCount(p.sura) {
            play(sura: p.sura, ayah: p.ayah + 1)
        } else if p.sura < 114 {
            play(sura: p.sura + 1, ayah: 1)
        }
    }

    /// يوقف نهائياً ويختفي الشريط
    func stop() {
        loadTask?.cancel()
        loadTask = nil
        player.pause()
        player.removeAllItems()
        tracks = [:]
        lastQueuedSura = 0
        isQueueingNext = false
        state = .idle
        currentAyahID = nil
        currentWords = nil
        progress = 0
        currentTime = 0
        duration = 0
        surahTime = 0
        surahDuration = 0
        errorMessage = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// يغير القارئ، وإذا كان يقرأ يكمل من نفس الآية بالقارئ الجديد
    func choose(_ newReciter: Reciter) {
        isReciterPickerPresented = false
        guard newReciter != reciter else { return }
        reciter = newReciter
        UserDefaults.standard.set(newReciter.id, forKey: reciterKey)
        if isActive, let id = currentAyahID, let p = Self.split(id) {
            play(sura: p.sura, ayah: p.ayah)
        } else if isActive {
            stop()
        }
    }

    // MARK: - الطابور

    private func enqueue(sura: Int, from ayah: Int, verses: [VerseAudio], bismillah: Bool = true) {
        let list = verses.filter { $0.ayah >= ayah }
        // البسملة قبل أول آية (إلا الفاتحة لأنها آية منها، والتوبة ما فيها بسملة)
        if bismillah, ayah == 1, sura != 1, sura != 9, let first = list.first {
            let bismillah = first.url.deletingLastPathComponent().appendingPathComponent("001001.mp3")
            add(AVPlayerItem(url: bismillah), Track(sura: sura, ayah: nil, segments: []))
        }
        for verse in list {
            add(AVPlayerItem(url: verse.url), Track(sura: sura, ayah: verse.ayah, segments: verse.segments))
        }
        lastQueuedSura = sura
    }

    private func add(_ item: AVPlayerItem, _ track: Track) {
        tracks[ObjectIdentifier(item)] = track
        player.insert(item, after: nil)
    }

    private var currentTrack: Track? {
        player.currentItem.flatMap { tracks[ObjectIdentifier($0)] }
    }

    private func itemChanged() {
        guard state != .loading, state != .idle else { return }
        guard let track = currentTrack else {
            if !isQueueingNext { stop() }      // خلص القرآن (أو الطابور)
            return
        }
        currentAyahID = track.ayah.map { "\(track.sura):\($0)" }
        currentWords = nil
        updateNowPlaying()

        // قرب يخلص السورة: نجهز السورة اللي بعدها عشان يكمل بدون وقفة
        // (وقت تكرار السورة ما نجهز اللي بعدها)
        if !isRepeating, let ayah = track.ayah, ayah >= ayahCount(track.sura) - 1,
           track.sura == lastQueuedSura, lastQueuedSura < 114, !isQueueingNext {
            queueNextSurah()
        }
    }

    private func queueNextSurah() {
        isQueueingNext = true
        let next = lastQueuedSura + 1
        let reciterID = reciter.id
        Task { [weak self] in
            guard let self else { return }
            defer { self.isQueueingNext = false }
            guard let verses = try? await self.verses(reciter: reciterID, sura: next),
                  self.isActive, reciterID == self.reciter.id else { return }
            self.enqueue(sura: next, from: 1, verses: verses)
            if self.player.currentItem == nil { self.player.play() }
        }
    }

    // MARK: - الكلمة الحالية

    private func tick(_ time: CMTime) {
        if state != .idle {
            let d = player.currentItem?.duration.seconds ?? 0
            duration = d.isFinite ? d : 0
            currentTime = time.seconds.isFinite ? min(time.seconds, duration > 0 ? duration : time.seconds) : 0
            // الوقت داخل السورة: أطوال الآيات اللي قبل + الوقت داخل الآية الحالية
            if let track = currentTrack {
                if let lengths = durations(sura: track.sura) {
                    surahDuration = lengths.reduce(0, +)
                    if let ayah = track.ayah, ayah >= 1, ayah <= lengths.count {
                        surahTime = lengths[..<(ayah - 1)].reduce(0, +) + min(currentTime, lengths[ayah - 1])
                    } else {
                        surahTime = 0      // البسملة
                    }
                } else {
                    surahDuration = 0
                    surahTime = 0
                }
            }
        }
        guard state != .idle, state != .loading, let track = currentTrack, let ayah = track.ayah else {
            if currentTrack?.ayah == nil { currentWords = nil }
            return
        }
        let ms = Int(time.seconds * 1000)
        // آخر مقطع بدأ قبل الوقت الحالي
        if let segment = track.segments.last(where: { $0[2] <= ms }) {
            let words = segment[0]..<max(segment[1], segment[0] + 1)
            if words != currentWords { currentWords = words }
        }
        let count = max(ayahCount(track.sura), 1)
        let duration = player.currentItem?.duration.seconds ?? 0
        let fraction = duration.isFinite && duration > 0 ? min(time.seconds / duration, 1) : 0
        progress = (Double(ayah - 1) + fraction) / Double(count)
    }

    // MARK: - Quran.com

    private func verses(reciter: Int, sura: Int) async throws -> [VerseAudio] {
        let key = "\(reciter):\(sura)"
        if let cached = cache[key] { return cached }

        var result: [VerseAudio] = []
        var page: Int? = 1
        while let current = page {
            let url = URL(string: "https://api.quran.com/api/v4/recitations/\(reciter)/by_chapter/\(sura)?fields=segments&per_page=50&page=\(current)")!
            let (data, _) = try await URLSession.shared.data(from: url)
            let response = try JSONDecoder().decode(APIResponse.self, from: data)
            for file in response.audio_files {
                guard let key = Self.split(file.verse_key), let url = Self.audioURL(file.url) else { continue }
                result.append(VerseAudio(ayah: key.ayah, url: url, segments: file.wordSegments))
            }
            page = response.pagination?.next_page
        }
        result.sort { $0.ayah < $1.ayah }
        cache[key] = result
        return result
    }

    private struct APIResponse: Decodable {
        let audio_files: [AudioFile]
        let pagination: Pagination?
        struct Pagination: Decodable { let next_page: Int? }
    }

    private struct AudioFile: Decodable {
        let verse_key: String
        let url: String
        let segments: [[Number]]?

        /// يرتب التوقيت بشكل واحد: [أول كلمة، بعد آخر كلمة، بداية، نهاية]
        var wordSegments: [[Int]] {
            (segments ?? []).compactMap { raw in
                let v = raw.map(\.value)
                switch v.count {
                case 4...: return Array(v.prefix(4))
                case 3:    return [v[0] - 1, v[0], v[1], v[2]]   // الشكل القديم: رقم الكلمة من ١
                default:   return nil
                }
            }
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            verse_key = try c.decode(String.self, forKey: .verse_key)
            url = try c.decode(String.self, forKey: .url)
            segments = try? c.decode([[Number]].self, forKey: .segments)
        }
        enum CodingKeys: String, CodingKey { case verse_key, url, segments }
    }

    /// أحياناً الرقم يجي نص "12" بدل 12
    private struct Number: Decodable {
        let value: Int
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let i = try? c.decode(Int.self) { value = i }
            else if let d = try? c.decode(Double.self) { value = Int(d) }
            else { value = Int(try c.decode(String.self)) ?? 0 }
        }
    }

    private static func audioURL(_ raw: String) -> URL? {
        if raw.hasPrefix("//") { return URL(string: "https:" + raw) }
        if raw.hasPrefix("http") { return URL(string: raw) }
        return URL(string: "https://verses.quran.com/" + raw)
    }

    static func split(_ id: String) -> (sura: Int, ayah: Int)? {
        let parts = id.split(separator: ":")
        guard parts.count == 2, let s = Int(parts[0]), let a = Int(parts[1]) else { return nil }
        return (s, a)
    }

    // MARK: - الخلفية وشاشة القفل

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { if self?.state == .paused { self?.togglePause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { if self?.state == .playing { self?.togglePause() } }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.togglePause() }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard isActive else { return }
        var title = ""
        if let id = currentAyahID, let p = Self.split(id) {
            title = "سورة \(surahName(p.sura)) · الآية \(p.ayah.arabicDigits)"
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: "\(reciter.name) · \(reciter.style)",
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? Double(rate) : 0.0
        ]
    }
}
