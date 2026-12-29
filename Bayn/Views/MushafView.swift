//
//  MushafView.swift
//  Bayn
//

import SwiftUI

/// شاشة المصحف كاملة: الصفحات + السايد بار + البحث
struct MushafView: View {

    var viewModel: MushafViewModel

    var body: some View {
        @Bindable var vm = viewModel

        GeometryReader { geo in
            ZStack(alignment: .leading) {   // leading = اليمين لأن الاتجاه عربي
                Color("Primary").ignoresSafeArea()

                // الصفحات تتقلب بالسحب
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(viewModel.pages) { page in
                                PageView(page: page, viewModel: viewModel)
                                    .containerRelativeFrame(.horizontal)
                                    .id(page.number)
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
                        let target = viewModel.scrollTarget ?? viewModel.currentPage
                        // ننتظر لحظة لين الصفحات تنرسم، وإلا scrollTo ما يسوي شيء
                        try? await Task.sleep(for: .milliseconds(80))
                        jump(to: target, with: proxy)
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
                    .transition(.move(edge: .leading).combined(with: .opacity))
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
    }
}

extension MushafView {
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
