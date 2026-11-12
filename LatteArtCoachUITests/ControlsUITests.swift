import XCTest

/// The tactile controls do what they show: scrubbing the dose tile sets
/// the dose.
@MainActor
final class ControlsUITests: XCTestCase {
  func testScrubbingSetsTheDose() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-uitest"]
    app.launch()
    let choose = app.buttons["Choose a photo"]
    XCTAssertTrue(choose.waitForExistence(timeout: 15))
    choose.tap()
    let photos = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'"))
    XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 60))
    sleep(1)
    let screen = app.windows.firstMatch.frame
    let newest = try XCTUnwrap(photos.allElementsBoundByIndex
      .filter { $0.frame.width > 20 && screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
      .min { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) })
    newest.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(app.buttons["rating-7"].waitForExistence(timeout: 30))
    app.buttons["reveal"].tap()  // "Skip" isn't needed: reveal is enabled once rated
    if !app.staticTexts["overall-score"].waitForExistence(timeout: 3) {
      app.buttons["rating-7"].tap()
      app.buttons["reveal"].tap()
    }
    let card = app.buttons["drink-card"]
    for _ in 0..<8 where !card.isHittable { app.swipeUp() }
    card.tap()

    let dose = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Dose'")).firstMatch
    XCTAssertTrue(dose.waitForExistence(timeout: 5))
    print("DOSE frame \(dose.frame) value \(String(describing: dose.value))")
    XCTAssertEqual(dose.value as? String, "not set")
    // Scrub the dose: drag its tile 60 pt to the right, about eight
    // 0.1 g steps up from the 18 g starting point.
    dose.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
      .press(forDuration: 0.05, thenDragTo: dose.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).withOffset(CGVector(dx: 60, dy: 0)))
    sleep(1)
    print("DOSE after drag \(String(describing: dose.value))")
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.lifetime = .keepAlways
    add(shot)
    let value = try XCTUnwrap(dose.value as? String)
    XCTAssertNotEqual(value, "not set", "Scrubbing didn't set the dose")
    let grams = Double(value.split(separator: " ").first ?? "") ?? 0
    XCTAssertGreaterThan(grams, 18, "Scrubbing right should raise the dose above 18 g; got \(value)")
  }
}
