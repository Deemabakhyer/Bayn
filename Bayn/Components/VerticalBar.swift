//
//  VerticalBar.swift
//  Bayn
//
//  Created by deema bakhyer on 20/12/2026.
//

import SwiftUI

struct VerticalBar: View {

    @State private var selection: ReadingTool = .ruler
    @Namespace private var highlight

    private let highlightColor = Color.accent

    var body: some View {

        VStack(spacing: 4) {

            ForEach(ReadingTool.allCases, id: \.self) { tool in

                Button {
                    withAnimation(.smooth) {
                        selection = tool
                    }
                } label: {
                    Image(systemName: tool.icon)
                        .font(.system(size: 20))
                        .foregroundStyle(selection == tool ? Color.white : Color.primary)
                        .frame(width: 48, height: 48)
                        .background {
                            if selection == tool {
                                Circle()
                                    .fill(highlightColor)
                                    .matchedGeometryEffect(id: "highlight", in: highlight)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .glassEffect(.regular, in: .capsule)
    }
}

#Preview {
    VerticalBar()
}
