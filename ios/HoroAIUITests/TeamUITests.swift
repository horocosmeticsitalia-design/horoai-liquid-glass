import XCTest

/// Squadra e inviti, con servizi finti: nessun invito vero viene creato.
final class TeamUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func openTeam() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "profile"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Squadra'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["Marta"].waitForExistence(timeout: 5), "Si vede la squadra")
        return app
    }

    @MainActor
    func testOwnerCreatesAnInviteCode() {
        let app = openTeam()
        app.buttons["Collaboratore"].tap()
        let create = app.buttons["Crea codice di invito"]
        while !create.isHittable { app.swipeUp() }
        create.tap()
        XCTAssertTrue(app.staticTexts["Codice di invito"].waitForExistence(timeout: 5), "Compare il codice")
        XCTAssertTrue(app.buttons["Manda il codice"].exists, "Il codice si può mandare")
    }

    @MainActor
    func testOwnerRemovesAPersonAfterConfirming() {
        let app = openTeam()
        app.buttons["Azioni per Marta"].tap()
        app.buttons["Togli dalla squadra"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Vuoi togliere Marta dalla squadra?"].waitForExistence(timeout: 5), "Si chiede conferma")
        app.buttons["Togli dalla squadra"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Marta"].waitForNonExistence(timeout: 5), "Marta non c'è più")
    }

    @MainActor
    func testNewcomerJoinsWithTheCode() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "setup"]
        app.launch()

        let link = app.buttons["Hai un codice di invito?"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()

        let field = app.textFields["Codice di invito"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let join = app.buttons["Entra nel salone"]
        XCTAssertFalse(join.isEnabled, "Con il codice incompleto non si prova")

        field.tap()
        field.typeText("AAAAA-BBBBB")
        join.tap()
        XCTAssertTrue(app.staticTexts["Codice non valido o scaduto. Chiedi al titolare un codice nuovo."].waitForExistence(timeout: 5))

        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 15) + "k7mpq-r2xwz")
        join.tap()

        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5), "Si entra nell'app")
    }
}
