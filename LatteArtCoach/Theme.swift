import CoreText
import SwiftUI
import UIKit

// MARK: - Color

/// Midnight & Brass. One system, two lights:
/// - live (brass): something measured or happening now: a lit scale, the
///   score arc, a needle, a trend. Also tappable text, in a shade that reads.
/// - press: the filled control you press: porcelain on midnight, ink on glaze.
/// - porcelain: what you touch: thumbs, knobs, the cup. Same in both modes.
/// - ground / surface / well: the room, the cards in it, the recesses.
///
/// The old names (milk, card, crema, measure, espresso, thumb) are kept as the
/// roles they always had, so every screen follows the palette.
extension Color {
  /// The page. Midnight in the dark, glaze in the light.
  static let ground = Color(light: 0xF2F0EB, dark: 0x0B1020)
  /// Cards and sheets on the page.
  static let surface = Color(light: 0xFFFFFF, dark: 0x151C30)
  /// Recessed tracks behind switches, meters and dials.
  static let well = Color(light: 0xE4E1DA, dark: 0x070B16)
  /// Text and glyphs.
  static let ink = Color(light: 0x111A2E, dark: 0xEEF0F6)
  /// Secondary text (5:1 or better on both grounds).
  static let pewter = Color(light: 0x5F677A, dark: 0x8F97AD)
  /// Tertiary text: timestamps, inactive tabs (4.5:1 or better).
  static let faint = Color(light: 0x676D7E, dark: 0x7D86A0)
  /// Live: lit scales, arcs, dots. Deeper on porcelain so graphics hold 3:1.
  static let live = Color(light: 0xA8823A, dark: 0xD9B46C)
  /// Brass for text and tappable labels: deep enough to read on white.
  static let liveText = Color(light: 0x8A6A2C, dark: 0xD9B46C)
  /// The filled primary control, and the text on it.
  static let press = Color(light: 0x111A2E, dark: 0xF1EEE9)
  static let onPress = Color(light: 0xF2F0EB, dark: 0x0B1020)
  /// Porcelain: knobs, thumbs and the cup. Identical in both modes.
  static let porcelain = Color(light: 0xF1EEE9, dark: 0xF1EEE9)
  static let porcelainEdge = Color(light: 0xD6D0C7, dark: 0xCFC8BE)
  /// Weak readings: ember in the dark, brick in the light. Always paired
  /// with a ▼ so it never relies on color alone.
  static let weak = Color(light: 0xB5453A, dark: 0xE07A63)
  /// Idle scale ticks and empty meter segments.
  static let idle = Color(light: 0xDCD8D0, dark: 0x232B42)
  static let idleMajor = Color(light: 0xA9ADB8, dark: 0x47506A)

  // The roles the screens were written against.
  static let milk = ground
  static let card = surface
  static let espresso = ink
  static let crema = liveText
  static let measure = live
  static let thumb = porcelain

  init(light: UInt32, dark: UInt32) {
    self.init(uiColor: UIColor { traits in UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light) })
  }
}

extension UIColor {
  convenience init(hex: UInt32) {
    self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
              blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}

/// The porcelain of a knob or thumb: lit from the upper left.
struct PorcelainFill: View {
  var body: some View {
    RadialGradient(colors: [.white, .porcelain, .porcelainEdge], center: UnitPoint(x: 0.4, y: 0.25),
                   startRadius: 0, endRadius: 60)
  }
}

// MARK: - Type

/// Archivo, one variable family: wide (125%) and bold for titles, light and
/// tabular for readouts, wide caps for labels, normal width for reading.
enum Archivo {
  private static let weightAxis = 0x7767_6874  // 'wght'
  private static let widthAxis = 0x7764_7468   // 'wdth'

  /// Registers the bundled font for this process. Call once at launch.
  static func register() {
    guard let url = Bundle.main.url(forResource: "Archivo", withExtension: "ttf") else { return }
    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
  }

