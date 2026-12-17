import XCTest

/// Andamento con dati finti: servizi, salute media e toni più usati.
final class TrendsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTrendsShowsServicesHealthAndTones() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "trends"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Servizi della settimana"].waitForExistence(timeout: 5))
        app.buttons["Settimana"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Salute media delle clienti"].exists)

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Toni più usati"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Horo AI conta solo i servizi che registri con una formula."].exists)
    }
}
