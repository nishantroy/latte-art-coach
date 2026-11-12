import LatteCore
import SwiftUI

/// The 1–10 rating as a straight detent slider under a big readout. Drag
/// anywhere along the track (a tick at each number) or tap a number; the
/// track fills in brass up to the rating. While dragging only the slider
/// redraws, and the rating is saved when you let go. Tapping the current
/// number clears it.
struct RatingDial: View {
  @Binding var rating: Int?
  var showsReadout = true
  /// The rating under the finger while dragging.
  @State private var dragging: Int?

  private var shown: Int? { dragging ?? rating }

  var body: some View {
    VStack(spacing: 18) {
      if showsReadout { RatingReadout(rating: shown) }
      GeometryReader { proxy in
        let w = proxy.size.width
        let inset: CGFloat = 17
        let x = { (n: Int) in inset + (w - 2 * inset) * CGFloat(n - 1) / 9 }
        ZStack(alignment: .topLeading) {
          // The recessed track, its brass fill, a notch at each number.
          Capsule().fill(Color.well)
            .overlay(Capsule().strokeBorder(Color.idle.opacity(0.6)))
            .frame(width: w, height: 12)
            .position(x: w / 2, y: 17)
          if let shown {
            Capsule().fill(Color.live)
              .frame(width: x(shown) - inset + 6, height: 4)
              .shadow(color: Color.live.opacity(0.6), radius: 4)
              .position(x: inset - 3 + (x(shown) - inset + 6) / 2, y: 17)
          }
          ForEach(1...10, id: \.self) { n in
            Circle().fill(shown.map { n <= $0 } ?? false ? Color.live : Color.idleMajor)
              .frame(width: 4, height: 4)
              .position(x: x(n), y: 17)
          }
          if let shown {
            Circle()
              .fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.28),
                                   startRadius: 0, endRadius: 20))
              .frame(width: dragging == nil ? 30 : 34, height: dragging == nil ? 30 : 34)
              .shadow(color: .black.opacity(0.5), radius: 5, y: 3)
              .position(x: x(shown), y: 17)
              .animation(.glide, value: shown)
          }
          ForEach(1...10, id: \.self) { n in
            Button {
              withAnimation(.glide) { rating = rating == n ? nil : n }
            } label: {
              Text("\(n)")
                .font(.archivo(13, weight: 600, relativeTo: .caption, tabular: true))
                .foregroundStyle(n == shown ? Color.liveText : Color.faint)
                .frame(width: 32, height: 34)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .position(x: x(n), y: 52)
            .accessibilityIdentifier("rating-\(n)")
            .accessibilityLabel("\(n)")
            .accessibilityAddTraits(n == rating ? .isSelected : [])
          }
        }
        .contentShape(.rect)
        .gesture(
          DragGesture(minimumDistance: 3)
            .onChanged { drag in
              let n = min(10, max(1, Int(((drag.location.x - inset) / (w - 2 * inset) * 9).rounded()) + 1))
              if n != dragging { dragging = n }
            }
            .onEnded { _ in
              if let dragging { rating = dragging }
              dragging = nil
            })
      }
      .frame(height: 70)
    }
    .onChange(of: shown) { _, now in
      guard now != nil else { return }
      Clicker.shared.play(intensity: now == 10 || now == 1 ? 0.9 : 0.55, sharpness: 0.8)
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Your rating")
    .accessibilityValue(rating.map { "\($0) out of 10" } ?? "not rated")
    .accessibilityAdjustableAction { direction in
      let now = rating ?? 5
      rating = min(10, max(1, now + (direction == .increment ? 1 : -1)))
    }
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
