//
//  ReciterPicker.swift
//  Bayn
//
//  قائمة القراء (تطلع لما يضغط على اسم القارئ في شريط التشغيل)
//

import SwiftUI

/// قائمة القراء
struct ReciterPicker: View {

    var audio: AudioPlayerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("القارئ")
                    .font(.custom(FontChoice.shared.resolve("thmanyahsans-Bold"), size: 20))
                    .foregroundStyle(Color("Font"))
                    .padding(.bottom, 4)

                ForEach(Reciter.all) { reciter in
                    let isOn = reciter == audio.reciter
                    Button {
                        audio.choose(reciter)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(reciter.name)
                                    .font(.custom(FontChoice.shared.resolve("thmanyahsans-Medium"), size: 17))
                                Text(reciter.style)
                                    .font(.custom(FontChoice.shared.resolve("thmanyahsans-Regular"), size: 13))
                                    .opacity(0.6)
                            }
                            Spacer()
                            if isOn {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Color.accent)
                            }
                        }
                        .foregroundStyle(Color("Font"))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(isOn ? Color("Highlight").opacity(0.35) : Color("Secondary").opacity(0.6))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
    }
}
