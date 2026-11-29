import XCTest

/// Checks that saved data survives an app restart. These tests launch without `-uiTestScenario`, so
/// they use the real persistent store and the App Group; the in-memory scenarios reset on restart.
/// CI does not run this class (see Tests/UITests/README.md); run it on a device or a signed Simulator.
/// Names carry a random suffix because the persistent store keeps data from earlier runs.
final class PersistentLaunchUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES"]
        app.launch()
        return app
    }

    @MainActor private func openContracts(_ app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.buttons["管理"].waitForExistence(timeout: 10))
        app.tabBars.buttons["管理"].tap()
        let contracts = app.buttons["契約・サブスクリプション・保険"]
        XCTAssertTrue(contracts.waitForExistence(timeout: 5))
        contracts.tap()
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    @MainActor func testSavedContractAndAssetSurviveRestart() {
        let suffix = String(UUID().uuidString.prefix(6))
        let contract = "再起動契約-" + suffix, asset = "再起動所有物-" + suffix
        let app = launch()
        openContracts(app)
        app.buttons["契約を追加"].tap()
        type(contract, into: app.textFields["サービス・契約名"])
        type("1000", into: app.textFields["予定支払額"])
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts[contract].waitForExistence(timeout: 5))
        app.navigationBars.buttons["管理"].tap()

        app.buttons["所有物・修理費"].tap()
        app.buttons["所有物を追加"].tap()
        type(asset, into: app.textFields["名称"])
        type("1000", into: app.textFields["購入価格"])
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts[asset].waitForExistence(timeout: 5))
        app.terminate()

        app.launch()
        XCTAssertFalse(app.staticTexts["新しい家計簿を始める"].exists)
        app.tabBars.buttons["管理"].tap()
        app.buttons["所有物・修理費"].tap()
        XCTAssertTrue(app.staticTexts[asset].waitForExistence(timeout: 5))
        app.navigationBars.buttons["管理"].tap()
        app.buttons["契約・サブスクリプション・保険"].tap()
        XCTAssertTrue(app.staticTexts[contract].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testSubscriptionPickedFromCatalogSurvivesRestart() {
        let name = "Spotify 再起動-" + String(UUID().uuidString.prefix(6))
        let app = launch()
        openContracts(app)
        app.buttons["契約を追加"].tap()
        let picker = app.buttons["サービスから選ぶ"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let service = app.buttons["Spotify"]
        XCTAssertTrue(service.waitForExistence(timeout: 5))
        service.tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        let field = app.textFields["contract.name"]
        XCTAssertEqual(field.value as? String, "Spotify")
        field.tap()
        field.typeText(String(name.dropFirst("Spotify".count)))
        type("500", into: app.textFields["contract.amount"])
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        app.terminate()

        app.launch()
        openContracts(app)
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5))
        app.terminate()
    }
}
