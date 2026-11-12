import LatteCore
import SwiftUI

struct ResultView: View {
  let photo: UIImage
  let analysis: PourAnalysis
  /// The saved pour, for the user's rating and drink log.
  let pour: Pour?
  let onRescore: (Pattern) -> Void
  /// Re-scores with a hand-placed cup outline; nil goes back to automatic.
  let onAdjustCup: (LatteCore.Ellipse?) -> Void
  /// Nil when showing a pour from history.
  let onAgain: (() -> Void)?
  @State private var showOverlay = true
  @State private var adjustingCup = false
  @State private var editingRating = false
  @State private var showingDetails = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        scoreHeader
        tiles
        if let looks = resemblance {
          Button { onRescore(looks) } label: {
            Label("This reads more like a \(looks.noun). Score it as one", systemImage: "arrow.triangle.2.circlepath")
              .font(.ui(.subheadline))
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.pressCard)
          .foregroundStyle(Color.liveText)
          .card()
          .accessibilityIdentifier("resemblance-note")
        }
        CoachingSection(analysis: analysis, pour: pour).card()
        measured.card()
        if let pour {
          DrinkLogCard(pour: pour).card()
          DialInCard(pour: pour, contrast: analysis.score.components[.contrast] ?? 1)
        }
        details.card()
        if let onAgain {
          Button(action: onAgain) {
            Label("Pour another", systemImage: "camera")
          }
          .buttonStyle(.primary)
          .padding(.top, 8)
          .accessibilityIdentifier("pour-another")
        }
      }
      .padding(.horizontal, 18)
      .padding(.bottom, 18)
    }
    .background(Color.ground)
    .sheet(isPresented: $adjustingCup) {
      CupAdjustView(photo: photo, analysis: analysis, isManual: pour?.manualCup != nil) { cup in onAdjustCup(cup) }
    }
    .sheet(isPresented: $editingRating) {
      if let pour {
        RatingDial(rating: Binding(get: { pour.rating }, set: { pour.rating = $0; try? pour.modelContext?.save() }))
          .padding(.horizontal, 24)
          .padding(.top, 28)
          .presentationDetents([.height(300)])
          .presentationBackground(Color.ground)
      }
    }
  }

  /// The cup filling to the score, the verdict, and your rating as a chip.
  private var scoreHeader: some View {
    VStack(spacing: 8) {
      ScoreGauge(score: analysis.score.overall).frame(width: 250, height: 250)
      Text(verdict).font(.display(.title3))
      if let pour {
        Button { editingRating = true } label: {
          let words = pour.rating.map { "You rated it \($0)/10" } ?? "Add your rating"
          Text(words)
            .font(.label).tracking(1.4).textCase(.uppercase)
            .accessibilityLabel(words)
            .foregroundStyle(Color.pewter)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color.surface, in: .capsule)
        }
        .buttonStyle(.press)
        .accessibilityIdentifier("your-rating")
      }
    }
    .frame(maxWidth: .infinity)
  }

  /// One tile per part of the score: a big light number, its name, a thin
  /// brass bar; ember and a ▼ when it's weak.
  private var tiles: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
      ForEach(PourScore.Component.allCases, id: \.self) { component in
        let value = analysis.score.components[component] ?? 0
        let weak = value < 0.5
        VStack(alignment: .leading, spacing: 5) {
          HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text("\(Int((value * 100).rounded()))").font(.readout(30))
            if weak { Text("▼").font(.ui(.caption2)) }
          }
          .foregroundStyle(weak ? Color.weak : Color.ink)
          Text(component.shortLabel(for: analysis.pattern)).font(.ui(.caption)).foregroundStyle(Color.pewter)
            .lineLimit(1).minimumScaleFactor(0.8)
          Meter(value: value).padding(.top, 3)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: .rect(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(component.label(for: analysis.pattern)) \(Int((value * 100).rounded()))\(weak ? ", weak" : "")")
      }
    }
  }

  /// The photo with what was measured drawn over it; tap to toggle.
  private var measured: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("What was measured").eyebrow()
        Spacer()
        Image(systemName: showOverlay ? "eye.fill" : "eye.slash.fill")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Color.pewter)
      }
      PourPhotoView(photo: photo, analysis: analysis, showOverlay: showOverlay)
        .clipShape(.rect(cornerRadius: 18, style: .continuous))
        .onTapGesture { withAnimation(.settle) { showOverlay.toggle() } }
        .sensoryFeedback(.selection, trigger: showOverlay)
        .accessibilityLabel("Photo of your pour, tap to toggle the overlay")
    }
  }

  private var verdict: String {
    switch analysis.score.overall {
    case 90...: "Excellent \(analysis.pattern.noun)"
    case 80..<90: "Good \(analysis.pattern.noun)"
    case 65..<80: "Getting there"
    default: "Keep practicing"
    }
  }

  /// A clearly different pattern than the one being scored, e.g. tulip
  /// stacks that came out as rosetta leaves.
  private var resemblance: Pattern? {
    guard let looks = analysis.resembles, looks != analysis.pattern else { return nil }
    return looks
  }

  /// The breakdown and the rarely used controls, folded away.
  private var details: some View {
    DisclosureGroup(isExpanded: $showingDetails.animation(.settle)) {
      VStack(alignment: .leading, spacing: 14) {
        VStack(alignment: .leading, spacing: 8) {
          Text("Scored as").eyebrow()
          SlidingPicker(options: Pattern.allCases,
                        selection: Binding(get: { analysis.pattern }, set: { if $0 != analysis.pattern { onRescore($0) } })) { option, _ in
            Text(option.displayName).font(.ui(.subheadline, .semibold))
          }
          .accessibilityIdentifier("scored-as")
        }
        Button { adjustingCup = true } label: {
          Label("Cup outline wrong? Adjust it", systemImage: "circle.dashed").font(.ui(.subheadline))
        }
        .tint(.crema)
        .accessibilityIdentifier("adjust-cup")
        Text("Analyzed on this iPhone in \(analysis.duration.formatted(.units(allowed: [.milliseconds])))")
          .font(.ui(.caption))
          .foregroundStyle(Color.pewter)
          .accessibilityIdentifier("analysis-duration")
      }
      .padding(.top, 10)
    } label: {
      Text("Scoring").font(.display(.headline)).foregroundStyle(Color.ink)
    }
    .tint(.crema)
    .accessibilityIdentifier("score-details")
  }
}

