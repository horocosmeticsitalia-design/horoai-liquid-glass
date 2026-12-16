import XCTest

final class NavigationUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(session: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", session]
        app.launch()
        return app
    }

    @MainActor
    func testTabsOpenTheirScreens() {
        let app = launch(session: "ready")

        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5))

        for title in ["Clienti", "Andamento", "Profilo"] {
            app.buttons[title].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "Manca la schermata \(title)")
        }

        app.buttons["Oggi"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAssistantOpensFromSparkleButton() {
        let app = launch(session: "ready")

        app.buttons["Chiedi a Horo AI"].tap()
        XCTAssertTrue(app.navigationBars["Horo AI"].waitForExistence(timeout: 5))

        app.buttons["Chiudi Horo AI"].tap()
        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5))
    }
}
