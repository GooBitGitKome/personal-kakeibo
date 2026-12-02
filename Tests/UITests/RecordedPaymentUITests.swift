import XCTest

/// What the history and the payment screens do with the records of confirmed payments, from the
/// `withRecordedPayments` scenario: a recorded subscription payment, a recorded installment payment with
/// interest, a refunded expense and an ordinary expense, all dated today.
final class RecordedPaymentUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "withRecordedPayments"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["履歴"].waitForExistence(timeout: 10))
        app.tabBars.buttons["履歴"].tap()
        return app
    }

    /// A transaction row of the history is one button whose label starts with 支出/収入 and joins its texts; the memo
    /// identifies it. Scheduled-payment rows carry the contract name too, so they are left out on purpose.
    @MainActor private func row(_ memo: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND (label BEGINSWITH '支出' OR label BEGINSWITH '収入')",
                                         memo)).firstMatch
    }

    /// Scrolls until the row is fully above the tab bar: a swipe on a row half under the bar lands on the bar.
    @MainActor private func clearOfTabBar(_ element: XCUIElement, in app: XCUIApplication) {
        let bar = app.tabBars.firstMatch
        for _ in 0..<4 where element.frame.maxY > bar.frame.minY {
            app.swipeUp()
        }
        XCTAssertLessThanOrEqual(element.frame.maxY, bar.frame.minY, "row is still under the tab bar")
    }

    @MainActor private func openEditor(of memo: String, in app: XCUIApplication) {
        let target = row(memo, in: app)
        XCTAssertTrue(target.waitForExistence(timeout: 10), memo)
        target.tap()
        XCTAssertTrue(app.navigationBars["取引を編集"].waitForExistence(timeout: 5))
    }

    @MainActor private func replace(_ field: XCUIElement, with text: String) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        // Tap the trailing edge so the caret goes after the text, then delete what is there.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let current = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        field.typeText(text)
    }

    // MARK: - The history

    @MainActor func testTheInterestOfAnInstallmentPaymentIsGreyedOutAndPointsToManagement() {
        let app = launch()
        openEditor(of: "シナリオ分割払い", in: app)
        XCTAssertTrue(app.staticTexts["edit.lockedReason"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["edit.amount"].isEnabled)
        XCTAssertFalse(app.buttons["edit.save"].isEnabled)
        let open = app.buttons["edit.openPayments"]
        XCTAssertTrue(open.exists)
        open.tap()
        XCTAssertTrue(app.navigationBars["支払予定"].waitForExistence(timeout: 10))
        app.terminate()
    }

    @MainActor func testARefundedExpenseIsGreyedOutButAnOrdinaryOneIsEditable() {
        let app = launch()
        openEditor(of: "返金のある支出", in: app)
        let reason = app.staticTexts["edit.lockedReason"]
        XCTAssertTrue(reason.waitForExistence(timeout: 5))
        XCTAssertTrue(reason.label.contains("返金"), reason.label)
        XCTAssertFalse(app.buttons["edit.save"].isEnabled)
        XCTAssertFalse(app.buttons["edit.openPayments"].exists)
        app.navigationBars["取引を編集"].buttons["キャンセル"].tap()

        openEditor(of: "普通の支出", in: app)
        XCTAssertFalse(app.staticTexts["edit.lockedReason"].exists)
        XCTAssertTrue(app.textFields["edit.amount"].isEnabled)
        XCTAssertTrue(app.buttons["edit.save"].isEnabled)
        app.terminate()
    }

    @MainActor func testASubscriptionRecordCanBeAdjustedFromTheHistory() {
        let app = launch()
        openEditor(of: "シナリオ配信サービス", in: app)
        XCTAssertFalse(app.staticTexts["edit.lockedReason"].exists)
        replace(app.textFields["edit.amount"], with: "1500")
        app.buttons["edit.save"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1,500円")).firstMatch
            .waitForExistence(timeout: 10))
        app.terminate()
    }

    @MainActor func testSwipingTheInterestOfAnInstallmentOffersManagementInsteadOfDelete() {
        let app = launch()
        let target = row("シナリオ分割払い", in: app)
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        clearOfTabBar(target, in: app)
        target.swipeLeft()
        XCTAssertTrue(app.buttons["管理で変更"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["削除"].exists)
        app.terminate()
    }

    @MainActor func testDeletingASubscriptionRecordAsksWhatThePaymentBecomes() {
        let app = launch()
        let target = row("シナリオ配信サービス", in: app)
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        clearOfTabBar(target, in: app)
        target.swipeLeft()
        // A full swipe runs the first action at once; a short one only shows the buttons. Either way the
        // question about what the payment becomes comes up.
        let revert = app.buttons["未確定に戻す"]
        if !revert.waitForExistence(timeout: 3) {
            let delete = app.buttons["削除"]
            XCTAssertTrue(delete.waitForExistence(timeout: 5))
            delete.tap()
        }
        XCTAssertTrue(revert.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["スキップにする"].exists)
        app.buttons["未確定に戻す"].tap()
        let gone = NSPredicate(format: "exists == false")
        wait(for: [XCTNSPredicateExpectation(predicate: gone, object: row("シナリオ配信サービス", in: app))], timeout: 10)
        app.terminate()
    }

    // MARK: - Management

    @MainActor private func openRecordedPayment(_ name: String, in app: XCUIApplication) {
        app.tabBars.buttons["管理"].tap()
        let payments = app.buttons["支払予定"]
        XCTAssertTrue(payments.waitForExistence(timeout: 10))
        payments.tap()
        let recorded = app.buttons["payment.recorded." + name]
        for _ in 0..<6 where !(recorded.exists && recorded.isHittable) { app.swipeUp() }
        XCTAssertTrue(recorded.exists && recorded.isHittable, name)
        recorded.tap()
        XCTAssertTrue(app.navigationBars["記録を訂正"].waitForExistence(timeout: 5))
    }

    @MainActor func testASubscriptionPaymentIsRewrittenFromManagementAndTheHistoryFollows() {
        let app = launch()
        openRecordedPayment("シナリオ配信サービス", in: app)
        XCTAssertTrue(app.staticTexts["correction.reflectNote"].exists)
        replace(app.textFields["correction.amount"], with: "1600")
        app.buttons["correction.save"].tap()
        XCTAssertTrue(app.navigationBars["支払予定"].waitForExistence(timeout: 10))
        app.tabBars.buttons["履歴"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1,600円")).firstMatch
            .waitForExistence(timeout: 10))
        app.terminate()
    }

    @MainActor func testASubscriptionPaymentCanBeTakenBackFromManagement() {
        let app = launch()
        openRecordedPayment("シナリオ配信サービス", in: app)
        app.buttons["correction.revert"].tap()
        XCTAssertTrue(app.buttons["スキップにする"].waitForExistence(timeout: 5))
        app.buttons["スキップにする"].tap()
        XCTAssertTrue(app.navigationBars["支払予定"].waitForExistence(timeout: 10))
        app.tabBars.buttons["履歴"].tap()
        let gone = NSPredicate(format: "exists == false")
        wait(for: [XCTNSPredicateExpectation(predicate: gone, object: row("シナリオ配信サービス", in: app))], timeout: 10)
        app.terminate()
    }

    @MainActor func testAnInstallmentPaymentKeepsItsAmountButCanBeTakenBackToPending() {
        let app = launch()
        openRecordedPayment("シナリオ分割払い", in: app)
        XCTAssertTrue(app.staticTexts["correction.amountNote"].exists)
        XCTAssertFalse(app.textFields["correction.amount"].exists)
        XCTAssertTrue(app.buttons["correction.save"].isEnabled)
        let revert = app.buttons["correction.revert"]
        for _ in 0..<4 where !(revert.exists && revert.isHittable) { app.swipeUp() }
        XCTAssertTrue(revert.exists)
        revert.tap()
        // A plan only goes back to pending: skipping would leave principal unpaid.
        XCTAssertTrue(app.buttons["未確定に戻す"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["スキップにする"].exists)
        app.buttons["未確定に戻す"].tap()
        XCTAssertTrue(app.navigationBars["支払予定"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["payment.recorded.シナリオ分割払い"].exists)
        app.terminate()
    }
}
