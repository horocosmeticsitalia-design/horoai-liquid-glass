import XCTest

/// Sezione Clienti con schede finte: nessun server viene contattato.
final class ClientsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func openClients() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready"]
        app.launch()
        app.buttons["Clienti"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Clienti"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    private func element(in app: XCUIApplication, startingWith text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    @MainActor
    private func waitForDisappearance(of element: XCUIElement) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter.wait(for: [gone], timeout: 5) == .completed
    }

    @MainActor
    func testSearchFindsAClientAndOpensHerCard() {
        let app = openClients()

        let search = app.textFields["Cerca una cliente"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Rinal")

        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Giulia Rinaldi'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Chiara Moretti'")).firstMatch.exists)
        row.tap()

        XCTAssertTrue(app.staticTexts["Storico"].waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, startingWith: "Ritocco radici").waitForExistence(timeout: 5))
        XCTAssertTrue(waitForDisappearance(of: app.buttons["Chiedi a Horo AI"]), "La barra in basso deve sparire nella scheda")
    }

    @MainActor
    func testNewClientNeedsNameAndConsentThenOpensHerCard() {
        let app = openClients()

        app.navigationBars["Clienti"].buttons["Nuovo cliente"].tap()
        let save = app.buttons["Salva la scheda"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.staticTexts["Scrivi nome e cognome per salvare la scheda."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Serve il consenso della cliente al trattamento dei dati."].exists)

        let name = app.textFields["Nome e cognome"]
        name.tap()
        name.typeText("Laura Bruno")
        app.buttons["7.3, Biondo medio dorato"].tap()
        app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Consenso al trattamento'")).firstMatch
            .switches.firstMatch.tap()
        save.tap()

        XCTAssertTrue(app.staticTexts["Storico"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Laura Bruno"].firstMatch.exists)
        XCTAssertTrue(element(in: app, startingWith: "Tono 7.3").exists)
        XCTAssertTrue(app.staticTexts["Nessuna nota."].exists)
    }

    @MainActor
    func testRecallFilterShowsClientsToCallBack() {
        let app = openClients()

        app.buttons["Da richiamare"].firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Elena Ferri'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Giulia Rinaldi'")).firstMatch.exists)
    }
}
