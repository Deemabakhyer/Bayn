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

struct RootView: View {

    @State private var selection: AppTab = .quran
    @State private var mushaf = MushafViewModel()

    /// الشريط يختفي مع الضغط على صفحة المصحف بس
    private var showsBar: Bool {
        selection != .quran || mushaf.barsVisible
    }

    var body: some View {
        @Bindable var audio = mushaf.audio

        ZStack(alignment: .bottom) {

            Group {
                switch selection {
                case .index:
                    ContentView()
                case .quran:
                    MushafView(viewModel: mushaf)
                case .bookmarks:
                    ContentView()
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
    }
}

/// الشريط اللي تحت: المختار ينصبغ بلون التطبيق مثل التصميم
struct TabBar: View {

    @Binding var selection: AppTab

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
                            .font(.custom("thmanyahsans-Regular", size: 11))
                    }
                    .foregroundStyle(isOn ? Color.white : Color.primary)
                    .frame(width: 84, height: 56)
                    .background {
                        if isOn {
                            Capsule().fill(Color.accent)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .glassEffect(.regular.tint(Color.white.opacity(0.55)), in: .capsule)
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
    }
}

#Preview {
    RootView()
}
