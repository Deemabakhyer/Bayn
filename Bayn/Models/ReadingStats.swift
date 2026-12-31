//
//  ReadingStats.swift
//  Bayn
//
//  إحصائيات القراءة الشخصية: كم دقيقة قرأ وكم صفحة، لكل يوم (تنحفظ في الجهاز بس)
//

import Foundation
import Observation

@MainActor
@Observable
final class ReadingStats {

    static let shared = ReadingStats()

    struct Day: Codable, Equatable {
        var seconds: Double = 0
        var pages: Int = 0
    }

    /// المفتاح: التاريخ yyyy-MM-dd
    private(set) var days: [String: Day] = [:]

    private let key = "bayn.stats.days"
    @ObservationIgnored private var sessionStart: Date?
    @ObservationIgnored private var lastPage: Int?

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([String: Day].self, from: data) {
            days = saved
        }
    }

    // MARK: - التسجيل

    /// المستخدم فتح المصحف (أو رجع للتطبيق وهو على المصحف)
    func startReading() {
        if sessionStart == nil { sessionStart = .now }
    }

    /// طلع من المصحف أو من التطبيق
    func stopReading() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        // جلسة أطول من ساعتين غالباً نسى التطبيق مفتوح: نحسب ساعتين بس
        let seconds = min(Date.now.timeIntervalSince(start), 2 * 60 * 60)
        guard seconds >= 3 else { return }
        update(Self.dayKey(.now)) { $0.seconds += seconds }
    }

    /// تقليب لصفحة جديدة
    func turned(to page: Int?) {
        guard let page, page != lastPage else { return }
        if lastPage != nil { update(Self.dayKey(.now)) { $0.pages += 1 } }
        lastPage = page
    }

    private func update(_ dayKey: String, _ change: (inout Day) -> Void) {
        var day = days[dayKey] ?? Day()
        change(&day)
        days[dayKey] = day
        if let data = try? JSONEncoder().encode(days) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: - الأرقام اللي تطلع في الشاشة

    func day(_ date: Date) -> Day {
        var day = days[Self.dayKey(date)] ?? Day()
        // الجلسة اللي شغالة الحين تنحسب لليوم
        if Calendar.current.isDateInToday(date), let start = sessionStart {
            day.seconds += Date.now.timeIntervalSince(start)
        }
        return day
    }

    /// مجموع سنة كاملة
    func year(_ year: Int) -> (seconds: Double, pages: Int, daysRead: Int) {
        let prefix = String(format: "%04d-", year)
        var seconds = 0.0, pages = 0, count = 0
        for (key, day) in days where key.hasPrefix(prefix) {
            seconds += day.seconds
            pages += day.pages
            if day.seconds >= 60 || day.pages > 0 { count += 1 }
        }
        if Calendar(identifier: .gregorian).component(.year, from: .now) == year, let start = sessionStart {
            seconds += Date.now.timeIntervalSince(start)
        }
        return (seconds, pages, count)
    }

    /// دقائق كل شهر في السنة (١٢ رقم)
    func monthlyMinutes(_ year: Int) -> [Double] {
        var result = Array(repeating: 0.0, count: 12)
        let prefix = String(format: "%04d-", year)
        for (key, day) in days where key.hasPrefix(prefix) {
            let parts = key.split(separator: "-")
            if parts.count == 3, let month = Int(parts[1]), (1...12).contains(month) {
                result[month - 1] += day.seconds / 60
            }
        }
        return result
    }

    struct DayMinutes: Identifiable {
        let date: Date
        let minutes: Double
        var id: Date { date }
    }

    /// دقائق آخر ٧ أيام (الأقدم أول)
    func lastWeekMinutes() -> [DayMinutes] {
        (0..<7).reversed().compactMap { offset in
            guard let date = Calendar.current.date(byAdding: .day, value: -offset, to: .now) else { return nil }
            return DayMinutes(date: date, minutes: day(date).seconds / 60)
        }
    }

    /// كم يوم ورا بعض قرأ (لين اليوم أو أمس)
    var streak: Int {
        var count = 0
        var date = Date.now
        if day(date).seconds < 60 && day(date).pages == 0 {
            // ما قرأ اليوم للحين: نبدأ من أمس عشان السلسلة ما تنقطع قبل نهاية اليوم
            date = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
        }
        while day(date).seconds >= 60 || day(date).pages > 0 {
            count += 1
            guard let previous = Calendar.current.date(byAdding: .day, value: -1, to: date) else { break }
            date = previous
        }
        return count
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
