//
//  PlayerBar.swift
//  Bayn
//
//  المشغل فوق التاب بار، بنفس شكل "قيد التشغيل" في الآيفون:
//  اسم القارئ والآية، خط تقدم الآية مع الوقت، والسرعة والتنقل والتشغيل والتكرار
//

import SwiftUI
import AVKit

struct PlayerBar: View {

    var audio: AudioPlayerViewModel

    /// وقت السحب على خط التقدم (قبل ما نترك الإصبع)
    @State private var scrubFraction: Double?

    private var fraction: Double {
        if let scrubFraction { return scrubFraction }
        guard audio.duration > 0 else { return 0 }
        return min(audio.currentTime / audio.duration, 1)
    }

    var body: some View {
        VStack(spacing: 18) {
            header
            timeline
            controls
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 20)
        .foregroundStyle(Color.Parchment)
        .glassEffect(.regular.tint(Color.Moss.opacity(0.6)), in: .rect(cornerRadius: 34))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
        // أزرار التشغيل وخط الوقت ما تنقلب في العربي (مثل مشغل الآيفون)
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: - فوق: البث، القارئ والآية، الإغلاق

    private var header: some View {
        HStack(alignment: .top) {
            AirPlayButton()
                .frame(width: 34, height: 34)

            Spacer(minLength: 8)

            // اسم القارئ: الضغط عليه يفتح قائمة القراء
            Button {
                audio.isReciterPickerPresented = true
            } label: {
                VStack(spacing: 4) {
                    HStack(spacing: 6) {
                        Text(audio.reciter.name)
                            .font(.custom(FontChoice.shared.resolve("thmanyahsans-Bold"), size: 22))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.Lilac)
                    }
                    Text(audio.nowPlayingSubtitle)
                        .font(.custom(FontChoice.shared.resolve("thmanyahsans-Medium"), size: 15))
                        .foregroundStyle(Color.Parchment.opacity(0.6))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .environment(\.layoutDirection, .rightToLeft)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("يفتح قائمة القراء")

            Spacer(minLength: 8)

            Button(action: audio.stop) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.Parchment.opacity(0.18)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("إغلاق القارئ")
        }
    }

    // MARK: - خط التقدم مع الوقت

    private var timeline: some View {
        HStack(spacing: 12) {
            Text(Self.time(fraction * audio.duration))
                .frame(width: 44, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.Parchment.opacity(0.22))
                    Capsule().fill(Color.Parchment)
                        .frame(width: max(12, geo.size.width * fraction))
                }
                .frame(height: scrubFraction == nil ? 7 : 11)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            scrubFraction = min(max(value.location.x / geo.size.width, 0), 1)
                        }
                        .onEnded { _ in
                            if let scrubFraction { audio.seek(to: scrubFraction) }
                            scrubFraction = nil
                        }
                )
                .animation(.easeOut(duration: 0.15), value: scrubFraction == nil)
            }
            .frame(height: 24)
            .accessibilityElement()
            .accessibilityLabel("تقدم الآية")
            .accessibilityValue(Self.time(audio.currentTime))

            Text("-" + Self.time(max(audio.duration - fraction * audio.duration, 0)))
                .frame(width: 50, alignment: .trailing)
        }
        .font(.custom(FontChoice.shared.resolve("thmanyahsans-Medium"), size: 14))
        .foregroundStyle(Color.Parchment.opacity(0.6))
        .monospacedDigit()
    }

    // MARK: - الأزرار

    private var controls: some View {
        HStack {
            Button(action: audio.cycleRate) {
                Text(Self.rateLabel(audio.rate))
                    .font(.custom(FontChoice.shared.resolve("thmanyahsans-Bold"), size: 19))
                    .frame(width: 52, height: 44)
            }
            .accessibilityLabel("السرعة")

            Spacer()

            Button(action: audio.previousAyah) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 28))
                    .frame(width: 52, height: 44)
            }
            .accessibilityLabel("الآية السابقة")

            Spacer()

            Button(action: audio.togglePause) {
                Group {
                    if audio.state == .loading {
                        ProgressView().tint(Color.Parchment).scaleEffect(1.3)
                    } else {
                        Image(systemName: audio.state == .playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 40))
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .frame(width: 64, height: 56)
            }
            .accessibilityLabel(audio.state == .playing ? "إيقاف مؤقت" : "تشغيل")

            Spacer()

            Button(action: audio.nextAyah) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 28))
                    .frame(width: 52, height: 44)
            }
            .accessibilityLabel("الآية التالية")

            Spacer()

            Button(action: audio.toggleRepeat) {
                Image(systemName: audio.isRepeating ? "repeat.1" : "repeat")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(audio.isRepeating ? Color.Lilac : Color.Parchment)
                    .frame(width: 52, height: 44)
            }
            .accessibilityLabel(audio.isRepeating ? "إيقاف تكرار الآية" : "تكرار الآية")
        }
        .buttonStyle(.plain)
    }

    // MARK: - تنسيق

    /// ٧٥ ثانية ← "١:١٥"
    private static func time(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let s = total % 60
        return "\((total / 60).arabicDigits):\(s < 10 ? "٠" : "")\(s.arabicDigits)"
    }

    private static func rateLabel(_ rate: Float) -> String {
        let text = rate == rate.rounded() ? String(Int(rate)) : String(format: "%g", rate)
        let arabic = String(text.map { c in
            c.wholeNumberValue.map { Character(Int($0).arabicDigits) } ?? (c == "." ? "٫" : c)
        })
        return arabic + "×"
    }
}

/// زر البث (AirPlay) الأصلي من آبل
private struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = UIColor(Color.Parchment)
        view.activeTintColor = UIColor(Color.Lilac)
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

#Preview {
    PlayerBar(audio: AudioPlayerViewModel())
        .padding()
        .background(Color.Moss)
}
