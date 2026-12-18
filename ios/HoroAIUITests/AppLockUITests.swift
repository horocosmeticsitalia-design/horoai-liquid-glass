import XCTest

/// Blocco dell'app con uno sblocco finto: il primo tentativo automatico si annulla, il pulsante sblocca.
final class AppLockUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLockedAppHidesClientsUntilUnlocked() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "clients", "-HoroAIUITestLock", "locked"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Horo AI è bloccato"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Giulia Rinaldi"].exists, "Con l'app bloccata le clienti non si vedono")

        app.buttons["Sblocca con Face ID"].tap()
        XCTAssertFalse(app.staticTexts["Horo AI è bloccato"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Giulia Rinaldi"].waitForExistence(timeout: 5))
    }
}
