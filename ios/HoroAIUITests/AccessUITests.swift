import XCTest

/// Percorso di accesso con servizi finti: nessun server viene contattato.
final class AccessUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launchSignedOut() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "signedOut"]
        app.launch()
        return app
    }

    @MainActor
    func testWrongPasswordShowsGenericError() {
        let app = launchSignedOut()

        app.buttons["Accedi con email"].tap()
        let email = app.textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("giulia@salone.it")
        let password = app.secureTextFields["Password"]
        password.tap()
        password.typeText("sbagliata1")
        app.buttons["Accedi"].firstMatch.tap()

        XCTAssertTrue(app.staticTexts["Email o password non corretti."].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSignUpThenVerifyThenSalonSetupOpensTheApp() {
        let app = launchSignedOut()

        app.buttons["Inizia"].tap()
        let name = app.textFields["Nome"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Giulia")
        let email = app.textFields["Email"]
        email.tap()
        email.typeText("giulia@salone.it")
        let password = app.secureTextFields["Password"]
        password.tap()
        password.typeText("colore12")

        app.switches.firstMatch.switches.firstMatch.tap()
        app.buttons["Crea account"].firstMatch.tap()

        let confirmed = app.buttons["Ho confermato"]
        XCTAssertTrue(confirmed.waitForExistence(timeout: 5))
        confirmed.tap()

        let salonName = app.textFields["Nome del salone"]
        XCTAssertTrue(salonName.waitForExistence(timeout: 5))
        salonName.tap()
        salonName.typeText("Salone Aurora")
        app.buttons["Colorista"].tap()
        app.buttons["Continua"].tap()

        XCTAssertTrue(app.staticTexts["In posa ora"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testWelcomeOffersSignInWithApple() {
        let app = launchSignedOut()
        let apple = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Apple'")).firstMatch
        XCTAssertTrue(apple.waitForExistence(timeout: 5), "C'è il pulsante di Apple")
        XCTAssertTrue(apple.isHittable)
        XCTAssertTrue(app.buttons["Inizia"].exists)
        XCTAssertTrue(app.buttons["Accedi con email"].exists)
    }

    @MainActor
    func testPasswordResetGivesTheSameAnswerForAnyEmail() {
        let app = launchSignedOut()

        app.buttons["Accedi con email"].tap()
        let forgot = app.buttons["Hai dimenticato la password?"]
        XCTAssertTrue(forgot.waitForExistence(timeout: 5))
        forgot.tap()

        let email = app.textFields["Email del salone"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("chiunque@example.com")
        app.buttons["Invia il link"].tap()

        XCTAssertTrue(app.buttons["Torna all'accesso"].waitForExistence(timeout: 5))
    }
}
