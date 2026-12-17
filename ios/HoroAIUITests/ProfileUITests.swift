import XCTest

/// Profilo con dati finti: salone, Horo AI, privacy e uscita con conferma.
final class ProfileUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(in app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    func testProfileShowsSalonPrivacyAndAsksBeforeSigningOut() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "profile"]
        app.launch()

        XCTAssertTrue(element(in: app, containing: "Salone Aurora").waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, containing: "Colorista · titolare del salone").exists)

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Stile appreso'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Stile appreso"].waitForExistence(timeout: 5))
        app.buttons["Chiudi"].tap()

        app.swipeUp()
        app.buttons["Privacy e dati"].tap()
        XCTAssertTrue(app.staticTexts["Cosa arriva a Horo AI"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let signOut = app.buttons["Esci"].firstMatch
        XCTAssertTrue(signOut.waitForExistence(timeout: 5))
        signOut.tap()
        XCTAssertTrue(app.staticTexts["Vuoi uscire dall'account?"].waitForExistence(timeout: 5), "Si chiede conferma prima di uscire")
        // Su iOS 26 la conferma si chiude toccando fuori: "Annulla" può non comparire.
        let cancel = app.buttons["Annulla"]
        if cancel.exists {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        }
        XCTAssertTrue(element(in: app, containing: "Salone Aurora").waitForExistence(timeout: 5))
    }
}
