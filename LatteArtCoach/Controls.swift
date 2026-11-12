import SwiftUI
import CoreHaptics
import UIKit
import os

/// Dose, yield and shot time as three readouts over one thumbwheel. Pick a
/// readout, then spin the wheel: it follows your thumb, coasts when flicked
/// and lands on a step, clicking at every step (a firmer notch on each
/// labelled mark) and bumping at the ends. Tap the chosen number, or the
/// keyboard key, to type it instead. While the wheel moves only this control
/// redraws; the value is saved once it comes to rest.
struct ShotFields: View {
  @Binding var dose: Double?
  @Binding var yield: Double?
  @Binding var seconds: Double?
  @State private var field = Field.dose
  /// The value under the needle while the wheel moves.
  @State private var live: Double?
  @State private var typing = false
  @State private var draft = ""
  @FocusState private var focused: Bool

  enum Field: CaseIterable {
    case dose, yield, time
    var spec: ScrubSpec {
      switch self {
      case .dose: .dose
      case .yield: .yield
      case .time: .time
      }
    }
  }

  private func binding(_ f: Field) -> Binding<Double?> {
    switch f {
    case .dose: $dose
    case .yield: $yield
    case .time: $seconds
    }
  }

  var body: some View {
    let f = field
    VStack(spacing: 8) {
      HStack(spacing: 8) {
        ForEach(Field.allCases, id: \.self) { readout($0) }
      }
      HStack(spacing: 8) {
        Thumbwheel(spec: f.spec, value: binding(f).wrappedValue, live: $live) { binding(f).wrappedValue = $0 }
          .id(f)
        keyboardKey
      }
    }
    .sensoryFeedback(.selection, trigger: field)
  }

  private func readout(_ f: Field) -> some View {
    let spec = f.spec
    let selected = f == field
    let value = binding(f).wrappedValue
    let shown = selected ? (live ?? value) : value
    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    return VStack(spacing: 5) {
      Text(spec.name).eyebrow()
      if selected && typing {
        TextField(spec.format(value), text: $draft)
          .keyboardType(.decimalPad)
          .focused($focused)
          .multilineTextAlignment(.center)
          .font(.readout(28))
          .tint(Color.live)
          .onAppear { focused = true }
          .onSubmit(commitDraft)
          .onChange(of: focused) { _, now in if !now { commitDraft() } }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
          Text(spec.format(shown))
            .font(.readout(28))
            .foregroundStyle(shown == nil ? Color.faint : Color.ink)
            .contentTransition(live == nil ? .numericText(value: shown ?? 0) : .identity)
          Text(spec.unit).font(.ui(.footnote)).foregroundStyle(Color.pewter)
        }
      }
      // A brass caret under the readout the wheel is driving.
      Capsule().fill(selected ? Color.live : Color.clear).frame(width: 16, height: 2)
    }
    .padding(.top, 12)
    .padding(.bottom, 8)
    .frame(maxWidth: .infinity)
    .background(selected ? Color.surface : Color.well, in: shape)
    .overlay(shape.strokeBorder(selected ? Color.live.opacity(0.6) : Color.clear, lineWidth: 1))
    .contentShape(shape)
    .onTapGesture { selected ? startTyping() : select(f) }
    .animation(.snappy(duration: 0.2), value: selected)
    .accessibilityElement(children: selected && typing ? .contain : .ignore)
    .accessibilityLabel(spec.name)
    .accessibilityValue(value.map { "\(spec.format($0)) \(spec.unit)" } ?? "not set")
    .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    .accessibilityHint(selected ? "Tap to type" : "Tap to set with the wheel")
    .accessibilityAdjustableAction { direction in
      binding(f).wrappedValue = spec.clamp((value ?? spec.typical) + (direction == .increment ? spec.step : -spec.step))
    }
  }

  /// Types the chosen value instead of spinning it.
  private var keyboardKey: some View {
    Button {
      if typing { focused = false } else { startTyping() }
    } label: {
      Image(systemName: typing ? "checkmark" : "keyboard")
        .font(.system(size: 17, weight: .medium))
        .contentTransition(.symbolEffect(.replace))
        .foregroundStyle(typing ? Color.onPress : Color.ink)
        .frame(width: 52, height: Thumbwheel.height)
        .background(typing ? Color.press : Color.well, in: .rect(cornerRadius: 16, style: .continuous))
    }
    .buttonStyle(.press)
    .accessibilityLabel(typing ? "Done typing" : "Type the \(field.spec.name.lowercased())")
    .accessibilityIdentifier("type-shot")
  }

  private func select(_ f: Field) {
    if typing { commitDraft() }
    live = nil
    field = f
  }

  private func startTyping() {
    draft = binding(field).wrappedValue.map { field.spec.format($0) } ?? ""
    typing = true
  }

  private func commitDraft() {
    guard typing else { return }
    typing = false
    let cleaned = draft.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
    if let v = Double(cleaned) { binding(field).wrappedValue = field.spec.clamp(v) }
  }
}

