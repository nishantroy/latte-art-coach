import SwiftUI

/// Dose, yield and shot time as three readouts. Drag sideways on a number
/// to scrub it (a tick at each step, a little ruler sliding under it), or
/// tap it to type. While scrubbing only that tile redraws; the value is
/// saved when you let go.
struct ShotFields: View {
  @Binding var dose: Double?
  @Binding var yield: Double?
  @Binding var seconds: Double?

  var body: some View {
    HStack(spacing: 8) {
      ScrubField(spec: .dose, value: $dose)
      ScrubField(spec: .yield, value: $yield)
      ScrubField(spec: .time, value: $seconds)
    }
  }
}

struct ScrubSpec {
  let name: String, unit: String
  let range: ClosedRange<Double>, step: Double, typical: Double
  /// Points of drag per step: small enough to cover the range in a few
  /// swipes, big enough to land on a value.
  let pointsPerStep: CGFloat

  static let dose = ScrubSpec(name: "Dose", unit: "g", range: 5...30, step: 0.1, typical: 18, pointsPerStep: 6)
  static let yield = ScrubSpec(name: "Yield", unit: "g", range: 10...80, step: 0.5, typical: 36, pointsPerStep: 7)
  static let time = ScrubSpec(name: "Time", unit: "s", range: 10...60, step: 1, typical: 28, pointsPerStep: 9)

  func clamp(_ v: Double) -> Double {
    min(max((v / step).rounded() * step, range.lowerBound), range.upperBound)
  }
  func format(_ v: Double?) -> String {
    guard let v else { return "–" }
    return v.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0)))
  }
}

private struct ScrubField: View {
  let spec: ScrubSpec
  @Binding var value: Double?
  @State private var scrubbing: Double?
  @State private var start: Double?
  @State private var typing = false
  @State private var draft = ""
  @FocusState private var focused: Bool

  private var shown: Double? { scrubbing ?? value }

  var body: some View {
    VStack(spacing: 6) {
      Text(spec.name).eyebrow()
      if typing {
        TextField(spec.format(value), text: $draft)
          .keyboardType(.decimalPad)
          .focused($focused)
          .multilineTextAlignment(.center)
          .font(.readout(30))
          .onSubmit(commitDraft)
          .onChange(of: focused) { _, now in if !now { commitDraft() } }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
          Text(spec.format(shown))
            .font(.readout(30))
            .foregroundStyle(shown == nil ? Color.faint : Color.ink)
            .contentTransition(.numericText(value: shown ?? 0))
          Text(spec.unit).font(.ui(.footnote)).foregroundStyle(Color.pewter)
        }
      }
      ruler
    }
    .padding(.top, 14)
    .padding(.bottom, 10)
    .frame(maxWidth: .infinity)
    .background {
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(scrubbing == nil ? Color.well : Color.surface)
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
          .strokeBorder(scrubbing == nil ? Color.clear : Color.live.opacity(0.7), lineWidth: 1))
    }
    .contentShape(.rect)
    .gesture(
      DragGesture(minimumDistance: 6)
        .onChanged { drag in
          let from = start ?? (value ?? spec.typical)
          if start == nil { start = from }
          let next = spec.clamp(from + Double((drag.translation.width / spec.pointsPerStep).rounded()) * spec.step)
          if next != scrubbing { scrubbing = next }
        }
        .onEnded { _ in
          if let scrubbing { value = scrubbing }
          scrubbing = nil
          start = nil
        })
    .onTapGesture {
      draft = value.map { spec.format($0) } ?? ""
      typing = true
      focused = true
    }
    .sensoryFeedback(.selection, trigger: scrubbing)
    .animation(.snappy(duration: 0.18), value: scrubbing == nil)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spec.name)
    .accessibilityValue(value.map { "\(spec.format($0)) \(spec.unit)" } ?? "not set")
    .accessibilityAdjustableAction { direction in
      value = spec.clamp((value ?? spec.typical) + (direction == .increment ? spec.step : -spec.step))
    }
  }

  /// A strip of ticks that slides with the value, so scrubbing feels like
  /// moving a scale under a needle.
  private var ruler: some View {
    Canvas { g, size in
      let v = shown ?? spec.typical
      let stepsShown = Int(size.width / spec.pointsPerStep) + 2
      let mid = size.width / 2
      let perMajor = spec.step < 1 ? Int((1 / spec.step).rounded()) : 5
      let centre = Int((v / spec.step).rounded())
      for k in -stepsShown / 2...stepsShown / 2 {
        let x = mid + CGFloat(k) * spec.pointsPerStep
        let major = (centre + k) % perMajor == 0
        var p = Path()
        p.move(to: CGPoint(x: x, y: size.height))
        p.addLine(to: CGPoint(x: x, y: size.height - (major ? 8 : 4)))
        let fade = 1 - abs(x - mid) / mid
        g.stroke(p, with: .color(Color.idleMajor.opacity(max(0, fade))), lineWidth: 1)
      }
      var needle = Path()
      needle.move(to: CGPoint(x: mid, y: 0)); needle.addLine(to: CGPoint(x: mid, y: size.height))
      g.stroke(needle, with: .color(shown == nil ? Color.idleMajor : Color.live), lineWidth: 2)
    }
    .frame(height: 12)
    .padding(.horizontal, 10)
  }

  private func commitDraft() {
    typing = false
    let cleaned = draft.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
    if cleaned.isEmpty { return }
    if let v = Double(cleaned) { value = spec.clamp(v) }
  }
}

/// A selectable capsule, for flavors, milk and other picks from a list:
/// recessed when off, the press color when chosen.
struct Chip: View {
  let text: String
  let selected: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(text)
        .font(.ui(.subheadline, selected ? .semibold : .regular))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .foregroundStyle(selected ? Color.onPress : Color.ink)
        .background(selected ? Color.press : Color.well, in: .capsule)
    }
    .buttonStyle(.press)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// Lays children out in rows, wrapping like words.
struct FlowLayout: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
    let height = rows.last.map { $0.y + $0.height } ?? 0
    return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for row in arrange(width: bounds.width, subviews: subviews) {
      var x = bounds.minX
      for i in row.indices {
        let size = subviews[i].sizeThatFits(.unspecified)
        subviews[i].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
        x += size.width + spacing
      }
    }
  }

  private func arrange(width: CGFloat, subviews: Subviews) -> [(indices: [Int], y: CGFloat, height: CGFloat, width: CGFloat)] {
    var rows: [(indices: [Int], y: CGFloat, height: CGFloat, width: CGFloat)] = []
    var current: [Int] = [], x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
    for (i, view) in subviews.enumerated() {
      let size = view.sizeThatFits(.unspecified)
      if !current.isEmpty, x + size.width > width {
        rows.append((current, y, height, x - spacing))
        y += height + spacing
        current = []; x = 0; height = 0
      }
      current.append(i)
      x += size.width + spacing
      height = max(height, size.height)
    }
    if !current.isEmpty { rows.append((current, y, height, x - spacing)) }
    return rows
  }
}
