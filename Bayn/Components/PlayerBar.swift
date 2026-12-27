//
//  PlayerBar.swift
//  Bayn
//
//  شريط القارئ فوق التاب بار: اسم القارئ، إيقاف مؤقت، إغلاق، وخط تقدم السورة
//

import SwiftUI

struct PlayerBar: View {

    var audio: AudioPlayerViewModel

    var body: some View {
        HStack(spacing: 16) {

            // اسم القارئ: الضغط عليه يفتح قائمة القراء
            Button {
                audio.isReciterPickerPresented = true
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(audio.reciter.name)
                            .font(.custom("thmanyahsans-Medium", size: 22))
                            .foregroundStyle(.white)
                        // السهم يوضح إن فيه قائمة قراء
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color("Highlight"))
                    }
                    Text(audio.statusText)
                        .font(.custom("thmanyahsans-Regular", size: 12))
                        .foregroundStyle(Color("Highlight"))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Button(action: audio.togglePause) {
                Group {
                    if audio.state == .loading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: audio.state == .playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 22))
                    }
                }
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            Button(action: audio.stop) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 32, height: 44)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .frame(height: 76)
        .background(Capsule().fill(Color.Fern))
        .overlay(alignment: .top) {
            Image(systemName: "sparkle")
                .font(.system(size: 11))
                .foregroundStyle(Color("Highlight"))
                .padding(.top, 9)
        }
        .overlay(alignment: .bottom) {
            // خط تقدم السورة: يمشي من اليمين لليسار
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(Color("Highlight"))
                        .frame(width: geo.size.width * audio.progress)
                }
            }
            .frame(height: 3)
            .padding(.horizontal, 40)
            .padding(.bottom, 9)
            .animation(.linear(duration: 0.1), value: audio.progress)
        }
        .shadow(color: .black.opacity(0.15), radius: 16, y: 6)
    }
}
