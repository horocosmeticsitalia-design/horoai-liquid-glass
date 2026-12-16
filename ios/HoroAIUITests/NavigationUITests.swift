import XCTest

final class NavigationUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTabsOpenTheirScreens() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5))

        for title in ["Clienti", "Andamento", "Profilo"] {
            app.buttons[title].firstMatch.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "Manca la schermata \(title)")
        }
    }
}
