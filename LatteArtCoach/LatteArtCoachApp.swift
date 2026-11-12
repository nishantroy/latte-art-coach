import SwiftData
import SwiftUI

@main
struct LatteArtCoachApp: App {
  init() {
    Archivo.register()
    Self.styleNavigationBars()
    // UI tests start from a fresh install's state.
    if ProcessInfo.processInfo.arguments.contains("-uitest") {
      UserDefaults.standard.removeObject(forKey: "pattern")
      UserDefaults.standard.removeObject(forKey: "historyPattern")
    }
  }

  var body: some Scene {
    WindowGroup {
      ContentView()
        .font(.ui(.body))
        .foregroundStyle(Color.ink)
    }
    // UI tests start from an empty history that isn't saved.
    .modelContainer(for: [Pour.self, Bean.self], inMemory: ProcessInfo.processInfo.arguments.contains("-uitest"))
  }

  /// Titles in the app's wide Archivo, in ink.
  @MainActor private static func styleNavigationBars() {
    let ink = UIColor(Color.ink)
    let large = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: Archivo.uiFont(size: 32, weight: 700, width: 125))
    let inline = UIFontMetrics(forTextStyle: .headline).scaledFont(for: Archivo.uiFont(size: 16, weight: 700, width: 118))
    UINavigationBar.appearance().largeTitleTextAttributes = [.font: large, .foregroundColor: ink]
    UINavigationBar.appearance().titleTextAttributes = [.font: inline, .foregroundColor: ink]
  }
}
