import SwiftUI

/// Dose, yield and shot time on one porcelain knob. Pick which with the
/// chips below it; turn the knob (drag round it) to set the value, with a
/// tick at every step on a brass-lit scale. While turning, only the knob
/// redraws; the value is saved once, when you let go.
struct ShotKnob: View {
  @Binding var dose: Double?
  @Binding var yield: Double?
  @Binding var seconds: Double?

  enum Field: String, CaseIterable, Identifiable {
    case dose = "Dose", yield = "Yield", time = "Time"
    var id: String { rawValue }
    var unit: String { self == .time ? "s" : "g" }
    var word: String { self == .time ? "seconds" : "grams" }
    var range: ClosedRange<Double> {
      switch self {
      case .dose: 14...24
      case .yield: 20...60
      case .time: 15...45
      }
    }
    var step: Double {
      switch self {
      case .dose: 0.1
      case .yield: 0.5
      case .time: 1
      }
    }
    var typical: Double {
      switch self {
      case .dose: 18
      case .yield: 36
      case .time: 28
      }
    }
    /// A labelled tick every this many units.
    var labelEvery: Double {
      switch self {
      case .dose: 2
      case .yield: 10
      case .time: 5
      }
    }
  }

  @State private var field: Field = .dose
  /// The value under the finger while turning; nil when not turning.
  @State private var turning: Double?

  private static let start = 135.0, sweep = 270.0

  var body: some View {
    VStack(spacing: 18) {
      knob.frame(width: 264, height: 264)
      HStack(spacing: 8) {
        ForEach(Field.allCases) { f in chip(f) }
      }
    }
    .frame(maxWidth: .infinity)
  }

  private func binding(_ f: Field) -> Binding<Double?> {
    switch f {
    case .dose: $dose
    case .yield: $yield
    case .time: $seconds
    }
  }

  private func text(_ v: Double?, _ f: Field) -> String {
    guard let v else { return "–" }
    return v.formatted(.number.precision(.fractionLength(f.step < 1 ? 1 : 0)))
  }

