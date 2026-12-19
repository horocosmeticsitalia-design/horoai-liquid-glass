import XCTest

/// Formula applicata dallo storico della scheda, con schede finte: nessun server viene contattato.
/// Nella sessione di prova l'utente è Giulia, titolare del salone; Marta è una colorista.
final class FormulaApplicationUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func openVisit(of client: String, startingWith service: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready"]
        app.launch()
        app.buttons["Clienti"].firstMatch.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", client)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["Storico"].waitForExistence(timeout: 5))
        let visit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", service)).firstMatch
        XCTAssertTrue(visit.waitForExistence(timeout: 5))
        visit.tap()
        XCTAssertTrue(app.staticTexts["Formula prevista"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    private func element(in app: XCUIApplication, startingWith text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    @MainActor
    private func line(in app: XCUIApplication, named name: String, value: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value BEGINSWITH %@", name, value)).firstMatch
    }

    /// Tocca il "più" del contatore dei grammi: per VoiceOver il contatore è un unico controllo
    /// regolabile, quindi il pulsante si raggiunge dalla sua posizione, sul lato destro.
    @MainActor
    private func tapMore(on stepper: XCUIElement) {
        stepper.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.5)).tap()
    }

    @MainActor
    func testConfirmingThePlannedFormulaFromTheHistory() {
        let app = openVisit(of: "Giulia Rinaldi", startingWith: "Ritocco radici")
        XCTAssertTrue(app.staticTexts["Quale formula hai usato?"].exists)

        app.buttons["Applicata come prevista"].tap()
        let yes = app.buttons["Sì, applicata come prevista"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        yes.tap()

        XCTAssertTrue(element(in: app, startingWith: "Registrata: formula applicata come prevista.").waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, startingWith: "Confermata da te").exists)
        XCTAssertFalse(app.buttons["Applicata come prevista"].exists, "Dopo la conferma non si cambia più")
        XCTAssertTrue(line(in: app, named: "6.3", value: "40 grammi").exists, "La formula prevista resta")

        app.buttons["Chiudi"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ritocco radici' AND label CONTAINS 'Formula applicata'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Lo storico mostra lo stato")
    }

    @MainActor
    func testRecordingAVariantShowsTheDifferencesAndKeepsThePlannedFormula() {
        let app = openVisit(of: "Giulia Rinaldi", startingWith: "Ritocco radici")
        app.buttons["Registra una variante"].tap()
        XCTAssertTrue(app.staticTexts["Quantità usate"].waitForExistence(timeout: 5))

        let confirm = app.buttons["Conferma la variante"]
        XCTAssertFalse(confirm.isEnabled, "Uguale alla prevista non è una variante")

        let grams = app.descendants(matching: .any)["Grammi di 6.3"]
        XCTAssertTrue(grams.waitForExistence(timeout: 5))
        tapMore(on: grams)
        XCTAssertTrue(element(in: app, startingWith: "6.3: da 40 a 45 grammi").waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled, "Per confermare serve il motivo")

        app.buttons["Serviva più prodotto"].tap()
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
        let yes = app.buttons["Conferma"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        yes.tap()

        XCTAssertTrue(element(in: app, startingWith: "Registrata: formula modificata.").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Formula modificata"].firstMatch.exists)
        XCTAssertTrue(line(in: app, named: "6.3", value: "40 grammi").exists, "La formula prevista resta")
        XCTAssertTrue(line(in: app, named: "6.3", value: "45 grammi, 5 grammi in più").exists, "Accanto, la formula usata")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Serviva più prodotto'")).firstMatch.exists)
    }

    @MainActor
    func testTheOwnerCompletesAColleaguesVariation() {
        let app = openVisit(of: "Elena Ferri", startingWith: "Colore completo")
        XCTAssertTrue(app.staticTexts["Variazione da completare"].firstMatch.exists)
        XCTAssertTrue(element(in: app, startingWith: "Variazione salvata da Marta").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Manca il motivo della variazione."].exists)

        app.buttons["Completa la variazione"].tap()
        let grams = app.descendants(matching: .any)["Grammi di 6.0"]
        XCTAssertTrue(grams.waitForExistence(timeout: 5))
        XCTAssertEqual(grams.value as? String, "25 grammi", "Si riparte dalla variazione salvata")

        app.buttons["Più capelli bianchi del previsto"].tap()
        app.buttons["Conferma la variante"].tap()
        let yes = app.buttons["Conferma"]
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        yes.tap()

        XCTAssertTrue(element(in: app, startingWith: "Registrata: formula modificata.").waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, startingWith: "Variazione salvata da Marta").exists, "Resta chi l'aveva salvata")
        XCTAssertTrue(element(in: app, startingWith: "Confermata da te").exists)
        XCTAssertFalse(app.buttons["Completa la variazione"].exists)
    }
}
