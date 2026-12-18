import XCTest

/// Eliminare una cliente e l'account, con servizi finti: nessun dato vero viene cancellato.
final class PrivacyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testOwnerDeletesAClientAfterConfirming() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "client:giulia"]
        app.launch()

        let more = app.buttons["Altre azioni"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        XCTAssertTrue(app.buttons["Esporta i dati"].waitForExistence(timeout: 5), "Si possono esportare i dati")
        app.buttons["Elimina cliente"].tap()

        XCTAssertTrue(app.staticTexts["Vuoi eliminare Giulia Rinaldi?"].waitForExistence(timeout: 5), "Si chiede conferma")
        app.buttons["Elimina per sempre"].tap()

        XCTAssertTrue(app.navigationBars["Clienti"].waitForExistence(timeout: 5), "Si torna all'elenco")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Giulia Rinaldi'")).firstMatch
        XCTAssertFalse(row.waitForExistence(timeout: 2), "La scheda non c'è più")
    }

    @MainActor
    func testDeletingTheAccountNeedsPasswordAndConfirmation() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "profile"]
        app.launch()

        let deleteRow = app.buttons["Elimina account"]
        XCTAssertTrue(deleteRow.waitForExistence(timeout: 5))
        while !deleteRow.isHittable { app.swipeUp() }
        deleteRow.tap()

        let confirm = app.buttons["Elimina per sempre"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled, "Senza password non si elimina")

        let password = app.secureTextFields["Password"]
        password.tap()
        password.typeText("segreta1")
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Eliminare l'account per sempre?"].waitForExistence(timeout: 5), "Si chiede un'ultima conferma")
        app.buttons["Sì, elimina l'account"].tap()

        XCTAssertTrue(app.buttons["Accedi"].firstMatch.waitForExistence(timeout: 5), "Dopo l'eliminazione si torna al Benvenuto")
    }
}
