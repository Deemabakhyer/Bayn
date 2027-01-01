	//
	//  TabBar.swift
	//  Bayn
	//
	//  Created by deema bakhyer on 20/12/2026.
	//

	import SwiftUI

	enum AppTab: String, CaseIterable, Hashable {

		case index = "الفهرس"
		case quran = "المصحف"
		case bookmarks = "المرجعيات"

		/// التبويبات اللي تطلع في الشريط اللي تحت
		static let tabBarCases: [AppTab] = [.index, .quran, .bookmarks]

		var icon: String {
			switch self {
			case .index:
				"list.bullet"

			case .quran:
				"book"

			case .bookmarks:
				"bookmark"
			}
		}
	}

	/// أي شاشة داخل RootView تقدر تفتح الإعدادات أو الفهرس من خلاله
	@Observable
	final class SettingsRouter {
		var isShowingSettings = false
		/// الفهرس: يفتح من الشريط الجانبي (محفوظ للتوافق إذا احتجته لاحقاً)
		var isShowingIndex = false
	}

	struct RootView: View {

		@State private var selection: AppTab = .quran
		@State private var mushaf = MushafViewModel()
		@State private var router = SettingsRouter()

		/// الشريط يختفي مع الضغط على صفحة المصحف بس
		private var showsBar: Bool {
			selection != .quran || mushaf.barsVisible
		}

		var body: some View {
			@Bindable var audio = mushaf.audio

			ZStack {
				ZStack(alignment: .bottom) {
					Group {
						switch selection {
						case .index:
							IndexView(mushaf: mushaf) {
								selection = .quran   // بدون أنيميشن: يفتح السورة على طول
							}
							.environment(\.layoutDirection, .rightToLeft)
						case .quran:
							MushafView(viewModel: mushaf)
						case .bookmarks:
							BookmarksView(viewModel: mushaf, onOpen: { selection = .quran })
						}
					}
					.frame(maxWidth: .infinity, maxHeight: .infinity)

					VStack(spacing: 10) {
						// شريط القارئ: يختفي مع باقي الأشرطة لما تلمس الصفحة (والتلاوة تكمل)، عشان ما يغطي على القراءة
						if audio.isActive && showsBar {
							PlayerBar(audio: audio)
								.padding(.horizontal, 16)
								.transition(.move(edge: .bottom).combined(with: .opacity))
						}

						if showsBar {
							TabBar(selection: $selection)
								.transition(.move(edge: .bottom).combined(with: .opacity))
						}
					}
					.padding(.bottom, 8)
					.allowsHitTesting(showsBar || audio.isActive)
				}
				.animation(.smooth, value: showsBar)
				.animation(.smooth, value: audio.isActive)
				.environment(\.layoutDirection, .rightToLeft)
				// الفهرس كـ sheet (اختياري للتوافق)
				.sheet(isPresented: $router.isShowingIndex) {
					IndexView(mushaf: mushaf) {
						router.isShowingIndex = false
						selection = .quran
					}
					.presentationDetents([.large])
					.presentationBackground(Color("Primary"))
					.environment(\.layoutDirection, .rightToLeft)
				}
				.sheet(isPresented: $audio.isReciterPickerPresented) {
					ReciterPicker(audio: audio)
						.presentationDetents([.medium, .large])
						.presentationBackground(Color("Primary"))
						.environment(\.layoutDirection, .rightToLeft)
				}

				if router.isShowingSettings {
					settingsScreen
						.environment(\.layoutDirection, .rightToLeft)
						.transition(.move(edge: .trailing))
						.zIndex(1)
				}
			}
			.animation(.smooth, value: router.isShowingSettings)
			// يرجع لآخر صفحة قرأتها، ويحفظ الصفحة كل ما تتغير (لكرت "أكمل من حيث توقفت")
			.task {
				if let page = ReadingProgress.savedPage
					?? ReadingProgress.takeOldMushafPage().flatMap({ mushaf.pageIndex(forMushafPage: $0) }) {
					mushaf.currentPage = page
					mushaf.scrollTarget = page
				}
			}
			.onChange(of: mushaf.currentPage) { _, page in
				ReadingProgress.save(page: page)
			}
			// المصحف ينبني من جديد لما نرجع له، فنطلب منه يفتح على الصفحة الحالية
			.onChange(of: selection) { _, tab in
				if tab == .quran, mushaf.scrollTarget == nil {
					mushaf.scrollTarget = mushaf.currentPage
				}
			}
            .onChange(of: selection, initial: true) { _, tab in
                AppTour.shared.tab = tab
            }
			.environment(router)
            .onChange(of: router.isShowingSettings) { _, isOpen in
                            guard isOpen else {
                                AppTour.shared.isInSettings = false
                                return
                            }
                            Task {
                                try? await Task.sleep(for: .milliseconds(700))   // لين تثبت الصفحة
                                AppTour.shared.next(after: .settings)
                                AppTour.shared.isInSettings = router.isShowingSettings
                            }
                        }
			.environment(\.layoutDirection, .rightToLeft)
		}

		private var settingsScreen: some View {

			NavigationStack {
				BaynSettingsView(
					initialState: BaynSettingsState(
						fontSize: 25,
						fontStyle: .uthmani,
					),
					onBack: { router.isShowingSettings = false }
				)
				.toolbar(.hidden, for: .navigationBar)
			}
			.background(Color(.systemBackground))
		}
	}

	/// الشريط اللي تحت: المختار ينصبغ بلون التطبيق مثل التصميم
	struct TabBar: View {

		@Binding var selection: AppTab
		@AppStorage("bayn.fontStyle") private var fontStyleRaw: String = QuranFontStyle.uthmani.rawValue

		/// مقروء إذا اختاره المستخدم، وإلا ثمانية (مقروء أكبر شوي لأنه يطلع أصغر)
		private var labelFont: Font {
			fontStyleRaw == QuranFontStyle.readable.rawValue
				? .custom(FontChoice.shared.resolve("Maqroo-Regular"), size: 13)
				: .custom(FontChoice.shared.resolve("thmanyahsans-Regular"), size: 11)
		}

		var body: some View {

			HStack(spacing: 4) {

				ForEach(AppTab.tabBarCases, id: \.self) { tab in

					let isOn = selection == tab

					Button {
						withAnimation(.smooth) {
							selection = tab
						}
					} label: {
						VStack(spacing: 2) {
							Image(systemName: tab.icon)
								.font(.system(size: 20))
							Text(tab.rawValue)
								.font(labelFont)
						}
						.foregroundStyle(isOn ? Color.Parchment : Color("Font"))
						.frame(width: 84, height: 56)
						.background {
							if isOn {
								Capsule().fill(Color.Mauve)
							}
						}
					}
                    .buttonStyle(.plain)

				}
			}
			.padding(6)
			.glassEffect(.regular.tint(Color("Primary").opacity(0.55)), in: .capsule)
			.shadow(color: .black.opacity(0.08), radius: 16, y: 6)
		}
	}

	#Preview {
		RootView()
	}
