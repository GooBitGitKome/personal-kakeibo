import XCTest

/// The quick subscription form (service, amount, cycle, next due date) opened from the registration entries.
final class SubscriptionQuickUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func openForm(scenario: String = "empty") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", scenario]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["管理"].waitForExistence(timeout: 10))
        app.tabBars.buttons["管理"].tap()
        let row = app.buttons["registration.quick.subscription"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor private func type(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    @MainActor private func openContractList(_ app: XCUIApplication) {
        let link = app.buttons["サブスク・分割払い・保険"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
    }

    @MainActor func testFourFieldsAreEnoughToSave() {
        let app = openForm()
        // Nothing from the details is on the screen yet.
        XCTAssertFalse(app.buttons["contract.category"].exists)
        XCTAssertFalse(app.switches["contract.kind"].exists)
        // The amount says what it is and in which unit, with or without a value.
        XCTAssertEqual(app.textFields["contract.amount"].label, "予定支払額（円）")
        XCTAssertTrue(app.staticTexts["予定支払額"].exists)
        type("クイック配信", into: app.textFields["contract.name"])
        type("1490", into: app.textFields["contract.amount"])
        app.navigationBars.buttons["subscription.save"].tap()
        XCTAssertTrue(app.navigationBars["管理"].waitForExistence(timeout: 5))

        openContractList(app)
        XCTAssertTrue(app.staticTexts["クイック配信"].waitForExistence(timeout: 5))
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "予定 1,490円／1か月"))
        XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testYearlyCycleIsSaved() {
        let app = openForm()
        type("年額サービス", into: app.textFields["contract.name"])
        type("12000", into: app.textFields["contract.amount"])
        app.segmentedControls["subscription.cycle"].buttons["年ごと"].tap()
        app.navigationBars.buttons["subscription.save"].tap()
        XCTAssertTrue(app.navigationBars["管理"].waitForExistence(timeout: 5))

        openContractList(app)
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "予定 12,000円／1年"))
        XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testMissingAmountIsRejectedAndNothingIsSaved() {
        let app = openForm()
        type("金額なし", into: app.textFields["contract.name"])
        app.navigationBars.buttons["subscription.save"].tap()
        let alert = app.alerts["保存できませんでした"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["閉じる"].tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].exists)
        app.navigationBars.buttons["キャンセル"].tap()

        openContractList(app)
        XCTAssertTrue(app.staticTexts["契約はまだありません。"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testChoosingAServiceMovesFocusToTheAmount() {
        let app = openForm()
        let pick = app.buttons["サービスから選ぶ"]
        XCTAssertTrue(pick.waitForExistence(timeout: 5))
        pick.tap()
        let netflix = app.buttons["Netflix"]
        XCTAssertTrue(netflix.waitForExistence(timeout: 5))
        netflix.tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        // Whatever has focus receives the typing: it must be the amount, and the name stays the service.
        app.typeText("1490")
        XCTAssertEqual(app.textFields["contract.amount"].value as? String, "1490")
        XCTAssertEqual(app.textFields["contract.name"].value as? String, "Netflix")
        app.terminate()
    }

    @MainActor func testManualEntryMovesFocusToTheName() {
        let app = openForm()
        let pick = app.buttons["サービスから選ぶ"]
        XCTAssertTrue(pick.waitForExistence(timeout: 5))
        pick.tap()
        let manual = app.buttons["その他・手入力"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        manual.tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("手入力サービス")
        XCTAssertEqual(app.textFields["contract.name"].value as? String, "手入力サービス")
        app.terminate()
    }

    @MainActor func testDetailsAreFoldedByDefaultAndCarryTheCategoryOverToTheNextForm() {
        let app = openForm()
        let toggle = app.buttons["subscription.detailsToggle"]
        for _ in 0..<4 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "閉じています")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "開いています")
        let category = app.descendants(matching: .any)["contract.category"]
        for _ in 0..<4 where !category.exists { app.swipeUp() }
        XCTAssertTrue(category.exists)
        category.tap()
        let fun = app.buttons["娯楽費"].firstMatch
        XCTAssertTrue(fun.waitForExistence(timeout: 5))
        fun.tap()
        for _ in 0..<4 where !app.textFields["contract.name"].exists { app.swipeDown() }
        type("カテゴリ確認", into: app.textFields["contract.name"])
        type("500", into: app.textFields["contract.amount"])
        app.navigationBars.buttons["subscription.save"].tap()
        XCTAssertTrue(app.navigationBars["管理"].waitForExistence(timeout: 5))

        // The next quick form starts with the category of the contract saved last.
        app.buttons["registration.quick.subscription"].tap()
        XCTAssertTrue(app.navigationBars["契約を追加"].waitForExistence(timeout: 5))
        let next = app.buttons["subscription.detailsToggle"]
        for _ in 0..<4 where !(next.exists && next.isHittable) { app.swipeUp() }
        next.tap()
        let nextCategory = app.descendants(matching: .any)["contract.category"]
        for _ in 0..<4 where !nextCategory.exists { app.swipeUp() }
        XCTAssertTrue(nextCategory.exists)
        let shown = (nextCategory.value as? String ?? "") + "|" + nextCategory.label
        XCTAssertTrue(shown.contains("娯楽費"), shown)
        app.terminate()
    }
}
