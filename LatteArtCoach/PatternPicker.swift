import LatteCore
import SwiftUI

/// The cup from straight above: a porcelain rim, crema darkening toward the
/// edge, and the pattern poured in milk with a soft fringe where the white
/// meets the crema. The home screen's hero and the scoring card's.
///
/// - `pour`: plays the pour when the pattern changes, and the first time a
///   pouring cup appears each session: each layer lands and pushes outward,
///   the head forms, then the stem pulls through.
/// - `steam`: three faint wisps drifting up off the cup.
/// - `scale`: a faint instrument scale round the rim, with a lit mark at the top.
struct CupHero: View {
  let pattern: Pattern
  var pour = false
  var steam = false
  var scale = false
  @State private var poured = true
  /// The pour on appearing plays once a session, so it doesn't repeat every
  /// time you come back to the tab.
  @MainActor private static var pouredThisSession = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      let cup = scale ? side * 0.82 : side
      ZStack {
        if scale { Bezel().stroke(Color.idleMajor, lineWidth: 1).frame(width: side, height: side) }
        if scale {
          Circle().fill(Color.live).frame(width: 7, height: 7)
            .shadow(color: Color.live, radius: 5)
            .offset(y: -side / 2 + 3)
        }
        ZStack {
          // Porcelain rim, lit from above, standing off the ground.
          Circle()
            .fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.28),
                                 startRadius: 0, endRadius: cup * 0.62))
            .shadow(color: .black.opacity(0.45), radius: cup * 0.08, y: cup * 0.07)
          // The crema, darker toward the edge, with a shadow under the rim.
          Circle()
            .fill(RadialGradient(colors: [Color(light: 0xF0B074, dark: 0xF0B074), Color(light: 0xC9783C, dark: 0xC9783C),
                                          Color(light: 0x7A421F, dark: 0x7A421F), Color(light: 0x4C2812, dark: 0x4C2812)],
                                 center: UnitPoint(x: 0.48, y: 0.44), startRadius: 0, endRadius: cup * 0.43))
            .overlay(Circle().strokeBorder(.black.opacity(0.28), lineWidth: cup * 0.012).blur(radius: cup * 0.008))
            .padding(cup * 0.07)
          art(size: cup * 0.86)
          if steam && !reduceMotion { Steam().frame(width: cup * 0.6, height: cup * 0.75).offset(y: -cup * 0.12) }
        }
        .frame(width: cup, height: cup)
      }
      .frame(width: side, height: side)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .aspectRatio(1, contentMode: .fit)
    .onAppear {
      guard pour, !Self.pouredThisSession else { return }
      Self.pouredThisSession = true
      replay()
    }
    .onChange(of: pattern) { if pour { replay() } }
    .accessibilityHidden(true)
  }

  /// The pattern, group by group, each with its own entrance.
  private func art(size: CGFloat) -> some View {
    let groups = LatteArt.groups(for: pattern)
    return ZStack {
      ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
        let isPull = index == groups.count - 1 && groups.count > 2
        let milk = ArtShape(path: group.path)
        ZStack {
          // The fringe where milk bleeds into crema.
          milk.fill(Color(light: 0xEDBE8C, dark: 0xEDBE8C)).blur(radius: size * 0.006).opacity(0.7)
          milk.fill(Color(light: 0xFBF5EC, dark: 0xFBF5EC))
        }
        .scaleEffect(x: poured ? 1 : (isPull ? 1 : 0.6), y: poured ? 1 : (isPull ? 0 : 0.6), anchor: group.anchor)
        .opacity(poured ? 1 : 0)
        .animation(reduceMotion ? nil : .pour.delay(Double(index) * 0.18), value: poured)
      }
    }
    .frame(width: size, height: size)
    .id(pattern)
  }

  private func replay() {
    guard !reduceMotion else { poured = true; return }
    var t = Transaction(); t.disablesAnimations = true
    withTransaction(t) { poured = false }
    DispatchQueue.main.async { poured = true }
  }
}

/// A path in the 100×100 art box, scaled to fit.
private struct ArtShape: Shape {
  let path: Path
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height) / 100
    return path.applying(CGAffineTransform(translationX: rect.midX - 50 * s, y: rect.midY - 50 * s).scaledBy(x: s, y: s))
  }
}

/// The faint scale round the cup: a tick every 6°, longer every 30°.
private struct Bezel: Shape {
  func path(in rect: CGRect) -> Path {
    let r = min(rect.width, rect.height) / 2, c = CGPoint(x: rect.midX, y: rect.midY)
    var p = Path()
    for i in 0..<60 {
      let a = Double(i) / 60 * 2 * .pi - .pi / 2
      let inner = r - (i % 5 == 0 ? r * 0.075 : r * 0.04)
      p.move(to: CGPoint(x: c.x + inner * cos(a), y: c.y + inner * sin(a)))
      p.addLine(to: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
    }
    return p
  }
}

/// Three faint wisps drifting up off the cup and fading: slow, ambient,
/// never more than about 30% opaque.
private struct Steam: View {
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
      let t = context.date.timeIntervalSinceReferenceDate
      Canvas { g, size in
        for i in 0..<3 {
          let period = 5.4
          let phase = ((t + Double(i) * 1.8).truncatingRemainder(dividingBy: period)) / period
          let opacity = phase < 0.25 ? phase / 0.25 * 0.3 : (1 - phase) / 0.75 * 0.3
          let x = size.width * (0.3 + 0.2 * Double(i))
          let rise = size.height * 0.25 * phase
          var p = Path()
          let base = size.height * 0.95 - rise
          p.move(to: CGPoint(x: x, y: base))
          p.addCurve(to: CGPoint(x: x + 4, y: base - size.height * 0.6),
                     control1: CGPoint(x: x - 14, y: base - size.height * 0.2),
                     control2: CGPoint(x: x + 16, y: base - size.height * 0.4))
          g.stroke(p, with: .color(.white.opacity(opacity)), style: StrokeStyle(lineWidth: 9 - Double(i), lineCap: .round))
        }
      }
      .blur(radius: 4)
    }
    .allowsHitTesting(false)
  }
}

/// The capture button: a porcelain disc in a ring of the press color.
struct Shutter: View {
  var symbol: String?

  var body: some View {
    ZStack {
      Circle().strokeBorder(Color.ink.opacity(0.9), lineWidth: 2).frame(width: 84, height: 84)
      Circle().fill(RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.28),
                                   startRadius: 0, endRadius: 46))
        .frame(width: 70, height: 70)
        .shadow(color: .black.opacity(0.4), radius: 6, y: 4)
      if let symbol {
        Image(systemName: symbol).font(.title2.weight(.semibold)).foregroundStyle(Color(light: 0x111A2E, dark: 0x111A2E))
      }
    }
    .contentShape(.circle)
  }
}

/// A pattern's drawing as a glyph, in the current foreground style.
struct PatternGlyph: View {
  let pattern: Pattern

  var body: some View {
    LatteArtShape(pattern: pattern, small: true)
      .accessibilityHidden(true)
  }
}