  private var knob: some View {
    let f = field
    let saved = binding(f).wrappedValue
    let shown = turning ?? saved
    let frac = ((shown ?? f.typical) - f.range.lowerBound) / (f.range.upperBound - f.range.lowerBound)
    return GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      let c = CGPoint(x: side / 2, y: side / 2)
      ZStack {
        KnobTicks(fraction: 1).stroke(Color.idle, lineWidth: 1.1)
        KnobTicks(fraction: 1, majorOnly: true).stroke(Color.idleMajor, lineWidth: 1.8)
        if shown != nil {
          KnobTicks(fraction: frac).stroke(Color.live.opacity(0.55), lineWidth: 1.1)
          KnobTicks(fraction: frac, majorOnly: true).stroke(Color.live, lineWidth: 1.8)
        }
        ForEach(labels(f), id: \.self) { v in
          let a = (Self.start + Self.sweep * (v - f.range.lowerBound) / (f.range.upperBound - f.range.lowerBound)) * .pi / 180
          let r = side / 2 - 22
          Text(v.formatted(.number.precision(.fractionLength(0))))
            .font(.archivo(10, weight: 600, relativeTo: .caption2, tabular: true))
            .foregroundStyle(shown.map { v <= $0 } ?? false ? Color.pewter : Color.faint)
            .position(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
        // The porcelain knob, with its brass mark pointing at the value.
        ZStack {
          Circle()
            .fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.38, y: 0.26),
                                 startRadius: 0, endRadius: side * 0.36))
            .shadow(color: .black.opacity(0.55), radius: 14, y: 12)
          let ma = (Self.start + Self.sweep * frac) * .pi / 180
          Circle().fill(Color.live).frame(width: 9, height: 9)
            .shadow(color: Color.live, radius: shown == nil ? 0 : 4)
            .opacity(shown == nil ? 0.4 : 1)
            .offset(x: side * 0.25 * cos(ma), y: side * 0.25 * sin(ma))
          VStack(spacing: 0) {
            Text(f.rawValue).font(.label).tracking(1.6).textCase(.uppercase).foregroundStyle(Color(light: 0x6A6E7A, dark: 0x6A6E7A))
            Text(text(shown, f))
              .font(.readout(44))
              .foregroundStyle(Color(light: 0x111A2E, dark: 0x111A2E))
              .contentTransition(.numericText(value: shown ?? 0))
            Text(f.word).font(.ui(.footnote)).foregroundStyle(Color(light: 0x6A6E7A, dark: 0x6A6E7A))
          }
        }
        .frame(width: side * 0.64, height: side * 0.64)
        .position(c)
      }
      .contentShape(.circle)
      .gesture(
        DragGesture(minimumDistance: 2)
          .onChanged { drag in
            let a = atan2(drag.location.y - c.y, drag.location.x - c.x) * 180 / .pi
            var deg = a < 0 ? a + 360 : a                       // 0…360, clockwise from east
            if deg < Self.start - 45 / 2 { deg += 360 }            // the gap at the bottom splits evenly
            let t = min(max((deg - Self.start) / Self.sweep, 0), 1)
            let raw = f.range.lowerBound + t * (f.range.upperBound - f.range.lowerBound)
            let v = (raw / f.step).rounded() * f.step
            if v != turning { turning = v }
          }
          .onEnded { _ in
            if let turning { binding(f).wrappedValue = turning }
            turning = nil
          })
    }
    .sensoryFeedback(.selection, trigger: turning)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(f.rawValue)
    .accessibilityValue(saved.map { "\(text($0, f)) \(f.unit)" } ?? "not set")
    .accessibilityAdjustableAction { direction in
      let now = saved ?? f.typical
      let next = min(max(now + (direction == .increment ? f.step : -f.step), f.range.lowerBound), f.range.upperBound)
      binding(f).wrappedValue = (next / f.step).rounded() * f.step
    }
  }

  private func labels(_ f: Field) -> [Double] {
    stride(from: f.range.lowerBound, through: f.range.upperBound, by: f.labelEvery).map { $0 }
  }

  private func chip(_ f: Field) -> some View {
    let on = f == field
    let v = binding(f).wrappedValue
    return Button {
      withAnimation(.glide) { field = f }
    } label: {
      VStack(spacing: 3) {
        Text(f.rawValue).font(.label).tracking(1.4).textCase(.uppercase)
          .foregroundStyle(on ? Color(light: 0x5F677A, dark: 0x5F677A) : Color.pewter)
        Text(v.map { "\(text($0, f)) \(f.unit)" } ?? "–")
          .font(.archivo(17, weight: 500, relativeTo: .body, tabular: true))
          .foregroundStyle(on ? Color(light: 0x111A2E, dark: 0x111A2E) : Color.ink)
      }
      .frame(maxWidth: .infinity, minHeight: 58)
      .background {
        if on {
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(LinearGradient(colors: [.white, .porcelain], startPoint: .top, endPoint: .bottom))
            .shadow(color: .black.opacity(0.35), radius: 7, y: 4)
        } else {
          RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.well)
        }
      }
    }
    .buttonStyle(.press)
    .accessibilityLabel("\(f.rawValue), \(v.map { "\(text($0, f)) \(f.unit)" } ?? "not set")")
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// The knob's scale: 51 ticks over 270°, longer every fifth, up to `fraction`.
private struct KnobTicks: Shape {
  var fraction: Double
  var majorOnly = false
  var animatableData: Double {
    get { fraction }
    set { fraction = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let r = min(rect.width, rect.height) / 2 - 34, c = CGPoint(x: rect.midX, y: rect.midY)
    var p = Path()
    for i in 0...50 where Double(i) / 50 <= fraction + 1e-6 {
      let major = i % 5 == 0
      guard major == majorOnly else { continue }
      let a = (135 + 270 * Double(i) / 50) * .pi / 180
      let inner = r - (major ? 12 : 7)
      p.move(to: CGPoint(x: c.x + inner * cos(a), y: c.y + inner * sin(a)))
      p.addLine(to: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
    }
    return p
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
