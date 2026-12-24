//
//  Splash.swift
//  Bayn
//
//  Created by deema bakhyer on 22/12/2026.
//

import SwiftUI

// MARK: - Splash screen
// All coordinates come from the 402 x 874 pt mockup and scale to fit any device.

struct SplashView: View {
    private let design = CGSize(width: 402, height: 874)

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / design.width,
                            geo.size.height / design.height)
            ZStack {
                Color.splashBG

                // Pinned to the screen's right edge so it always bleeds off
                Circle()
                    .fill(Color.splashBlob)
                    .frame(width: 170 * scale, height: 170 * scale)
                    .position(x: geo.size.width - 10 * scale,
                              y: (geo.size.height - design.height * scale) / 2 + 193 * scale)

                artwork
                    .frame(width: design.width, height: design.height)
                    .scaleEffect(scale)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .ignoresSafeArea()
        // Keeps the artwork from mirroring on Arabic devices
        .environment(\.layoutDirection, .leftToRight)
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .combine)
    }

    private var artwork: some View {
        ZStack {
            header
            verse
            illustration
            sparkles
        }
    }

    private var header: some View {
        ZStack {
            Sunburst()
                .stroke(Color.splashSun, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                .frame(width: 118, height: 118)
                .position(x: 324, y: 165)

            Text("بيّن")
                .font(.system(size: 150, weight: .bold))
                .foregroundStyle(Color.Parchment)
                .lineLimit(1)
                .minimumScaleFactor(0.1)
                .frame(width: 178, height: 220)
                .position(x: 273, y: 308)

            Underlines()
                .stroke(Color.splashSun, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
    }

    private var verse: some View {
        Text("‹هَٰذَا بَيَانٌ لِّلنَّاسِ وَهُدًى وَمَوْعِظَةٌ لِّلْمُتَّقِينَ›")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(Color.Parchment)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: 312)
            .position(x: 211, y: 438)
    }

    private var illustration: some View {
        ZStack {
            Crescent()
                .stroke(Color.splashSun, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))

            OpenBook()
                .stroke(Color.splashSun,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }

    private var sparkles: some View {
        let light = Color(red: 185/255, green: 161/255, blue: 238/255)
        let dark = Color(red: 126/255, green: 95/255, blue: 196/255)

        return ZStack {
            sparkle(size: 24, color: .splashSun, x: 320, y: 548)
            sparkle(size: 16, color: light, x: 76, y: 615)
            sparkle(size: 12, color: dark, x: 342, y: 718)
        }
    }
    private func sparkle(size: CGFloat, color: Color, x: CGFloat, y: CGFloat) -> some View {
        Sparkle()
            .fill(color)
            .frame(width: size, height: size)
            .position(x: x, y: y)
            .accessibilityHidden(true)
    }
}

// MARK: - Shapes

struct Sunburst: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = rect.width / 2
        let count = 28
        var path = Path()

        for i in 0..<count {
            let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2
            let length = i.isMultiple(of: 2) ? radius * 0.78 : radius // short, long
            let dx = CGFloat(cos(angle)), dy = CGFloat(sin(angle))
            path.move(to: CGPoint(x: center.x + dx * 8, y: center.y + dy * 8))
            path.addLine(to: CGPoint(x: center.x + dx * length, y: center.y + dy * length))
        }
        return path
    }
}

struct Underlines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 180, y: 369))
        path.addCurve(to: CGPoint(x: 365, y: 373),
                      control1: CGPoint(x: 232, y: 377),
                      control2: CGPoint(x: 290, y: 382))
        path.move(to: CGPoint(x: 195, y: 396))
        path.addQuadCurve(to: CGPoint(x: 238, y: 387),
                          control: CGPoint(x: 214, y: 386))
        return path
    }
}

struct Crescent: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Outer edge: long arc around the left side
        path.addArc(center: CGPoint(x: 98, y: 548), radius: 25,
                    startAngle: .degrees(45), endAngle: .degrees(-45),
                    clockwise: false)
        // Inner edge
        path.addCurve(to: CGPoint(x: 115.7, y: 565.7),
                      control1: CGPoint(x: 79, y: 526),
                      control2: CGPoint(x: 79, y: 570))
        path.closeSubpath()
        return path
    }
}

struct OpenBook: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        func line(_ points: [(CGFloat, CGFloat)], closed: Bool = false) {
            path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            if closed { path.closeSubpath() }
        }

        // Pages
        line([(86, 582), (132, 570), (176, 576), (207, 591), (236, 576), (281, 570), (328, 582),
              (334, 697), (281, 688), (236, 695), (207, 709), (176, 695), (126, 687), (80, 697)],
             closed: true)
        // Spine
        line([(207, 591), (207, 709)])
        // Cover
        line([(74, 591), (68, 712), (129, 704), (207, 721), (284, 704), (346, 712), (340, 591)])

        // Text lines, left page
        line([(120, 599), (157, 597), (188, 604)])
        line([(135, 621), (157, 619), (188, 626)])
        line([(120, 642), (157, 640), (188, 647)])
        line([(135, 664), (157, 662), (188, 669)])

        // Text lines, right page
        line([(226, 604), (257, 597), (306, 599)])
        line([(226, 626), (257, 619), (306, 621)])
        line([(226, 647), (257, 640), (306, 642)])
        line([(226, 669), (257, 662), (306, 664)])

        return path
    }
}

struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: c.y), control: c)
        path.addQuadCurve(to: CGPoint(x: c.x, y: rect.maxY), control: c)
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: c.y), control: c)
        path.addQuadCurve(to: CGPoint(x: c.x, y: rect.minY), control: c)
        return path
    }
}
// MARK: - Usage: show the splash, then your app
// In your App struct:  WindowGroup { RootView() }

struct RootView2: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if showSplash {
                SplashView()
                    .transition(.opacity)
            } else {
                Text("Home") // replace with your main view
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
        }
    }
}

#Preview {
    SplashView()
}
