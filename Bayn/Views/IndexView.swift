//
//  IndexView.swift
//  Bayn
//
//  Created by Renad Almuhaysini on 18/07/1448 AH.
//

import SwiftUI

struct IndexView: View {

    @State private var viewModel = IndexViewModel()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                title
                continueCard
                searchField
                surahList
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .background(Color.Parchment.ignoresSafeArea())
    }

    // MARK: - Title

    private var title: some View {
        Text("الفهرس")
            .appFont(.thmanyahBold, size: 34)
            .foregroundStyle(Color.Moss)
            .background(alignment: .trailing) {
                IndexTitleBurst()
                    .stroke(Color.Lilac.opacity(0.5), lineWidth: 1.2)
                    .frame(width: 70, height: 70)
                    .offset(x: 8, y: -12)
            }
            .overlay(alignment: .bottom) {
                IndexTitleUnderline()
                    .stroke(Color.Lilac, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(height: 16)
                    .padding(.horizontal, -12)
                    .offset(y: 18)
            }
            .padding(.top, 12)
            .padding(.bottom, 14)
    }

    // MARK: - Continue reading card

    private var continueCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("أكمل من حيث توقفت")
                    .appFont(.thmanyahRegular, size: 13)
                    .foregroundStyle(Color.Lilac)

                Text(viewModel.continueReading.title)
                    .appFont(.thmanyahBold, size: 22)
                    .foregroundStyle(Color.Parchment)

                Spacer(minLength: 14)

                Text(viewModel.continueReading.progress)
                    .appFont(.thmanyahMedium, size: 12)
                    .foregroundStyle(Color.Moss)
                    .frame(width: 124, height: 32)
                    .background(Capsule().fill(Color.Parchment))
            }

            Spacer()

            IndexOpenBook()
                .stroke(Color.Lilac, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                .frame(width: 112, height: 64)
        }
        .padding(20)
        .frame(height: 150)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.Fern)
                .shadow(color: Color.Moss.opacity(0.25), radius: 14, y: 8)
        )
        .overlay(alignment: .topTrailing) {
            Image(systemName: "moon")
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(Color.Lilac)
                .padding(18)
        }
        .overlay(alignment: .top) {
            Image(systemName: "sparkle")
                .font(.system(size: 12))
                .foregroundStyle(Color.Lilac)
                .offset(x: 30, y: 20)
        }
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "sparkle")
                .font(.system(size: 8))
                .foregroundStyle(Color.Lilac)
                .padding(20)
        }
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.Moss.opacity(0.45))
            TextField("البحث عن سورة", text: $viewModel.searchText)
                .appFont(.thmanyahRegular, size: 15)
                .foregroundStyle(Color.Moss)
        }
        .padding(.horizontal, 18)
        .frame(height: 48)
        .background(Capsule().fill(Color.Sage.opacity(0.55)))
    }

    // MARK: - Surah list

    private var surahList: some View {
        let surahs = viewModel.visibleSurahs

        return VStack(spacing: 0) {
            ForEach(surahs) { surah in
                IndexSurahRow(surah: surah)

                if surah.id != surahs.last?.id {
                    Rectangle()
                        .fill(Color.Sage)
                        .frame(height: 1)
                        .padding(.leading, 68)
                        .padding(.trailing, 16)
                }
            }
        }
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.Sage.opacity(0.55))
        )
    }
}

// MARK: - Row

private struct IndexSurahRow: View {
    let surah: Surah

    var body: some View {
        HStack(spacing: 14) {
            Text(surah.number.arabicDigits)
                .appFont(.thmanyahMedium, size: 14)
                .foregroundStyle(Color.Moss)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Color.Parchment))

            Text(surah.name)
                .appFont(.maqroo, size: 21)
                .foregroundStyle(Color.Moss)

            Spacer()

            Text("\(surah.ayahCount.arabicDigits) آية")
                .appFont(.thmanyahRegular, size: 12)
                .foregroundStyle(Color.Moss.opacity(0.5))
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
    }
}

// MARK: - Drawings

/// الشمس الخفيفة ورا العنوان
private struct IndexTitleBurst: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<26 {
            let a = CGFloat(i) / 26 * 2 * .pi
            let len = i.isMultiple(of: 2) ? r : r * 0.78
            p.move(to: CGPoint(x: c.x + cos(a) * r * 0.12, y: c.y + sin(a) * r * 0.12))
            p.addLine(to: CGPoint(x: c.x + cos(a) * len, y: c.y + sin(a) * len))
        }
        return p
    }
}

/// الخط المرسوم باليد تحت العنوان
private struct IndexTitleUnderline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.maxX, y: r.minY + 2))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.35),
                       control: CGPoint(x: r.midX, y: r.minY + r.height * 0.6))
        p.move(to: CGPoint(x: r.minX + r.width * 0.30, y: r.maxY - 4))
        p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.08, y: r.maxY),
                       control: CGPoint(x: r.minX + r.width * 0.18, y: r.maxY - 6))
        return p
    }
}

/// رسمة الكتاب المفتوح في الكرت
private struct IndexOpenBook: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.midX + x / 180 * r.width, y: r.minY + (y + 44) / 98 * r.height)
        }
        var p = Path()
        for s: CGFloat in [1, -1] {
            p.addLines([pt(0, -30), pt(s * 20, -40), pt(s * 48, -44), pt(s * 78, -36),
                        pt(s * 82, 38), pt(s * 52, 32), pt(s * 22, 36), pt(0, 46)])
        }
        p.move(to: pt(0, -30)); p.addLine(to: pt(0, 46))
        p.addLines([pt(-86, -30), pt(-90, 48), pt(-50, 42), pt(0, 54), pt(50, 42), pt(90, 48), pt(86, -30)])
        for i in 0..<4 {
            let y = CGFloat(-22 + i * 14)
            p.addLines([pt(12, y), pt(32, y - 4), pt(64, y - 3)])
            p.addLines([pt(-12, y), pt(-32, y - 4), pt(-56 + CGFloat(i % 2) * 10, y - 3)])
        }
        return p
    }
}

#Preview {
    IndexView()
        .environment(\.layoutDirection, .rightToLeft)
}
