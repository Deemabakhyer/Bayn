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

		/// الأدوات المعروضة في الشريط الجانبي (الفهرس انتقل إلى التاب بار)
		private var visibleTools: [ReadingTool] {
			ReadingTool.allCases.filter { $0 != .index }
		}

		var body: some View {

			VStack(spacing: 4) {

				ForEach(visibleTools, id: \.self) { tool in

					let isDisabled = tool == .bookmark && !isBookmarkEnabled
					let isOn = !isDisabled && (activeTools.contains(tool) || (tool == .bookmark && isBookmarked))

					Button {
						withAnimation(.smooth) {
							onTap(tool)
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
									.renderingMode(.template)
									.font(.system(size: 20))
									.symbolEffect(.pulse, isActive: tool == .record && isMicListening)
									.foregroundStyle(iconColor(isOn: isOn, isDisabled: isDisabled))
							}
						}
						.frame(width: 48, height: 48)
						.background {
							if isOn {
								Circle().fill(highlightColor)
							}
						}
					}
					.buttonStyle(.plain)
					.disabled(isDisabled)
					.allowsHitTesting(!isDisabled)
                    .tour(tourStep(for: tool))
				}
			}
			.padding(6)
			.glassEffect(.regular, in: .capsule) // بدون tint أبيض، يتكيف مع الوضع الداكن
			.shadow(color: .black.opacity(0.08), radius: 16, y: 6)
		}

		private func iconColor(isOn: Bool, isDisabled: Bool) -> Color {
			if isDisabled {
				return Color.primary.opacity(0.18)
			}
			return isOn ? Color.white : Color.primary
		}
        private func tourStep(for tool: ReadingTool) -> TourStep? {   // جديد
            switch tool {
            case .ruler: .ruler
            case .listen: .listen
            case .record: .record
            case .focus: .hide
            case .bookmark: .bookmark
            case .search: .search
            case .index: nil
            }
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
