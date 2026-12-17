import XCTest

/// Timer di posa con dati finti: nessun server, nessuna notifica vera.
final class TimerUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func card(in app: XCUIApplication, startingWith text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    @MainActor
    func testFreeServiceStartsPausesAndEnds() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready"]
        app.launch()

        let free = app.buttons["Servizio libero"]
        XCTAssertTrue(free.waitForExistence(timeout: 5))
        free.tap()
        app.buttons["20 minuti"].tap()
        app.buttons["Avvia posa · 20 min"].tap()

        XCTAssertTrue(card(in: app, startingWith: "Servizio libero, Servizio libero: mancano").waitForExistence(timeout: 5))
        app.buttons["Pausa"].tap()
        XCTAssertTrue(card(in: app, startingWith: "Servizio libero, Servizio libero: in pausa").waitForExistence(timeout: 5))
        app.buttons["Riprendi"].tap()
        XCTAssertTrue(app.buttons["Pausa"].waitForExistence(timeout: 5))
        app.buttons["Termina la posa di Servizio libero"].tap()
        XCTAssertTrue(app.staticTexts["Nessun timer attivo"].waitForExistence(timeout: 5))
    }
}