  static func uiFont(size: CGFloat, weight: CGFloat, width: CGFloat, tabular: Bool = false) -> UIFont {
    var attributes: [UIFontDescriptor.AttributeName: Any] = [
      .family: "Archivo",
      UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [weightAxis: weight, widthAxis: width],
    ]
    if tabular {
      attributes[.featureSettings] = [[UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                                       UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector]]
    }
    return UIFont(descriptor: UIFontDescriptor(fontAttributes: attributes), size: size)
  }
}

extension Font.TextStyle {
  /// The base size Dynamic Type scales from, and the UIKit style it follows.
  fileprivate var base: (size: CGFloat, ui: UIFont.TextStyle) {
    switch self {
    case .largeTitle: (34, .largeTitle)
    case .title: (28, .title1)
    case .title2: (22, .title2)
    case .title3: (20, .title3)
    case .headline: (17, .headline)
    case .body: (17, .body)
    case .callout: (16, .callout)
    case .subheadline: (15, .subheadline)
    case .footnote: (13, .footnote)
    case .caption: (12, .caption1)
    case .caption2: (11, .caption2)
    @unknown default: (17, .body)
    }
  }
}

extension Font.Weight {
  fileprivate var axis: CGFloat {
    switch self {
    case .ultraLight: 100
    case .thin: 200
    case .light: 300
    case .regular: 400
    case .medium: 500
    case .semibold: 600
    case .bold: 700
    case .heavy: 800
    case .black: 900
    default: 400
    }
  }
}

extension Font {
  /// Archivo at a size that follows Dynamic Type for `style`.
  static func archivo(_ size: CGFloat, weight: CGFloat = 400, width: CGFloat = 100,
                      relativeTo style: Font.TextStyle = .body, tabular: Bool = false) -> Font {
    let scaled = UIFontMetrics(forTextStyle: style.base.ui).scaledValue(for: size)
    return Font(Archivo.uiFont(size: scaled, weight: weight, width: width, tabular: tabular) as CTFont)
  }

  /// Reading and UI text: Archivo at normal width.
  static func ui(_ style: Font.TextStyle, _ weight: Font.Weight = .regular, tabular: Bool = false) -> Font {
    archivo(style.base.size, weight: weight.axis, width: 100, relativeTo: style, tabular: tabular)
  }

  /// Titles: Archivo stretched to 125%, bold. The app's voice.
  static func display(_ style: Font.TextStyle) -> Font {
    archivo(style.base.size, weight: 700, width: 125, relativeTo: style)
  }

  /// Numbers in rows and stats: tabular, so they line up and don't jitter.
  static func number(_ size: CGFloat) -> Font { archivo(size, weight: 600, relativeTo: .body, tabular: true) }

  /// Big instrument readouts (the score, a rating, a dose): light and large.
  static func readout(_ size: CGFloat) -> Font { archivo(size, weight: 200, relativeTo: .largeTitle, tabular: true) }

  /// Small wide caps for labels on instruments ("DOSE", "NEXT POUR").
  static var label: Font { archivo(11, weight: 600, width: 112, relativeTo: .caption2) }
}

extension View {
  /// The standard surface for a section: a card on the page.
  func card() -> some View { modifier(CardSurface()) }

  /// A small wide-caps label above a value or a group ("DOSE", "NEXT POUR").
  func eyebrow() -> some View {
    font(.label).textCase(.uppercase).tracking(1.6).foregroundStyle(Color.pewter)
  }
}

private struct CardSurface: ViewModifier {
  @Environment(\.colorScheme) private var scheme

  func body(content: Content) -> some View {
    content
      .padding(18)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .fill(Color.surface)
          .shadow(color: Color(red: 17 / 255, green: 26 / 255, blue: 46 / 255).opacity(scheme == .dark ? 0 : 0.07),
                  radius: 18, y: 8)
      }
      // In the dark there's no shadow to lift a card; a faint top edge does it.
      .overlay {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .strokeBorder(LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.07 : 0), .clear],
                                       startPoint: .top, endPoint: .bottom))
      }
  }
}

// MARK: - Motion

extension Animation {
  /// The app's one motion curve for state changes: quick, no bounce.
  static let settle = Animation.smooth(duration: 0.35)
  /// For a thumb sliding under a finger: fast, with a hint of follow-through.
  static let glide = Animation.snappy(duration: 0.28, extraBounce: 0.04)
  /// Things settling like milk into espresso: a soft spring.
  static let pour = Animation.spring(duration: 0.9, bounce: 0.12)
}

/// Custom tappable surfaces: they give under the finger, like a system button.
struct PressStyle: ButtonStyle {
  var scale: CGFloat = 0.96
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
      .opacity(configuration.isPressed ? 0.85 : 1)
      .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
  }
}