struct ScrubSpec {
  let name: String, unit: String
  let range: ClosedRange<Double>, step: Double, typical: Double
  /// Points of wheel per step.
  let pointsPerStep: CGFloat
  /// Steps between labelled marks, each a firmer haptic notch.
  let majorEvery: Int

  static let dose = ScrubSpec(name: "Dose", unit: "g", range: 5...30, step: 0.1, typical: 18, pointsPerStep: 9, majorEvery: 10)
  static let yield = ScrubSpec(name: "Yield", unit: "g", range: 10...80, step: 0.5, typical: 36, pointsPerStep: 9, majorEvery: 4)
  static let time = ScrubSpec(name: "Time", unit: "s", range: 10...60, step: 1, typical: 28, pointsPerStep: 9, majorEvery: 5)

  func clamp(_ v: Double) -> Double {
    let stepped = ((v / step).rounded() * step * 1000).rounded() / 1000
    return min(max(stepped, range.lowerBound), range.upperBound)
  }
  func format(_ v: Double?) -> String {
    guard let v else { return "–" }
    return v.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0)))
  }
}

/// A ridged wheel seen side-on: marks crowd and fade toward its edges as
/// they turn away, under a fixed brass needle. Positions are in steps.
private struct Thumbwheel: View {
  static let height: CGFloat = 64
  let spec: ScrubSpec
  let value: Double?
  @Binding var live: Double?
  let commit: (Double) -> Void

