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

        let row = card(in: app, startingWith: "Servizio libero, Senza cliente: mancano")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "La posa compare in «In posa ora»")
        row.tap()

        XCTAssertTrue(app.navigationBars["Tutti i timer"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 posa in corso"].exists)
        app.buttons["Pausa"].tap()
        XCTAssertTrue(card(in: app, startingWith: "Servizio libero, Senza cliente: in pausa").waitForExistence(timeout: 5))
        app.buttons["Riprendi"].tap()
        XCTAssertTrue(app.buttons["Pausa"].waitForExistence(timeout: 5))
        app.buttons["Termina la posa di Servizio libero"].tap()
        XCTAssertTrue(app.staticTexts["I timer partono quando avvii una posa."].waitForExistence(timeout: 5))
    }

    @MainActor
    func testTodayShowsClientsWeekAndLearnCard() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "today"]
        app.launch()

        let giulia = card(in: app, startingWith: "Giulia Rinaldi, In posa ora")
        XCTAssertTrue(giulia.waitForExistence(timeout: 5), "Giulia è in posa: compare tra le clienti di oggi")
        XCTAssertTrue(app.staticTexts["In posa ora"].exists)

        giulia.tap()
        XCTAssertTrue(app.staticTexts["Giulia Rinaldi"].waitForExistence(timeout: 5), "Si apre la scheda cliente")
        XCTAssertTrue(app.buttons["Formula"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.swipeUp()
        XCTAssertTrue(card(in: app, startingWith: "Clienti servite questa settimana").waitForExistence(timeout: 5))
        XCTAssertTrue(card(in: app, startingWith: "Horo AI sta imparando il tuo stile").exists)
    }
}
