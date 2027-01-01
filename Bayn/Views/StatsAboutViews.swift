//
//  StatsAboutViews.swift
//  Bayn
//
//  صفحة «إحصائياتي» (يومي / سنوي) وصفحة «عن بيّن» — تنفتح من الإعدادات
//

import SwiftUI
import Charts

// MARK: - الزر اللي في الإعدادات

/// سطر في الإعدادات يفتح صفحة ثانية
struct SettingsLinkRow<Destination: View>: View {
    let style: SettingsCardStyle
    let title: String
    let icon: String
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
                .toolbar(.hidden, for: .navigationBar)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(style.primaryText.opacity(0.5))
                Spacer()
                Text(title)
                    .font(AppFont.ui(size: style.titleSize + 1, style: style.fontStyle))
                    .foregroundStyle(style.primaryText)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(style.accent)
                    .frame(width: 28)
            }
            .settingsCard(style)
        }
        .buttonStyle(.plain)
    }
}

/// عنوان الصفحة مع زر الرجوع (نفس شكل الإعدادات)
private struct SubpageHeader: View {
    let title: String
    let style: SettingsCardStyle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            BackButton()
                .simultaneousGesture(TapGesture().onEnded { dismiss() })
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(title)
                    .font(AppFont.ui(size: style.fontStyle == .readable ? 36 : 30, style: style.fontStyle))
                    .foregroundStyle(style.primaryText)
                    .environment(\.layoutDirection, .leftToRight)
                Capsule()
                    .fill(style.accent.opacity(0.8))
                    .frame(width: 150, height: 2.5)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

private struct SubpageBackground: View {
    let isDark: Bool
    var body: some View {
        (isDark ? Color.Moss : Color.Parchment).ignoresSafeArea()
    }
}

// MARK: - إحصائياتي

struct StatsView: View {
    let fontStyle: QuranFontStyle
    @Environment(\.colorScheme) private var colorScheme
    @State private var stats = ReadingStats.shared
    @State private var period: Period = .day

    enum Period: String, CaseIterable, Identifiable {
        case day, year
        var id: String { rawValue }
        var title: String { self == .day ? "يومي" : "سنوي" }
    }

    private var style: SettingsCardStyle { SettingsCardStyle(isDark: colorScheme == .dark, fontStyle: fontStyle) }
    private var gregorian: Calendar { Calendar(identifier: .gregorian) }
    private var thisYear: Int { gregorian.component(.year, from: .now) }

    var body: some View {
        ZStack {
            SubpageBackground(isDark: style.isDark)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    SubpageHeader(title: "إحصائياتي", style: style)
                    periodPicker
                    if period == .day { dayContent } else { yearContent }
                    style.caption("الإحصائيات محفوظة في جهازك بس")
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var periodPicker: some View {
        HStack(spacing: 0) {
            ForEach(Period.allCases.reversed()) { option in
                let isOn = period == option
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { period = option }
                } label: {
                    Text(option.title)
                        .font(AppFont.ui(size: 17, style: fontStyle))
                        .foregroundStyle(isOn ? style.primaryText : Color.Moss.opacity(0.55))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background { if isOn { Capsule().fill(style.isDark ? Color.Fern : Color.Sage.opacity(0.85)) } }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(style.trackBackground))
    }

    // MARK: يومي

    private var dayContent: some View {
        let today = stats.day(.now)
        return VStack(spacing: 18) {
            HStack(spacing: 12) {
                numberCard("الصفحات", value: today.pages, unit: "صفحة")
                numberCard("القراءة اليوم", value: Int(today.seconds / 60), unit: "دقيقة")
            }
            numberCard("أيام ورا بعض", value: stats.streak, unit: stats.streak == 1 ? "يوم" : "أيام")

            VStack(alignment: .trailing, spacing: 12) {
                style.title("آخر ٧ أيام")
                Chart(stats.lastWeekMinutes()) { item in
                    BarMark(
                        x: .value("اليوم", item.date, unit: .day),
                        y: .value("دقائق", item.minutes)
                    )
                    .foregroundStyle(style.accent)
                    .cornerRadius(6)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                    }
                }
                .frame(height: 160)
                .environment(\.locale, Locale(identifier: "ar"))
            }
            .settingsCard(style)
        }
    }

    // MARK: سنوي

    private var yearContent: some View {
        let year = stats.year(thisYear)
        let months = stats.monthlyMinutes(thisYear)
        let monthNames = ["ينا", "فبر", "مار", "أبر", "ماي", "يون", "يول", "أغس", "سبت", "أكت", "نوف", "ديس"]
        return VStack(spacing: 18) {
            HStack(spacing: 12) {
                numberCard("الصفحات", value: year.pages, unit: "صفحة")
                numberCard("ساعات القراءة", value: Int(year.seconds / 3600), unit: "ساعة")
            }
            numberCard("الأيام اللي قرأت فيها", value: year.daysRead, unit: "يوم")

            VStack(alignment: .trailing, spacing: 12) {
                style.title("دقائق كل شهر · \(thisYear.arabicDigits)")
                Chart(0..<12, id: \.self) { month in
                    BarMark(
                        x: .value("الشهر", monthNames[month]),
                        y: .value("دقائق", months[month])
                    )
                    .foregroundStyle(style.accent)
                    .cornerRadius(4)
                }
                .frame(height: 180)
            }
            .settingsCard(style)
        }
    }

    private func numberCard(_ title: String, value: Int, unit: String) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            style.caption(title)
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(unit)
                    .font(AppFont.ui(size: 14, style: fontStyle))
                    .foregroundStyle(style.primaryText.opacity(0.7))
                Text(value.arabicDigits)
                    .font(AppFont.ui(size: 34, style: fontStyle))
                    .foregroundStyle(style.primaryText)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .settingsCard(style)
    }
}

// MARK: - عن بيّن

struct AboutView: View {
    let fontStyle: QuranFontStyle
    @Environment(\.colorScheme) private var colorScheme