  /// Where the wheel is while it moves; nil at rest on the value.
  @State private var position: Double?
  @State private var grabbed: Double?
  @State private var lastIndex: Double?
  @State private var pending = false
  @State private var motion = WheelMotion()
  @State private var detents = Detents()
  @MainActor private static var nudged = false
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var lo: Double { (spec.range.lowerBound / spec.step).rounded() }
  private var hi: Double { (spec.range.upperBound / spec.step).rounded() }
  private var rest: Double { ((value ?? spec.typical) / spec.step).rounded() }
  private var pos: Double { position ?? rest }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    Canvas { g, size in draw(in: &g, size: size) }
      .frame(height: Self.height)
      .background {
        shape.fill(Color.well)
          .overlay(LinearGradient(stops: [.init(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.16), location: 0),
                                          .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.7),
                                          .init(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.16), location: 1)],
                                  startPoint: .leading, endPoint: .trailing))
          .clipShape(shape)
      }
      .overlay(shape.strokeBorder(Color.idle.opacity(0.7)))
      .overlay {
        HStack {
          Image(systemName: "chevron.compact.left")
          Spacer()
          Image(systemName: "chevron.compact.right")
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(Color.faint)
        .padding(.horizontal, 7)
        .opacity(position == nil ? 0.8 : 0)
        .animation(.easeOut(duration: 0.2), value: position == nil)
        .allowsHitTesting(false)
      }
      .contentShape(shape)
      .gesture(
        DragGesture(minimumDistance: 1)
          .onChanged { drag in
            if grabbed == nil {
              motion.stop()
              grabbed = pos
              lastIndex = clamped(pos.rounded())
              pending = true
              Clicker.shared.wake()
            }
            move(to: rubberBand(grabbed! - drag.translation.width / spec.pointsPerStep))
          }
          .onEnded { drag in
            grabbed = nil
            release(velocity: -drag.velocity.width / spec.pointsPerStep)
          })
      .onAppear(perform: nudge)
      .onDisappear {
        motion.stop()
        if pending { commit(spec.clamp(clamped(pos.rounded()) * spec.step)) }
        live = nil
      }
      .accessibilityElement()
      .accessibilityLabel("\(spec.name) wheel")
      .accessibilityValue(value.map { "\(spec.format($0)) \(spec.unit)" } ?? "not set")
      .accessibilityIdentifier("shot-wheel")
      .accessibilityAdjustableAction { direction in
        commit(spec.clamp((value ?? spec.typical) + (direction == .increment ? spec.step : -spec.step)))
      }
  }

  private func clamped(_ index: Double) -> Double { min(max(index, lo), hi) }

  /// Past either end the wheel gives a little, then springs back.
  private func rubberBand(_ p: Double) -> Double {
    p < lo ? lo - (lo - p) * 0.3 : p > hi ? hi + (p - hi) * 0.3 : p
  }

  private func move(to p: Double) {
    position = p
    let index = clamped(p.rounded())
    guard index != lastIndex else { return }
    lastIndex = index
    live = spec.clamp(index * spec.step)
    detents.click(major: Int(index) % spec.majorEvery == 0, end: index == lo || index == hi)
  }

  /// Lets go: a flick coasts, slowing as it goes, and lands exactly on a
  /// step; a slow release just settles onto the nearest one.
  private func release(velocity v: Double) {
    let start = pos
    let friction = 2.6
    let flick = abs(v) > 6
    let target = clamped((start + (flick ? v / friction : 0)).rounded())
    let gap = target - start
    guard abs(gap) > 0.002 else { return land(on: target) }
    // Decay from the release speed so the wheel lands on `target` without a jump.
    let k = flick && gap * v > 0 ? min(v / gap, 40) : 14
    motion.run { t in
      let p = target - gap * exp(-k * t)
      if abs(target - p) < 0.5, pending { commitNow(target) }
      guard abs(target - p) > 0.004 else {
        land(on: target)
        return false
      }
      move(to: p)
      return true
    }
  }

  private func commitNow(_ index: Double) {
    pending = false
    commit(spec.clamp(index * spec.step))
  }

  private func land(on index: Double) {
    if pending { commitNow(index) }
    live = nil
    position = nil
    lastIndex = nil
  }

  /// Once a session, the wheel turns a little as it appears, so it reads
  /// as something that turns.
  private func nudge() {
    guard !Self.nudged, !reduceMotion else { return }
    Self.nudged = true
    let target = rest
    position = target + 2.5
    motion.run { t in
      let p = target + 2.5 * exp(-5 * t)
      guard p - target > 0.004 else {
        position = nil
        return false
      }
      position = p
      return true
    }
  }

  private func draw(in g: inout GraphicsContext, size: CGSize) {
    let mid = size.width / 2
    let radius = size.width / 2
    let p = pos
    let span = Int(radius * 1.6 / spec.pointsPerStep) + 1
    let centre = Int(p.rounded())
    let top: CGFloat = 10
    let half = spec.majorEvery % 2 == 0 ? spec.majorEvery / 2 : 0
    for i in (centre - span)...(centre + span) where Double(i) >= lo && Double(i) <= hi {
      let theta = (Double(i) - p) * spec.pointsPerStep / radius
      guard abs(theta) < 1.5 else { continue }
      let x = mid + radius * sin(theta)
      let depth = cos(theta)
      let major = i % spec.majorEvery == 0
      let length: CGFloat = major ? 17 : (half > 0 && i % half == 0) ? 11 : 7
      var tick = Path()
      tick.move(to: CGPoint(x: x, y: top))
      tick.addLine(to: CGPoint(x: x, y: top + length))
      var layer = g
      layer.opacity = pow(depth, 1.6)
      layer.stroke(tick, with: .color(major ? Color.ink.opacity(0.75) : Color.idleMajor),
                   lineWidth: (major ? 1.6 : 1) * (0.45 + 0.55 * depth))
      if major {
        layer.opacity = pow(depth, 2.4)
        let label = (Double(i) * spec.step).formatted(.number.precision(.fractionLength(0)))
        layer.draw(Text(label).font(.archivo(11, weight: 600, tabular: true)).foregroundStyle(Color.pewter),
                   at: CGPoint(x: x, y: top + length + 4), anchor: .top)
      }
    }
    // The needle: a brass hairline with a small pointer at the top.
    let brass = value == nil && position == nil ? Color.idleMajor : Color.live
    var needle = Path()
    needle.move(to: CGPoint(x: mid, y: 4))
    needle.addLine(to: CGPoint(x: mid, y: top + 22))
    g.stroke(needle, with: .color(brass), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    var pointer = Path()
    pointer.move(to: CGPoint(x: mid - 4.5, y: 2))
    pointer.addLine(to: CGPoint(x: mid + 4.5, y: 2))
    pointer.addLine(to: CGPoint(x: mid, y: 8))
    pointer.closeSubpath()
    g.fill(pointer, with: .color(brass))
  }
}

