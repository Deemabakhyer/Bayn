import SwiftUI
import TipKit

// MARK: - التلميحات بالترتيب
enum TourStep: Int, CaseIterable {
    case ruler, listen, record, hide, bookmark, search, settings
    case fontSize, preview, tashkeel, fontType, lineSpacing, wordSpacing, appearance, colors, letters, stats
    case index, bookmarks

    var info: (title: String, text: String) {
        switch self {
        case .ruler: ("المسطرة", "تحدد السطر للتركيز عليه. اضغط مطولًا ثم اسحبها للأعلى أو الأسفل.")
        case .listen: ("الاستماع", "يتلو القارئ من الآية المحددة، أو من بداية الصفحة.")
        case .record: ("التسميع والترتيل", "سمِّع بصوتك، وتظهر الأخطاء باللون الأحمر.")
        case .hide: ("إخفاء الآيات", "يخفي الآيات وتبقى أرقامها. وعند تحديد آية تظهر وحدها.")
        case .bookmark: ("المرجعية", "تتفعل عند تحديد آية، لحفظها والرجوع إليها.")
        case .search: ("البحث", "ابحث عن آية أو سورة.")
        case .settings: ("الإعدادات", "خصّص القراءة بما يناسبك.")
        case .fontSize: ("حجم الخط", "يغيّر حجم خط القرآن.")
        case .fontType: ("نوع الخط", "يغيّر الخط على مستوى التطبيق.")
        case .lineSpacing: ("تباعد الأسطر", "المسافة بين أسطر القرآن.")
        case .wordSpacing: ("تباعد الكلمات", "المسافة بين كلمات الآية.")
        case .appearance: ("المظهر", "تلقائي حسب جهازك، أو فاتح، أو داكن.")
        case .colors: ("ألوان القراءة", "اختر لون الصفحة والخط، وشاهد النتيجة في المعاينة.")
        case .letters: ("الحروف الصعبة", "اختر حرفًا ولونًا له، فيتلون في المصحف كاملًا.")
        case .stats: ("إحصائياتي", "تابع قراءتك وصفحاتك وأيامك المتتالية.")
        case .index: ("أكمل من حيث توقفت", "تعيدك إلى آخر موضع وصلت إليه في التلاوة أو الحفظ، دون الحاجة إلى حفظه في المرجعيات.")
        case .bookmarks: ("المرجعيات", "آياتك المحفوظة للرجوع إليها.")
        case .preview: ("المعاينة", "تعرض أثر حجم الخط وتباعد الكلمات والحركات قبل القراءة.")
        case .tashkeel: ("إظهار الحركات", "فعّلها لعرض التشكيل، أو ألغها لإخفائه.")
        }
    }
}

struct AppTip: Tip {
    let step: TourStep
    var id: String { "tour-\(step.rawValue)" }
    var title: Text { Text(step.info.title) }
    var message: Text? { Text(step.info.text) }
}

// MARK: - التلميح الحالي: كل صفحة لها ترتيبها
enum TourPage { case mushaf, settings, index, bookmarks }

extension TourStep {
    var page: TourPage {
        switch self {
        case .ruler, .listen, .record, .hide, .bookmark, .search, .settings: .mushaf
        case .index: .index
        case .bookmarks: .bookmarks
        default: .settings
        }
    }
}

@MainActor
@Observable
final class AppTour {
    static let shared = AppTour()
    var isReady = false
    var isInSettings = false
    var tab: AppTab = .quran
    /// التلميحات اللي انقفلت
    private var seen = Set(UserDefaults.standard.array(forKey: "tourSeen") as? [Int] ?? [])

    /// تلميح الإعدادات الحالي (للسكرول)
    var step: TourStep? { first(in: .settings) }

    private var visiblePage: TourPage {
        if isInSettings { return .settings }
        switch tab {
        case .quran: return .mushaf
        case .index: return .index
        case .bookmarks: return .bookmarks
        }
    }

    private func first(in page: TourPage) -> TourStep? {
        TourStep.allCases.first { $0.page == page && !seen.contains($0.rawValue) }
    }

    func shouldShow(_ step: TourStep) -> Bool {
        isReady && step.page == visiblePage && step == first(in: step.page)
    }

    func next(after current: TourStep) {
        guard current == first(in: current.page) else { return }
        seen.insert(current.rawValue)
        UserDefaults.standard.set(Array(seen), forKey: "tourSeen")
    }
}

// MARK: - للاستخدام: .tour(.ruler)
struct TourTip: ViewModifier {
    let step: TourStep?

    private var isCurrent: Bool {
        guard let step else { return false }
        return AppTour.shared.shouldShow(step)
    }

    func body(content: Content) -> some View {
        content
            .popoverTip(isCurrent ? step.map { AppTip(step: $0) } : nil)
            .environment(\.layoutDirection, .rightToLeft)
            .task(id: isCurrent) {
                guard isCurrent, let step else { return }
                for await status in AppTip(step: step).statusUpdates {
                    if case .invalidated = status {
                        AppTour.shared.next(after: step)
                        break
                    }
                }
            }
    }
}
    
extension View {
    func tour(_ step: TourStep?) -> some View {
        modifier(TourTip(step: step))
    }
}

extension View {
    /// التلميح يأشر على عنوان البطاقة (أعلى اليمين)
    func tourCard(_ step: TourStep) -> some View {
        overlay(alignment: .topTrailing) {
            Color.clear
                .frame(width: 100, height: 56)
                .allowsHitTesting(false)
                .tour(step)
        }
        .id(step)
    }
}
