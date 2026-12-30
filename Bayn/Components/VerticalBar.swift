//
//  VerticalBar.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

struct VerticalBar: View {

    /// الأدوات المفعلة (تجي من الصفحة)
    var activeTools: Set<ReadingTool> = []
    /// البوك مارك يشتغل بس إذا فيه آية محددة
    var isBookmarkEnabled = false
    /// الآية المحددة عليها علامة؟
    var isBookmarked = false
    /// المايك: يحمّل الموديل، أو يسمع
    var isMicLoading = false
    var isMicListening = false
    /// يبلغ الصفحة بالزر اللي انضغط
    var onTap: (ReadingTool) -> Void = { _ in }

    private let highlightColor = Color.accent

    /// يفتح صفحة الإعدادات (التنقل نفسه في RootView)
    @Environment(SettingsRouter.self) private var router: SettingsRouter?

    var body: some View {

        VStack(spacing: 4) {

            ForEach(ReadingTool.allCases, id: \.self) { tool in

                let isOn = activeTools.contains(tool) || (tool == .bookmark && isBookmarked)
                let isDisabled = tool == .bookmark && !isBookmarkEnabled

                Button {
                    if tool == .settings {
                        router?.isShowingSettings = true
                    } else {
                        withAnimation(.smooth) {
                            onTap(tool)
                        }
                    }
                } label: {
                    ZStack {
                        if tool == .record && isMicLoading {
                            // يحمّل الموديل
                            ProgressView()
                                .tint(isOn ? Color.white : Color.primary)
                        } else {
                            // ينبض وهو يسمع
                            Image(systemName: iconName(for: tool, isOn: isOn))
                                .font(.system(size: 20))
                                .symbolEffect(.pulse, isActive: tool == .record && isMicListening)
                        }
                    }
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                        .frame(width: 48, height: 48)
                        .background {
                            if isOn {
                                Circle().fill(highlightColor)
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .opacity(isDisabled ? 0.35 : 1)
            }
        }
        .padding(6)
        .glassEffect(.regular, in: .capsule) // بدون tint أبيض، يتكيف مع الوضع الداكن
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
    }

    /// العين المفعلة تصير عين عليها خط، والعلامة المحفوظة تصير معبّاة
    private func iconName(for tool: ReadingTool, isOn: Bool) -> String {
        switch tool {
        case .focus where isOn: "eye.slash"
        case .bookmark where isBookmarked: "bookmark.fill"
        default: tool.icon
        }
    }
}

#Preview {
    VerticalBar(activeTools: [.ruler])
}
