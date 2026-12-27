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
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(viewModel.pages) { page in
                            PageView(page: page, viewModel: viewModel)
                                .containerRelativeFrame(.horizontal)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $vm.currentPage)
                .scrollIndicators(.hidden)

                // السايد بار (فوق النص)
                if viewModel.barsVisible {
                    VerticalBar(
                        activeTools: viewModel.displayedTools,
                        isBookmarkEnabled: viewModel.selectedAyahID != nil,
                        isBookmarked: viewModel.isSelectedBookmarked,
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
        .onAppear { viewModel.followReciter() }
    }
}

#Preview {
    MushafView(viewModel: MushafViewModel())
        .environment(\.layoutDirection, .rightToLeft)
}
