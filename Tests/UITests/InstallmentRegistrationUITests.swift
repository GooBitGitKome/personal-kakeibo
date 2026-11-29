import XCTest

/// Opens the installment registration screen from the `empty` scenario. With no accounts registered
/// the screen must explain what is missing and keep saving disabled.
final class InstallmentRegistrationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor func testRegistrationIsBlockedUntilAccountsExist() {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "empty"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["管理"].waitForExistence(timeout: 10))
        app.tabBars.buttons["管理"].tap()
        let contracts = app.buttons["契約・サブスクリプション・保険"]
        XCTAssertTrue(contracts.waitForExistence(timeout: 5))
        contracts.tap()
        let add = app.buttons["contracts.addInstallment"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(app.navigationBars["分割払いを登録"].waitForExistence(timeout: 5))

        let save = app.navigationBars.buttons["installment.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)

        let name = app.textFields["installment.name"]
        name.tap()
        name.typeText("パソコン")
        XCTAssertFalse(save.isEnabled)

        // The form is lazy: the explanation sits below the fold and exists only once scrolled into view.
        let problem = app.staticTexts["installment.problem"]
        for _ in 0..<5 where !problem.exists { app.swipeUp() }
        XCTAssertTrue(problem.exists)
        app.navigationBars.buttons["キャンセル"].tap()
        XCTAssertTrue(app.buttons["contracts.addInstallment"].waitForExistence(timeout: 5))
        app.terminate()
    }
}
