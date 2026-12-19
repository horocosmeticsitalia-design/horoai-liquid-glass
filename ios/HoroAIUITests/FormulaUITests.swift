import XCTest

/// "Crea formula" e ricette con dati finti: nessun server viene contattato.
final class FormulaUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready"]
        app.launch()
        return app
    }

    @MainActor
    private func button(in app: XCUIApplication, startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    @MainActor
    func testCreateFormulaAndSaveItToTheClient() {
        let app = launch()

        let create = app.buttons["Crea formula"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()

        XCTAssertTrue(app.staticTexts["Per chi è la formula?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Avanti"].isEnabled, "Senza cliente non si va avanti")
        button(in: app, startingWith: "Chiara Moretti").tap()
        app.buttons["Avanti"].tap()

        XCTAssertTrue(app.staticTexts["Che colore vuoi ottenere?"].waitForExistence(timeout: 5))
        button(in: app, startingWith: "8.3").tap()
        app.buttons["Avanti"].tap()

        XCTAssertTrue(app.staticTexts["Da 9.03 a 8.3"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["È una proposta: verificala sulla linea che usi prima di miscelare."].exists)
        app.buttons["Avvia posa · 30 min"].tap()

        XCTAssertTrue(app.staticTexts["Formula salvata nella scheda di Chiara. Posa avviata: 30 min."].waitForExistence(timeout: 5))
        XCTAssertTrue(create.waitForExistence(timeout: 5), "Si torna in Oggi")
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Chiara Moretti, 8.3 · 10 vol: mancano'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "La posa compare in «In posa ora»")
    }

    @MainActor
    private func element(in app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    func testPosaKeepsTheToneStartsOnceAndShowsTheGramsInHistory() {
        let app = launch()

        app.buttons["Crea formula"].tap()
        button(in: app, startingWith: "Chiara Moretti").tap()
        app.buttons["Avanti"].tap()
        button(in: app, startingWith: "8.3").tap()
        app.buttons["Avanti"].tap()

        let start = app.buttons["Avvia posa · 30 min"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.doubleTap()

        XCTAssertTrue(app.staticTexts["Formula salvata nella scheda di Chiara. Posa avviata: 30 min."].waitForExistence(timeout: 5))
        let posa = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Chiara Moretti, 8.3 · 10 vol: mancano'"))
        XCTAssertTrue(posa.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(posa.count, 1, "Un doppio tocco avvia una posa sola")

        app.buttons["Clienti"].firstMatch.tap()
        button(in: app, startingWith: "Chiara Moretti").tap()
        XCTAssertTrue(app.staticTexts["Storico"].waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, containing: "Tono 9.03").exists, "All'avvio della posa il tono della scheda non cambia")
        XCTAssertFalse(element(in: app, containing: "Tono 8.3").exists)
        XCTAssertTrue(
            element(in: app, containing: "8.3 (40 g) · 10 vol (60 g)").waitForExistence(timeout: 5),
            "Lo storico mostra i grammi registrati"
        )
        XCTAssertTrue(element(in: app, containing: "9.03 · 30 vol").exists, "I servizi vecchi restano senza grammi inventati")
    }

    @MainActor
    func testSaveProposalAsRecipeThenReuseIt() {
        let app = launch()

        app.buttons["Crea formula"].tap()
        button(in: app, startingWith: "Giulia Rinaldi").tap()
        app.buttons["Avanti"].tap()
        app.buttons["Avanti"].tap()

        XCTAssertTrue(app.staticTexts["Tono su tono 6.3"].waitForExistence(timeout: 5))
        app.buttons["Salva come ricetta"].tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.alerts.buttons["Salva"].tap()
        XCTAssertTrue(app.staticTexts["«Tono su tono 6.3» salvata nelle tue ricette."].waitForExistence(timeout: 5))

        let back = app.buttons["Indietro"]
        while back.exists { back.tap() }
        app.buttons["Chiudi"].firstMatch.tap()

        // Le ricette sono in fondo a Oggi: si scorre finché compaiono.
        let recipe = button(in: app, startingWith: "Biondo miele")
        var swipes = 0
        while !recipe.isHittable && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))
        recipe.tap()
        let use = app.buttons["Usa in una formula"]
        XCTAssertTrue(use.waitForExistence(timeout: 5))
        use.tap()
        XCTAssertTrue(app.staticTexts["Per chi è la formula?"].waitForExistence(timeout: 5))
    }
}