extension PourScore.Component {
  /// Short enough for a tile.
  func shortLabel(for pattern: Pattern) -> String {
    switch self {
    case .texture: "Texture"
    case .definition:
      switch pattern {
      case .heart: "Shape"
      case .tulip: "Stacks"
      case .rosetta: "Leaves"
      }
    default: label(for: pattern)
    }
  }

  func label(for pattern: Pattern) -> String {
    switch self {
    case .centering: "Centering"
    case .symmetry: "Symmetry"
    case .contrast: "Contrast"
    case .proportion: "Size"
    case .texture: "Milk texture"
    case .definition:
      switch pattern {
      case .heart: "Heart shape"
      case .tulip: "Tulip stacks"
      case .rosetta: "Leaves"
      }
    }
  }
}

/// The foam the analysis found, in the app's amber "measured" color.
struct FoamTint: View {
  let mask: CGImage
  var body: some View {
    Color.measure.opacity(0.75).mask { Image(decorative: mask, scale: 1).resizable() }
  }
}

/// The photo cropped around the cup, with the foam mask, cup outline and
/// pattern axis drawn over it.
struct PourPhotoView: View {
  let photo: UIImage
  let analysis: PourAnalysis
  let showOverlay: Bool

  var body: some View {
    let crop = cropRect
    GeometryReader { proxy in
      let scale = proxy.size.width / crop.width
      ZStack(alignment: .topLeading) {
        imageLayer(Image(uiImage: photo).resizable(), crop: crop, scale: scale)
        if showOverlay, let overlay = analysis.foamOverlay.makeCGImage() {
          imageLayer(FoamTint(mask: overlay), crop: crop, scale: scale)
            .transition(.opacity)
        }
        if showOverlay {
          Canvas { context, _ in
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (x - crop.minX) * scale, y: (y - crop.minY) * scale) }
            let e = analysis.cup
            var outline = Path()
            for step in 0...120 {
              let t = Double(step) / 120 * 2 * .pi
              let q = e.point(unitX: cos(t), unitY: sin(t))
              step == 0 ? outline.move(to: p(q.x, q.y)) : outline.addLine(to: p(q.x, q.y))
            }
            context.stroke(outline, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            var axis = Path()
            axis.move(to: p(analysis.stem.x, analysis.stem.y))
            axis.addLine(to: p(analysis.tip.x, analysis.tip.y))
            // White on a dark edge: it reads over the amber foam and the crema alike.
            context.stroke(axis, with: .color(.black.opacity(0.3)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            context.stroke(axis, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            let tip = p(analysis.tip.x, analysis.tip.y)
            context.fill(Path(ellipseIn: CGRect(x: tip.x - 5.5, y: tip.y - 5.5, width: 11, height: 11)), with: .color(.black.opacity(0.3)))
            context.fill(Path(ellipseIn: CGRect(x: tip.x - 4, y: tip.y - 4, width: 8, height: 8)), with: .color(.white))
          }
          .transition(.opacity)
        }
      }
      // The layers are larger than the view; pin them to the top-left so the
      // offsets above line the crop up exactly (the default would center them).
      .frame(width: proxy.size.width, height: proxy.size.width, alignment: .topLeading)
      .clipped()
    }
    .aspectRatio(1, contentMode: .fit)
    .clipShape(.rect(cornerRadius: 16))
  }

  /// A square around the cup, in analysis-image pixels.
  private var cropRect: CGRect {
    let e = analysis.cup
    let side = min(Double(min(analysis.imageWidth, analysis.imageHeight)), e.semiMajor * 2.3)
    let x = min(max(0, e.centerX - side / 2), Double(analysis.imageWidth) - side)
    let y = min(max(0, e.centerY - side / 2), Double(analysis.imageHeight) - side)
    return CGRect(x: x, y: y, width: side, height: side)
  }

  /// Draws an image that spans the analysis frame, shifted so `crop` fills the view.
  private func imageLayer(_ image: some View, crop: CGRect, scale: Double) -> some View {
    image
      .frame(width: Double(analysis.imageWidth) * scale, height: Double(analysis.imageHeight) * scale)
      .offset(x: -crop.minX * scale, y: -crop.minY * scale)
  }
}