    private var style: SettingsCardStyle { SettingsCardStyle(isDark: colorScheme == .dark, fontStyle: fontStyle) }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        ZStack {
            SubpageBackground(isDark: style.isDark)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    SubpageHeader(title: "عن بيّن", style: style)

                    VStack(spacing: 10) {
                        Text("بيّن")
                            .font(AppFont.ui(size: 34, style: fontStyle))
                            .foregroundStyle(style.primaryText)
                        Text("﴿هَٰذَا بَيَانٌ لِّلنَّاسِ﴾")
                            .font(AppFont.quranPreview(size: 20, style: fontStyle))
                            .foregroundStyle(style.primaryText.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity)
                    .settingsCard(style)

                    section("وش هو بيّن؟",
                            "تطبيق يساعد اللي عندهم عسر قراءة على قراءة القرآن: خط واضح، وتحكم بحجم الخط والتباعد والألوان، ومسطرة تركّز على سطر واحد، وعين تخفي الآيات للحفظ، وقارئ يمشي مع الكلمة، ومايك يتابع قراءتك.")

                    section("الأدوات",
                            "• المسطرة: تبرز السطر اللي تقرأه\n• القارئ: يقرأ معك ويلون الكلمة\n• المايك: يسمع قراءتك ويوضح الكلمات الغلط\n• العين: تخفي الآيات عشان تراجع حفظك\n• الحروف الصعبة: تلون الحروف اللي تتلخبط فيها")

                    section("المصادر",
                            "نص المصحف وأسطره من مجمع الملك فهد لطباعة المصحف الشريف، والنص الإملائي من Tanzil، والتلاوات من Quran.com، ومتابعة القراءة بموديل Whisper عن طريق WhisperKit. الخطوط: مقروء وثمانية والخط العثماني.")

                    section("الفريق", "متدربات اكاديمية ابل: فاطمه ال صفيه، رناد المحيسني، ديمه باخير، ايمان غمري، وفاء محمد")

                    style.caption("الإصدار \(version)")
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .trailing, spacing: 10) {
            style.title(title)
            Text(body)
                .font(AppFont.ui(size: fontStyle == .readable ? 18 : 15, style: fontStyle))
                .foregroundStyle(style.primaryText.opacity(0.85))
                .lineSpacing(6)
                .multilineTextAlignment(.leading)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .settingsCard(style)
    }
}

#Preview("إحصائياتي") {
    NavigationStack { StatsView(fontStyle: .uthmani) }
}

#Preview("عن بيّن") {
    NavigationStack { AboutView(fontStyle: .readable) }
}
