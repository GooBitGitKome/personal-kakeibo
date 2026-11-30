import XCTest

/// The registration entry points (quick-register rows, the plus menu, the welcome screen) and the
/// contract list filter. All tests start from a scenario, so they do not depend on earlier runs.
final class RegistrationEntryUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch(_ scenario: String, welcome: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", welcome ? "NO" : "YES", "-uiTestScenario", scenario]
        app.launch()
        return app
    }

    @MainActor private func open(_ tab: String, in app: XCUIApplication) {
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 10), tab)
        button.tap()
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    @MainActor func testQuickRegisterRowsOpenEachEditorFromManagementAndCancelBack() {
        let app = launch("empty")
        open("管理", in: app)
        for (row, title) in [("registration.quick.subscription", "契約を追加"),
                             ("registration.quick.installment", "分割払いを登録"),
                             ("registration.quick.asset", "所有物を追加")] {
            let button = app.buttons[row]
            XCTAssertTrue(button.waitForExistence(timeout: 5), row)
            button.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), title)
            app.navigationBars.buttons["キャンセル"].tap()
            XCTAssertTrue(app.navigationBars["管理"].waitForExistence(timeout: 5), "back to the menu after \(title)")
            XCTAssertTrue(app.tabBars.buttons["管理"].isSelected)
        }
        app.terminate()
    }

    @MainActor func testPlusMenuOnHomeOpensTheEditorInPlace() {
        let app = launch("withContracts")
        open("ホーム", in: app)
        XCTAssertTrue(app.navigationBars["ホーム"].waitForExistence(timeout: 5))
        app.buttons["registration.menu"].tap()
        let installment = app.buttons["registration.menu.installment"]
        XCTAssertTrue(installment.waitForExistence(timeout: 5))
        installment.tap()
        XCTAssertTrue(app.navigationBars["分割払いを登録"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["キャンセル"].tap()
        XCTAssertTrue(app.navigationBars["ホーム"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["ホーム"].isSelected)
        app.terminate()
    }

    @MainActor func testPlusMenuOnManagementOpensTheEditorInPlace() {
        let app = launch("empty")
        open("管理", in: app)
        app.buttons["registration.menu"].tap()
        let asset = app.buttons["registration.menu.asset"]
        XCTAssertTrue(asset.waitForExistence(timeout: 5))
        asset.tap()
        XCTAssertTrue(app.navigationBars["所有物を追加"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["キャンセル"].tap()
        XCTAssertTrue(app.navigationBars["管理"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testSavingFromTheHomePlusMenuReturnsHomeAndListsTheContract() {
        let app = launch("empty")
        open("ホーム", in: app)
        app.buttons["registration.menu"].tap()
        app.buttons["registration.menu.subscription"].tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        type("ホーム登録契約", into: app.textFields["contract.name"])
        type("500", into: app.textFields["contract.amount"])
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(app.navigationBars["ホーム"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["ホーム"].isSelected)

        open("管理", in: app)
        app.buttons["サブスク・分割払い・保険"].tap()
        XCTAssertTrue(app.staticTexts["ホーム登録契約"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testWelcomeInstallmentOpensTheEditorAndDoesNotSwitchTabs() {
        let app = launch("empty", welcome: true)
        let button = app.buttons["分割払いを登録"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        XCTAssertTrue(app.navigationBars["分割払いを登録"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["キャンセル"].tap()
        XCTAssertTrue(app.tabBars.buttons["入力"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["入力"].isSelected)
        XCTAssertFalse(app.tabBars.buttons["管理"].isSelected)
        app.terminate()
    }

    @MainActor func testFilterNarrowsTheListButNotTheTotalAndInstallmentRowShowsWhatIsLeft() {
        let app = launch("withContracts")
        open("管理", in: app)
        app.buttons["サブスク・分割払い・保険"].tap()
        let total = app.staticTexts["contracts.monthlyTotal"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        let totalBefore = total.label
        let filter = app.segmentedControls.firstMatch
        XCTAssertTrue(filter.waitForExistence(timeout: 5))

        filter.buttons["分割・借入"].tap()
        XCTAssertTrue(app.staticTexts["シナリオ分割払い"].waitForExistence(timeout: 5))
        // The installment row's first line says how many payments are left and what is due next.
        // (Looked up after filtering: the unfiltered list is lazy and this row is below the fold.)
        let summary = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "残り12回・次回"))
        XCTAssertTrue(summary.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["シナリオ配信サービス"].exists)
        XCTAssertEqual(total.label, totalBefore)

        filter.buttons["サブスク"].tap()
        XCTAssertTrue(app.staticTexts["シナリオ配信サービス"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["シナリオ分割払い"].exists)
        XCTAssertEqual(total.label, totalBefore)

        filter.buttons["保険・その他"].tap()
        XCTAssertTrue(app.staticTexts["該当する契約はありません。"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["契約を追加"].exists)
        XCTAssertEqual(total.label, totalBefore)
        app.terminate()
    }
}
