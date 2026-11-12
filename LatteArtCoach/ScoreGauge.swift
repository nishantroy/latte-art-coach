import SwiftUI

/// The score as a cup filling: a porcelain cup on a 270° scale. When it
/// appears, crema rises to the score while the scale's ticks light in brass
/// as it passes them; the number sits on the crema.
struct ScoreGauge: View {
  let score: Int
  @State private var fill: Double = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  nonisolated static let start = 135.0, sweep = 270.0

  var body: some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      let cup = side * 0.80
      ZStack {
        Ticks(fraction: 1).stroke(Color.idle, lineWidth: 1.1)
        Ticks(fraction: 1, majorOnly: true).stroke(Color.idleMajor, lineWidth: 1.8)
        Ticks(fraction: fill).stroke(Color.live.opacity(0.55), lineWidth: 1.1)
        Ticks(fraction: fill, majorOnly: true).stroke(Color.live, lineWidth: 1.8)
        ZStack {
          Circle()
            .fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.28),
                                 startRadius: 0, endRadius: cup * 0.62))
            .shadow(color: .black.opacity(0.5), radius: cup * 0.08, y: cup * 0.07)
          ZStack {
            Color(light: 0x2A1F19, dark: 0x2A1F19)
            if reduceMotion {
              Crema(level: fill, phase: 0)
            } else {
              TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                Crema(level: fill, phase: context.date.timeIntervalSinceReferenceDate / 3.2)
              }
            }
          }
          .clipShape(.circle)
          .overlay(Circle().strokeBorder(.black.opacity(0.3), lineWidth: 3).blur(radius: 1.5))
          .padding(cup * 0.06)
          VStack(spacing: 2) {
            Text("\(score)")
              .font(.readout(cup * 0.34))
              .contentTransition(.numericText(value: Double(score)))
              .accessibilityIdentifier("overall-score")
            Text("of 100").font(.label).tracking(1.6).textCase(.uppercase).opacity(0.85)
          }
          .foregroundStyle(Color(light: 0xFFF8EE, dark: 0xFFF8EE))
          .shadow(color: Color(light: 0x281206, dark: 0x281206).opacity(0.5), radius: 8, y: 2)
        }
        .frame(width: cup, height: cup)
      }
      .frame(width: side, height: side)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .aspectRatio(1, contentMode: .fit)
    .onAppear { reveal() }
    .onChange(of: score) { reveal() }
    .sensoryFeedback(.success, trigger: score)
    .accessibilityElement(children: .contain)
  }

  private func reveal() {
    let target = Double(score) / 100
    guard !reduceMotion else { fill = target; return }
    fill = 0
    withAnimation(.spring(duration: 1.2, bounce: 0.1)) { fill = target }
  }
}

/// The scale: 61 ticks over 270°, longer every tenth, drawn up to `fraction`.
private struct Ticks: Shape {
  var fraction: Double
  var majorOnly = false
  var animatableData: Double {
    get { fraction }
    set { fraction = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let r = min(rect.width, rect.height) / 2, c = CGPoint(x: rect.midX, y: rect.midY)
    var p = Path()
    for i in 0...60 where Double(i) / 60 <= fraction + 1e-6 {
      let major = i % 6 == 0
      guard major == majorOnly else { continue }
      let a = (ScoreGauge.start + ScoreGauge.sweep * Double(i) / 60) * .pi / 180
      let inner = r - (major ? r * 0.075 : r * 0.045)
      p.move(to: CGPoint(x: c.x + inner * cos(a), y: c.y + inner * sin(a)))
      p.addLine(to: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
    }
    return p
  }
}

/// Crema filling a cup to `level` (0–1 of its height), its surface a slow
/// wave drifting with `phase`, lighter at the top like real crema.
private struct Crema: View {
  var level: Double
  var phase: Double

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let surface = size.height * (1 - level)
      ZStack {
        WaveFill(surface: surface, amplitude: size.height * 0.022, phase: phase)
          .fill(LinearGradient(colors: [Color(light: 0xF0B074, dark: 0xF0B074), Color(light: 0xC9783C, dark: 0xC9783C),
                                        Color(light: 0x5A2E14, dark: 0x5A2E14)],
                               startPoint: UnitPoint(x: 0.5, y: max(0, 1 - level)), endPoint: .bottom))
        WaveFill(surface: surface, amplitude: size.height * 0.022, phase: phase, edgeOnly: true)
          .stroke(Color(light: 0xFFE3C4, dark: 0xFFE3C4).opacity(0.55), lineWidth: 1.5)
      }
    }
  }
}

private struct WaveFill: Shape {
  var surface: CGFloat
  var amplitude: CGFloat
  var phase: Double
  var edgeOnly = false
  /// The surface rises with the score's animation; the drift follows time.
  var animatableData: CGFloat {
    get { surface }
    set { surface = newValue }
  }

  func path(in rect: CGRect) -> Path {
    var p = Path()
    let steps = 48
    for i in 0...steps {
      let x = rect.width * CGFloat(i) / CGFloat(steps)
      let y = surface + amplitude * sin(Double(i) / Double(steps) * 2 * .pi * 1.5 + phase * 2 * .pi)
      i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    if !edgeOnly {
      p.addLine(to: CGPoint(x: rect.width, y: rect.height))
      p.addLine(to: CGPoint(x: 0, y: rect.height))
      p.closeSubpath()
    }
    return p
  }
}
