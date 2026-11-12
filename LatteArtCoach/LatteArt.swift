import LatteCore
import SwiftUI

/// Latte art drawn from real pours, in a 100×100 box whose crema is the
/// circle of radius 50 around (50, 50). Each drawing is a list of groups in
/// the order they're poured, so it can be animated the way it's made: the
/// last group is the pull-through.
enum LatteArt {
  struct Group {
    let path: Path
    /// Where the group grows from, as a unit point in the 100×100 box: the
    /// bottom middle of a poured layer, the top of a pull-through.
    let anchor: UnitPoint
  }

  /// The pour, group by group. `small` swaps in a simpler rosetta that stays
  /// crisp at picker sizes.
  static func groups(for pattern: Pattern, small: Bool = false) -> [Group] {
    switch pattern {
    case .heart: heart
    case .tulip: tulip
    case .rosetta: small ? rosettaSmall : rosetta
    }
  }

  /// The whole drawing as one shape.
  static func path(for pattern: Pattern, small: Bool = false) -> Path {
    var all = Path()
    for group in groups(for: pattern, small: small) { all.addPath(group.path) }
    return all
  }

  private static let heart = build(heartData)
  private static let tulip = build(tulipData)
  private static let rosetta = build(rosettaData)
  private static let rosettaSmall = build(rosettaSmallData)

  private static func build(_ data: [[String]]) -> [Group] {
    data.enumerated().map { index, strings in
      var path = Path()
      for d in strings { path.addPath(parse(d)) }
      let box = path.boundingRect
      let isPull = index == data.count - 1 && data.count > 2
      let anchor = UnitPoint(x: box.midX / 100, y: (isPull ? box.minY : box.maxY) / 100)
      return Group(path: path, anchor: anchor)
    }
  }

  /// Absolute SVG path data: M, L, Q, C and Z, which is all the drawings use.
  static func parse(_ d: String) -> Path {
    var path = Path()
    var numbers: [CGFloat] = []
    var command: Character?
    func flush() {
      guard let command else { return }
      var n = numbers[...]
      func take() -> CGPoint? {
        guard n.count >= 2 else { return nil }
        let p = CGPoint(x: n.removeFirst(), y: n.removeFirst())
        return p
      }
      switch command {
      case "M":
        if let p = take() { path.move(to: p) }
        while let p = take() { path.addLine(to: p) }
      case "L":
        while let p = take() { path.addLine(to: p) }
      case "Q":
        while n.count >= 4, let c = take(), let p = take() { path.addQuadCurve(to: p, control: c) }
      case "C":
        while n.count >= 6, let c1 = take(), let c2 = take(), let p = take() { path.addCurve(to: p, control1: c1, control2: c2) }
      case "Z", "z":
        path.closeSubpath()
      default:
        break
      }
    }
    var token = ""
    func endNumber() {
      if let v = Double(token) { numbers.append(CGFloat(v)) }
      token = ""
    }
    for ch in d {
      if ch.isLetter {
        endNumber(); flush()
        command = ch; numbers = []
      } else if ch == " " || ch == "," {
        endNumber()
      } else if ch == "-" && !token.isEmpty {
        endNumber(); token = "-"
      } else {
        token.append(ch)
      }
    }
    endNumber(); flush()
    return path
  }
}

/// A pattern's art fitted to a frame (its own bounds, not the cup's), in
/// the current foreground style: for glyphs in pickers and labels.
struct LatteArtShape: Shape {
  let pattern: Pattern
  var small = false

  func path(in rect: CGRect) -> Path {
    let art = LatteArt.path(for: pattern, small: small)
    let box = art.boundingRect
    let s = min(rect.width / box.width, rect.height / box.height)
    return art
      .applying(CGAffineTransform(translationX: -box.midX, y: -box.midY))
      .applying(CGAffineTransform(scaleX: s, y: s))
      .applying(CGAffineTransform(translationX: rect.midX, y: rect.midY))
  }
}
