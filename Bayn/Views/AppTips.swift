import SwiftUI
import TipKit

// MARK: - التلميحات بالترتيب
enum TourStep: Int, CaseIterable {
    case ruler, listen, record, hide, bookmark, search, settings
    case fontSize, fontType, lineSpacing, wordSpacing, appearance, colors, letters, stats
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
        case .index: ("الفهرس", "أكمل من حيث توقفت، أو تصفح السور.")
        case .bookmarks: ("المرجعيات", "آياتك المحفوظة للرجوع إليها.")
        }
    }
}

struct AppTip: Tip {
    let step: TourStep
    var id: String { "tour-\(step.rawValue)" }
    var title: Text { Text(step.info.title) }
    var message: Text? { Text(step.info.text) }
}

// MARK: - التلميح الحالي
@MainActor
@Observable
final class AppTour {
    static let shared = AppTour()
    var isReady = false
    var isInSettings = false
    private(set) var step = TourStep(rawValue: UserDefaults.standard.integer(forKey: "tourStep"))

    func next(after current: TourStep) {
        guard step == current else { return }
        step = TourStep(rawValue: current.rawValue + 1)
        UserDefaults.standard.set(current.rawValue + 1, forKey: "tourStep")
    }
}

// MARK: - للاستخدام: .tour(.ruler)
struct TourTip: ViewModifier {
    let step: TourStep?
    
    private var isCurrent: Bool {
        guard let step, AppTour.shared.isReady, AppTour.shared.step == step else { return false }
        let isSettingsStep = (TourStep.fontSize.rawValue...TourStep.stats.rawValue).contains(step.rawValue)
        let isTabStep = step == .index || step == .bookmarks
        
        if isSettingsStep { return AppTour.shared.isInSettings }
        if isTabStep { return !AppTour.shared.isInSettings }
        return true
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