extension ButtonStyle where Self == PressStyle {
  static var press: PressStyle { PressStyle() }
  /// For large cards, where 0.96 would move the edges too far.
  static var pressCard: PressStyle { PressStyle(scale: 0.985) }
}

/// The app's main action: a full-width capsule in the press color.
struct PrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.archivo(16, weight: 700, width: 112, relativeTo: .headline))
      .foregroundStyle(isEnabled ? Color.onPress : Color.faint)
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(isEnabled ? Color.press : Color.surface, in: .capsule)
      .contentShape(.capsule)
      .scaleEffect(configuration.isPressed ? 0.97 : 1)
      .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
      .animation(.settle, value: isEnabled)
  }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
  static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

// MARK: - Controls

/// A 0–1 bar for a measured part of the score: brass, or ember when weak.
/// Fills in when it appears.
struct Meter: View {
  let value: Double
  @State private var shown = 0.0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.idle)
        Capsule()
          .fill(value >= 0.5 ? Color.live : Color.weak)
          .frame(width: max(3, proxy.size.width * min(max(shown, 0), 1)))
      }
    }
    .frame(height: 3)
    .onAppear {
      if reduceMotion { shown = value } else { withAnimation(.smooth(duration: 0.7).delay(0.1)) { shown = value } }
    }
    .onChange(of: value) { withAnimation(.settle) { shown = value } }
    .accessibilityHidden(true)
  }
}

/// A detent switch: options in a recessed well, the chosen one on a porcelain
/// thumb that glides to it. Tap an option, or drag across to scrub; each
/// change ticks.
struct SlidingPicker<Value: Hashable, Label: View>: View {
  let options: [Value]
  @Binding var selection: Value?
  /// Tapping the chosen option again clears it.
  var allowsNone = false
  /// Kept for call sites that marked a value the user gives (a rating).
  var accent = false
  var identifier: ((Value) -> String)?
  @ViewBuilder let label: (Value, Bool) -> Label
  @Namespace private var thumb
  @State private var width: CGFloat = 0

  init(options: [Value], selection: Binding<Value?>, allowsNone: Bool = false, accent: Bool = false,
       identifier: ((Value) -> String)? = nil, @ViewBuilder label: @escaping (Value, Bool) -> Label) {
    self.options = options
    self._selection = selection
    self.allowsNone = allowsNone
    self.accent = accent
    self.identifier = identifier
    self.label = label
  }

  var body: some View {
    HStack(spacing: 0) {
      ForEach(options, id: \.self) { option in
        let on = option == selection
        Button {
          withAnimation(.glide) { selection = on && allowsNone ? nil : option }
        } label: {
          label(option, on)
            .frame(maxWidth: .infinity, minHeight: 40)
            .padding(.vertical, 2)
            // Ink on porcelain in both modes: the thumb is the same porcelain.
            .foregroundStyle(on ? Color(light: 0x111A2E, dark: 0x111A2E) : Color.pewter)
            .background {
              if on {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                  .fill(LinearGradient(colors: [.white, .porcelain], startPoint: .top, endPoint: .bottom))
                  .shadow(color: .black.opacity(0.28), radius: 5, y: 3)
                  .matchedGeometryEffect(id: "thumb", in: thumb)
              }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(identifier?(option) ?? "")
      }
    }
    .padding(4)
    .background {
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(Color.well)
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)  // reads as recessed against the card
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.idle.opacity(0.6)))
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    .simultaneousGesture(
      DragGesture(minimumDistance: 8).onChanged { drag in
        guard width > 0, !options.isEmpty else { return }
        let index = Int((drag.location.x / width * CGFloat(options.count)).rounded(.down))
        let option = options[min(max(index, 0), options.count - 1)]
        if option != selection { withAnimation(.glide) { selection = option } }
      })
    .sensoryFeedback(.selection, trigger: selection)
  }
}

extension SlidingPicker {
  /// For a choice that always has a value.
  init(options: [Value], selection: Binding<Value>, identifier: ((Value) -> String)? = nil,
       @ViewBuilder label: @escaping (Value, Bool) -> Label) {
    self.init(options: options, selection: Binding<Value?>(get: { selection.wrappedValue }, set: { if let v = $0 { selection.wrappedValue = v } }),
              identifier: identifier, label: label)
  }
}
