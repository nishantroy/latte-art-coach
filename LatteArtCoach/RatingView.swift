import LatteCore
import SwiftUI

/// The 1–10 rating as a half-moon dial: drag the porcelain bead along the
/// arc (a tick at each number) or tap a number. The arc lights in brass up to
/// the rating; the big readout in the middle says it, with a word for it.
/// Tapping the current rating clears it.
struct RatingDial: View {
  @Binding var rating: Int?
  var showsReadout = true
  @State private var dragging = false

  private static let start = 180.0, step = 20.0   // 1 at the left, 10 at the right

  var body: some View {
    GeometryReader { proxy in
      let w = proxy.size.width
      let r = w / 2 - 34
      let c = CGPoint(x: w / 2, y: r + 34)
      ZStack {
        // The recessed track, then the brass arc lit up to the rating.
        Arc(center: c, radius: r, from: Self.start, to: 360)
          .stroke(Color.well, style: StrokeStyle(lineWidth: 18, lineCap: .round))
        Arc(center: c, radius: r, from: Self.start, to: 360)
          .stroke(Color.idle.opacity(0.5), style: StrokeStyle(lineWidth: 18, lineCap: .round))
          .blendMode(.plusLighter).opacity(0.25)
        if let rating {
          Arc(center: c, radius: r, from: Self.start, to: angle(rating))
            .stroke(Color.live, style: StrokeStyle(lineWidth: 8, lineCap: .round))
            .shadow(color: Color.live.opacity(0.6), radius: 6)
        }
        ForEach(1...10, id: \.self) { n in
          let p = point(c, r + 26, angle(n))
          Button {
            withAnimation(.glide) { rating = rating == n ? nil : n }
          } label: {
            Text("\(n)")
              .font(.archivo(12, weight: 600, relativeTo: .caption, tabular: true))
              .foregroundStyle(n == rating ? Color.liveText : (rating.map { n < $0 } ?? false) ? Color.pewter : Color.faint)
              .frame(width: 34, height: 34)
              .contentShape(.circle)
          }
          .buttonStyle(.plain)
          .position(p)
          .accessibilityIdentifier("rating-\(n)")
          .accessibilityLabel("\(n)")
          .accessibilityAddTraits(n == rating ? .isSelected : [])
        }
        if let rating {
          Circle()
            .fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.28),
                                 startRadius: 0, endRadius: 20))
            .frame(width: dragging ? 34 : 30, height: dragging ? 34 : 30)
            .shadow(color: .black.opacity(0.5), radius: 5, y: 3)
            .position(point(c, r, angle(rating)))
            .allowsHitTesting(false)
        }
        if showsReadout {
          RatingReadout(rating: rating)
            .position(x: c.x, y: c.y - r * 0.38)
            .allowsHitTesting(false)
        }
      }
      .contentShape(.rect)
      .gesture(
        DragGesture(minimumDistance: 4)
          .onChanged { drag in
            dragging = true
            let n = value(at: drag.location, center: c)
            if n != rating { withAnimation(.glide) { rating = n } }
          }
          .onEnded { _ in withAnimation(.glide) { dragging = false } })
    }
    .aspectRatio(2.0 / 1.18, contentMode: .fit)
    .sensoryFeedback(.selection, trigger: rating)
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Your rating")
    .accessibilityValue(rating.map { "\($0) out of 10" } ?? "not rated")
    .accessibilityAdjustableAction { direction in
      let now = rating ?? 5
      rating = min(10, max(1, now + (direction == .increment ? 1 : -1)))
    }
  }

  private func angle(_ n: Int) -> Double { Self.start + Double(n - 1) * Self.step }

  private func point(_ c: CGPoint, _ r: CGFloat, _ degrees: Double) -> CGPoint {
    let a = degrees * .pi / 180
    return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
  }

  /// The number nearest the finger, by its angle round the dial.
  private func value(at p: CGPoint, center c: CGPoint) -> Int {
    let a = atan2(p.y - c.y, p.x - c.x) * 180 / .pi   // -180…180, negative above
    let degrees = p.y > c.y ? (p.x < c.x ? 180 : 360) : (a < 0 ? a + 360 : a)
    return min(10, max(1, Int(((degrees - Self.start) / Self.step).rounded()) + 1))
  }
}

private struct Arc: Shape {
  let center: CGPoint, radius: CGFloat, from: Double, to: Double
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.addArc(center: center, radius: radius, startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
    return p
  }
}

/// Kept for call sites: the dial without the readout's surroundings.
struct RatingRow: View {
  @Binding var rating: Int?
  var body: some View { RatingDial(rating: $rating) }
}

/// The big number in the dial, with a word for it.
struct RatingReadout: View {
  let rating: Int?

  var body: some View {
    VStack(spacing: 4) {
      Text(rating.map(String.init) ?? "–")
        .font(.readout(80))
        .contentTransition(.numericText(value: Double(rating ?? 0)))
        .foregroundStyle(rating == nil ? Color.faint : Color.ink)
      Text(Self.word(rating))
        .font(.label).tracking(1.6).textCase(.uppercase)
        .foregroundStyle(rating == nil ? Color.pewter : Color.liveText)
    }
    .animation(.glide, value: rating)
    .accessibilityHidden(true)
  }

  static func word(_ rating: Int?) -> String {
    guard let rating else { return "Slide to rate" }
    switch rating {
    case ...3: return "Needs work"
    case 4...5: return "Okay"
    case 6...7: return "Good"
    case 8...9: return "Great"
    default: return "Perfect"
    }
  }
}

/// Before the score is shown: the photo and "Rate it first."
/// Rating first keeps the user's opinion independent of the app's number,
/// which is what makes ratings useful for tuning the score.
struct RateFirstView: View {
  let photo: UIImage
  let analysis: PourAnalysis
  @Bindable var pour: Pour
  let onReveal: () -> Void

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        PourPhotoView(photo: photo, analysis: analysis, showOverlay: false)
          .frame(maxHeight: 300)
          .frame(maxWidth: .infinity)
          .clipShape(.rect(cornerRadius: 28, style: .continuous))
          .overlay(alignment: .topLeading) {
            Text("Score hidden").font(.label).tracking(1.4).textCase(.uppercase)
              .padding(.horizontal, 10).padding(.vertical, 7)
              .background(.black.opacity(0.6), in: .rect(cornerRadius: 10))
              .foregroundStyle(.white)
              .padding(14)
          }
          .shadow(color: .black.opacity(0.35), radius: 20, y: 12)
        Text("Rate it first.")
          .font(.display(.title2))
          .padding(.top, 24)
        Text("Your call before the app's. It tunes the scoring.")
          .font(.ui(.subheadline))
          .foregroundStyle(Color.pewter)
          .padding(.top, 6)
        RatingDial(rating: $pour.rating)
          .padding(.top, 14)
        VStack(spacing: 2) {
          Button(action: onReveal) {
            Text(pour.rating == nil ? "Rate it to see the score" : "Reveal the score")
          }
          .buttonStyle(.primary)
          .disabled(pour.rating == nil)
          .accessibilityIdentifier("reveal")
          Button("Skip rating", action: onReveal)
            .font(.label).tracking(1.4).textCase(.uppercase)
            .foregroundStyle(Color.faint)
            .frame(minHeight: 44)
        }
        .padding(.top, 12)
      }
      .padding(.horizontal, 22)
      .padding(.vertical, 12)
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(Color.ground)
    .onChange(of: pour.rating) { try? pour.modelContext?.save() }
  }
}
