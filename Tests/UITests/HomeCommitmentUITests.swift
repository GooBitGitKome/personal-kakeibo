import XCTest

/// The Home card "今月の予算と固定的な支払い". The `withContracts` scenario has a monthly budget of 100,000 yen,
/// a subscription of 1,490 yen whose payment is due today, and a 12-payment installment plan of 120,000 yen
/// (10,000 yen a payment) whose first payment is due today.
final class HomeCommitmentUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func openHome(scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", scenario]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["ホーム"].waitForExistence(timeout: 10))
        app.tabBars.buttons["ホーム"].tap()
        return app
    }

    @MainActor private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists, "not reachable: \(element)")
    }

    @MainActor func testCardShowsBudgetEstimateInstallmentsAndShare() {
        let app = openHome(scenario: "withContracts")
        let budget = element("commitment.budget", in: app)
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        XCTAssertTrue(budget.label.contains("月間予算 100,000円"), budget.label)

        let estimate = element("commitment.estimate", in: app)
        reveal(estimate, in: app)
        XCTAssertTrue(estimate.label.contains("約1,490円"), estimate.label)
        let unconfirmed = element("commitment.unconfirmed", in: app)
        reveal(unconfirmed, in: app)
        XCTAssertTrue(unconfirmed.label.contains("1件・1,490円"), unconfirmed.label)
        let installment = element("commitment.installment", in: app)
        reveal(installment, in: app)
        XCTAssertTrue(installment.label.contains("10,000円"), installment.label)
        let total = element("commitment.total", in: app)
        reveal(total, in: app)
        XCTAssertTrue(total.label.contains("約11,490円"), total.label)
        XCTAssertTrue(total.label.contains("予算の11%"), total.label)
        app.terminate()
    }

    @MainActor func testCardStaysOnTopInTheEffectiveView() {
        let app = openHome(scenario: "withContracts")
        XCTAssertTrue(app.staticTexts["今月の予算と固定的な支払い"].waitForExistence(timeout: 5))
        let modes = app.segmentedControls.firstMatch
        XCTAssertTrue(modes.waitForExistence(timeout: 5))
        modes.buttons["実質家計簿"].tap()
        // Tapping the mode picker (below the card) scrolls the list; the card is lazy, so go back to the top.
        let header = app.staticTexts["今月の予算と固定的な支払い"]
        for _ in 0..<6 where !header.exists { app.swipeDown() }
        XCTAssertTrue(header.exists)
        XCTAssertTrue(element("commitment.budget", in: app).exists)
        app.terminate()
    }

    @MainActor func testWithoutABudgetThereIsNoShareAndTheBudgetCanBeSetFromHome() {
        let app = openHome(scenario: "empty")
        let budget = element("commitment.budget", in: app)
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        XCTAssertEqual(budget.label, "月間予算は未設定です。")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "予算の")).firstMatch.exists)

        element("commitment.setBudget", in: app).tap()
        XCTAssertTrue(app.navigationBars["月間予算"].waitForExistence(timeout: 5))
        let field = app.textFields["budget.amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("100000")
        app.buttons["budget.save"].tap()
        XCTAssertFalse(app.navigationBars["月間予算"].waitForExistence(timeout: 2), "the sheet closes after saving")

        XCTAssertTrue(budget.label.contains("月間予算 100,000円"), budget.label)
        app.tabBars.buttons["設定"].tap()
        XCTAssertTrue(app.staticTexts["予算 100,000円"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testAnEmptyBudgetIsRejectedAndTheSheetStaysOpen() {
        let app = openHome(scenario: "empty")
        element("commitment.setBudget", in: app).tap()
        XCTAssertTrue(app.navigationBars["月間予算"].waitForExistence(timeout: 5))
        app.buttons["budget.save"].tap()
        let alert = app.alerts["操作できませんでした"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["閉じる"].tap()
        XCTAssertTrue(app.navigationBars["月間予算"].exists)
        app.buttons["閉じる"].firstMatch.tap()
        XCTAssertEqual(element("commitment.budget", in: app).label, "月間予算は未設定です。")
        app.terminate()
    }

    @MainActor func testRowsOpenTheContractListFilteredToTheirKind() {
        let app = openHome(scenario: "withContracts")
        let installment = element("commitment.installment", in: app)
        reveal(installment, in: app)
        installment.tap()
        XCTAssertTrue(app.navigationBars["契約・固定費"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["管理"].isSelected)
        let filter = app.segmentedControls.firstMatch
        XCTAssertTrue(filter.buttons["分割・借入"].waitForExistence(timeout: 5))
        XCTAssertTrue(filter.buttons["分割・借入"].isSelected)
        XCTAssertTrue(app.staticTexts["シナリオ分割払い"].waitForExistence(timeout: 5))

        app.tabBars.buttons["ホーム"].tap()
        let estimate = element("commitment.estimate", in: app)
        reveal(estimate, in: app)
        estimate.tap()
        XCTAssertTrue(app.navigationBars["契約・固定費"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.segmentedControls.firstMatch.buttons["サブスク"].isSelected)
        app.terminate()
    }
}
