	//
	//  MushafView.swift
	//  Bayn
	//

	import SwiftUI
	import Combine

	/// شاشة المصحف كاملة: الصفحات + السايد بار + البحث
	struct MushafView: View {

		var viewModel: MushafViewModel

		@Environment(\.scenePhase) private var scenePhase
		@Environment(\.colorScheme) private var colorScheme
		/// زر الإعدادات في شريط التنقل فوق (التنقل نفسه في RootView)
		@Environment(SettingsRouter.self) private var router: SettingsRouter?

		// آخر صفحة فتحها المستخدم (تنقرأ مرة وحدة عند تشغيل التطبيق)
		private static let lastPageKey = "lastOpenedPageIndex"
		private static var didRestoreLastPage = false

		var body: some View {
			@Bindable var vm = viewModel

			GeometryReader { geo in
				ZStack(alignment: .leading) {   // leading = اليمين لأن الاتجاه عربي
					// لون الصفحة من الإعدادات (لكل وضع لحاله)
					viewModel.pageColor(dark: colorScheme == .dark).ignoresSafeArea()

					pager(size: geo.size, currentPage: $vm.currentPage)

					sidebarOverlay
				}
				.overlay(alignment: .topTrailing) {
					settingsButton
				}
				.onAppear { viewModel.fit(to: geo.size) }
				.onChange(of: geo.size) { _, size in viewModel.fit(to: size) }
			}
			// الكيبورد (من البحث) ما يغير مقاس الصفحة
			.ignoresSafeArea(.keyboard)
			.animation(.smooth, value: viewModel.barsVisible)
			.sheet(isPresented: $vm.isSearchPresented) {
				SearchField(viewModel: viewModel)
					.presentationDetents([.medium, .large])
					.presentationBackground(Color("Primary"))
			}
			.onChange(of: viewModel.currentPage) { _, page in
				viewModel.clearSelection()
				ReadingStats.shared.turned(to: page)
			}
			.onChange(of: viewModel.audio.currentAyahID) { _, _ in viewModel.followReciter() }
			.onChange(of: viewModel.audio.currentWords) { _, _ in viewModel.followReciter() }
			.onChange(of: viewModel.recitation.currentWordKey) { _, _ in viewModel.followReciter() }
			.onChange(of: scenePhase) { _, phase in
				if phase != .active { saveLastPage() }
				if phase == .active {
					ReadingStats.shared.startReading()
				} else {
					ReadingStats.shared.stopReading()
				}
			}
			.onAppear {
				viewModel.followReciter()
				viewModel.reloadSettings()
				ReadingStats.shared.startReading()
			}
			.onDisappear {
				saveLastPage()
				ReadingStats.shared.stopReading()
			}
			.onReceive(
				NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
					.debounce(for: .milliseconds(250), scheduler: RunLoop.main)
			) { _ in
				viewModel.reloadSettings()
			}
		}

		@ViewBuilder
		private func pager(size: CGSize, currentPage: Binding<Int?>) -> some View {
			ScrollViewReader { proxy in
				ScrollView(.horizontal) {
					LazyHStack(spacing: 0) {
						ForEach(viewModel.pages) { page in
							PageView(page: page, viewModel: viewModel)
								.frame(width: size.width, height: size.height)
								.id(page.index)
						}
					}
					.scrollTargetLayout()
				}
				.scrollTargetBehavior(.paging)
				.scrollPosition(id: currentPage)
				.scrollIndicators(.hidden)
				.onChange(of: viewModel.scrollTarget) { _, target in
					jump(to: target, with: proxy)
				}
				.task {
					let saved = Self.didRestoreLastPage
						? nil
						: UserDefaults.standard.object(forKey: Self.lastPageKey) as? Int
					let target = viewModel.scrollTarget ?? saved ?? viewModel.currentPage
					try? await Task.sleep(for: .milliseconds(80))
					jump(to: target, with: proxy)
					Self.didRestoreLastPage = true
				}
			}
		}

		@ViewBuilder
		private var sidebarOverlay: some View {
			if viewModel.barsVisible {
				VerticalBar(
					activeTools: viewModel.displayedTools,
					isBookmarkEnabled: viewModel.selectedAyahID != nil,
					isBookmarked: viewModel.isSelectedBookmarked,
					isMicLoading: viewModel.recitation.state == .loading,
					isMicListening: viewModel.recitation.state == .listening,
					onTap: { tool in viewModel.tapTool(tool) }
				)
				.padding(.leading, 12)
				.padding(.bottom, viewModel.audio.isActive ? 220 : 88)
				.simultaneousGesture(
					DragGesture(minimumDistance: 20).onEnded { value in
						let dx = value.translation.width
						let dy = value.translation.height
						if abs(dx) > 40, abs(dx) > abs(dy) * 1.5 {
							viewModel.barsVisible = false
						}
					}
				)
				.transition(.move(edge: .leading).combined(with: .opacity))
			}
		}

		@ViewBuilder
		private var settingsButton: some View {
			if viewModel.barsVisible {
				Button {
					router?.isShowingSettings = true
				} label: {
					Image(systemName: "gearshape.fill")
						.font(.system(size: 17, weight: .medium))
						.foregroundStyle(Color.primary)
						.frame(width: 40, height: 40)
						.glassEffect(.regular, in: .circle)
				}
				.buttonStyle(.plain)
				.accessibilityLabel("الإعدادات")
				.padding(.trailing, 12)
				.transition(.opacity)
                .tour(.settings)
			}
		}
	}

	extension MushafView {
		fileprivate func saveLastPage() {
			guard Self.didRestoreLastPage, let page = viewModel.currentPage else { return }
			UserDefaults.standard.set(page, forKey: Self.lastPageKey)
		}

		/// يقفز للصفحة بدون أنيميشن، وبعدها يلغي الطلب
		fileprivate func jump(to page: Int?, with proxy: ScrollViewProxy) {
			guard let page else { return }
			var transaction = Transaction()
			transaction.disablesAnimations = true
			withTransaction(transaction) {
				proxy.scrollTo(page, anchor: .center)
			}
			viewModel.currentPage = page
			viewModel.scrollTarget = nil
		}
	}

	#Preview {
		MushafView(viewModel: MushafViewModel())
			.environment(\.layoutDirection, .rightToLeft)
	}
