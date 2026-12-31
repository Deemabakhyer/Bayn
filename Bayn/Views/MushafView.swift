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

                    // الصفحات تتقلب بالسحب
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 0) {
                                ForEach(viewModel.pages) { page in
                                    PageView(page: page, viewModel: viewModel)
                                        .containerRelativeFrame(.horizontal)
                                        .id(page.index)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.paging)
                        .scrollPosition(id: $vm.currentPage)
                        .scrollIndicators(.hidden)
                        // القفز لصفحة بعيدة (الفهرس / البحث / المرجعيات)
                        .onChange(of: viewModel.scrollTarget) { _, target in
                            jump(to: target, with: proxy)
                        }
                        // لما نرجع للمصحف من تبويب ثاني: يفتح على الصفحة المطلوبة مو أول صفحة
                        .task {
                            let saved = Self.didRestoreLastPage ? nil : UserDefaults.standard.object(forKey: Self.lastPageKey) as? Int
                            let target = viewModel.scrollTarget ?? saved ?? viewModel.currentPage
                            // ننتظر لحظة لين الصفحات تنرسم، وإلا scrollTo ما يسوي شيء
                            try? await Task.sleep(for: .milliseconds(80))
                            jump(to: target, with: proxy)
                            Self.didRestoreLastPage = true
                        }
                    }

                    // السايد بار (فوق النص)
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
                        // سحبة على الشريط لجهة الطرف تسكره
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 20).onEnded { value in
                                let dx = value.translation.width, dy = value.translation.height
                                if abs(dx) > 40, abs(dx) > abs(dy) * 1.5 {
                                    viewModel.barsVisible = false
                                }
                            }
                        )
                        .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }
                // شريط التنقل: زر الإعدادات فوق على اليسار، يختفي ويظهر مع باقي الأشرطة
                .overlay(alignment: .topTrailing) {
                    if viewModel.barsVisible {
                        Button {
                            router?.isShowingSettings = true
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(Color.primary)
                                .frame(width: 40, height: 40)
                                .glassEffect(.regular, in: .circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("الإعدادات")
                        .padding(.trailing, 12)
                        .transition(.opacity)
                    }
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
            .onChange(of: viewModel.currentPage) {
                viewModel.clearSelection()
            }
            // القارئ: الصفحة تمشي مع الكلمة اللي يقرأها
            .onChange(of: viewModel.audio.currentAyahID) { viewModel.followReciter() }
            .onChange(of: viewModel.audio.currentWords) { viewModel.followReciter() }
            // المايك: نفس الشي مع الكلمة اللي يقرأها المستخدم
            .onChange(of: viewModel.recitation.currentWordKey) { viewModel.followReciter() }
            .onAppear { viewModel.followReciter() }
            // نحفظ الصفحة لما يطلع من التطبيق أو من تبويب المصحف
            // (مو مع كل تقليبة، عشان ما ينطلق reloadSettings كل مرة)
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { saveLastPage() }
                // إحصائياتي: الوقت ينحسب بس والمصحف قدامه
                if phase == .active { ReadingStats.shared.startReading() } else { ReadingStats.shared.stopReading() }
            }
            .onAppear { ReadingStats.shared.startReading() }
            .onDisappear {
                saveLastPage()
                ReadingStats.shared.stopReading()
            }
            .onChange(of: viewModel.currentPage) { _, page in ReadingStats.shared.turned(to: page) }
            // أي تغيير في الإعدادات يوصل للمصحف
            .onAppear { viewModel.reloadSettings() }
            // (ننتظر ربع ثانية بعد آخر تغيير، عشان ما نعيد ترتيب الصفحات مع كل ضغطة وتعلق الإعدادات)
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
                .debounce(for: .milliseconds(250), scheduler: RunLoop.main)) { _ in
                    viewModel.reloadSettings()
                }
        }
    }

    extension MushafView {
        fileprivate func saveLastPage() {
            // قبل الاسترجاع ما نحفظ، عشان ما تنكتب الفاتحة فوق الصفحة المحفوظة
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
