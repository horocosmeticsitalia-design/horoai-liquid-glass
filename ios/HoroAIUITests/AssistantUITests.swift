import XCTest

/// Horo AI con un server finto: suggerimenti, domanda, risposta.
final class AssistantUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(in app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    func testAskFromClientUsesSuggestionsAndShowsTheReply() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "assistant:giulia"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Cosa ti serve per Giulia?"].waitForExistence(timeout: 5))
        XCTAssertTrue(element(in: app, containing: "Non scrivere nomi").exists)

        app.buttons["Formula per Giulia"].tap()
        XCTAssertTrue(element(in: app, containing: "Bozza per base 6.3").waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Cosa ti serve per Giulia?"].exists, "Dopo la prima domanda i suggerimenti spariscono")

        app.buttons["Chiudi Horo AI"].tap()
        XCTAssertFalse(app.buttons["Chiudi Horo AI"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testTypedQuestionGetsAnAnswer() {
        let app = XCUIApplication()
        app.launchArguments += ["-HoroAIUITestSession", "ready", "-HoroAIUITestScreen", "assistant"]
        app.launch()

        let send = app.buttons["Invia"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled, "Senza testo non si invia")

        // Il campo cresce su più righe: per iOS può essere un campo o un'area di testo.
        let field = app.textViews["Scrivi a Horo AI"].exists ? app.textViews["Scrivi a Horo AI"] : app.textFields["Scrivi a Horo AI"]
        XCTAssertTrue(field.exists)
        field.tap()
        field.typeText("Come neutralizzo il giallo su base 9?")
        XCTAssertTrue(send.isEnabled)
        send.tap()

        XCTAssertTrue(element(in: app, containing: "tonalizzante viola").waitForExistence(timeout: 5))
    }
}