/// The wheel's clicks: a light tick per step (thinned out when it's
/// spinning fast), a firm notch on labelled marks, a thud at the ends.
private struct Detents {
  var last: CFTimeInterval = 0

  @MainActor mutating func click(major: Bool, end: Bool) {
    let now = CACurrentMediaTime()
    if end {
      Clicker.shared.play(intensity: 1, sharpness: 0.3)
    } else if major {
      Clicker.shared.play(intensity: 0.85, sharpness: 0.75)
    } else if now - last > 0.03 {
      Clicker.shared.play(intensity: 0.45, sharpness: 0.9)
    } else {
      return
    }
    last = now
  }
}

/// Short transient taps through Core Haptics: crisper than the system
/// presets, and it says why when it can't play.
@MainActor final class Clicker {
  static let shared = Clicker()
  private var engine: CHHapticEngine?
  private let log = Logger(subsystem: "com.nishantroy.latteartcoach", category: "haptics")

  func wake() {
    guard engine == nil else { return }
    let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    log.notice("haptics supported: \(supported)")
    guard supported else { return }
    do {
      let engine = try CHHapticEngine()
      engine.isAutoShutdownEnabled = true
      engine.playsHapticsOnly = true
      engine.resetHandler = { [weak engine] in try? engine?.start() }
      engine.stoppedHandler = { [log] reason in log.notice("haptic engine stopped: \(reason.rawValue)") }
      try engine.start()
      self.engine = engine
      log.notice("haptic engine started")
    } catch {
      log.error("haptic engine failed: \(error.localizedDescription)")
    }
  }

  func play(intensity: Float, sharpness: Float) {
    wake()
    guard let engine else { return }
    do {
      let event = CHHapticEvent(eventType: .hapticTransient, parameters: [
        CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
        CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
      ], relativeTime: 0)
      try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: [])).start(atTime: CHHapticTimeImmediate)
    } catch {
      log.error("haptic play failed: \(error.localizedDescription)")
      try? engine.start()
    }
  }
}

/// Runs a closure every display frame with the time since it started,
/// until the closure returns false.
@MainActor private final class WheelMotion: NSObject {
  private var link: CADisplayLink?
  private var frame: ((Double) -> Bool)?
  private var began: CFTimeInterval?

  func run(_ frame: @escaping (Double) -> Bool) {
    stop()
    self.frame = frame
    let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  @objc private func tick(_ link: CADisplayLink) {
    let began = self.began ?? link.timestamp
    self.began = began
    if frame?(link.targetTimestamp - began) == false { stop() }
  }

  func stop() {
    link?.invalidate()
    link = nil
    frame = nil
    began = nil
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
