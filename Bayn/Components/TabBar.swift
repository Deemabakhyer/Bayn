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

/// أي شاشة داخل RootView تقدر تفتح الإعدادات من خلاله
@Observable
final class SettingsRouter {
    var isShowingSettings = false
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

                VStack(spacing: 10) {
                    // شريط القارئ: يبقى ظاهر حتى لو اختفت البارات
                    if audio.isActive {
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
            }
            .animation(.smooth, value: showsBar)
            .animation(.smooth, value: audio.isActive)
            .environment(\.layoutDirection, .rightToLeft)
            .sheet(isPresented: $audio.isReciterPickerPresented) {
                ReciterPicker(audio: audio)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Color("Primary"))
                    .environment(\.layoutDirection, .rightToLeft)
            }

            if router.isShowingSettings {
                settingsScreen
                    .environment(\.layoutDirection, .rightToLeft)
                    // trailing هنا = اليمين لأن الحاوية leftToRight
                    .transition(.move(edge: .trailing))
                    .zIndex(1)
            }
        }
        .animation(.smooth, value: router.isShowingSettings)
        // يرجع لآخر صفحة قرأتها، ويحفظ الصفحة كل ما تتغير (لكرت "أكمل من حيث توقفت")
        .task {
            if let page = ReadingProgress.savedPage {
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
        .environment(router)
        .environment(\.layoutDirection, .leftToRight)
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
    /// الخط من الإعدادات: مقروء إذا اختاره المستخدم، وإلا ثمانية
    @AppStorage("bayn.fontStyle") private var fontStyleRaw: String = QuranFontStyle.uthmani.rawValue

    var body: some View {

        HStack(spacing: 4) {

            ForEach(AppTab.allCases, id: \.self) { tab in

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
                            .font(fontStyleRaw == QuranFontStyle.readable.rawValue
                                  ? .custom("Maqroo-Regular", size: 13)
                                  : .custom("thmanyahsans-Regular", size: 11))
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
