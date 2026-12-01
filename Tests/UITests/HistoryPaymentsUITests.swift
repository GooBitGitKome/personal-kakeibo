import XCTest

/// Contract payments in the history: the scheduled ones of the month in their own section, the recorded installment
/// and loan payments among the transactions, none of them in a total, and the amounts in the processed list.
final class HistoryPaymentsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", scenario]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["履歴"].waitForExistence(timeout: 10))
        app.tabBars.buttons["履歴"].tap()
        return app
    }

    @MainActor private func any(_ identifier: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: identifier)
    }

    /// `withContracts` has a subscription and an installment plan, both falling due today and not confirmed.
    @MainActor func testScheduledPaymentsOfTheMonthAreListedAndLeaveTheTotalAlone() {
        let app = launch("withContracts")
        let scheduled = app.buttons.matching(identifier: "history.scheduled")
        XCTAssertTrue(scheduled.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(scheduled.count, 2)
        let labels = (0..<scheduled.count).map { scheduled.element(boundBy: $0).label }
        XCTAssertTrue(labels.contains { $0.contains("シナリオ配信サービス") && $0.contains("未確定") && $0.contains("1,490円") }, "\(labels)")
        XCTAssertTrue(labels.contains { $0.contains("シナリオ分割払い") && $0.contains("未確定") && $0.contains("10,000円") }, "\(labels)")
        // Nothing here is spent yet, and the section says it is not in the total.
        XCTAssertTrue(app.staticTexts["当月の総支出 0円"].exists)
        XCTAssertTrue(app.staticTexts["支払予定（総支出に含みません）"].exists)
        app.terminate()
    }

    @MainActor func testAScheduledPaymentOpensTheScheduledPaymentsInManagement() {
        let app = launch("withContracts")
        let scheduled = app.buttons.matching(identifier: "history.scheduled").firstMatch
        XCTAssertTrue(scheduled.waitForExistence(timeout: 10))
        scheduled.tap()
        XCTAssertTrue(app.navigationBars["支払予定"].waitForExistence(timeout: 10))
        app.terminate()
    }

    @MainActor func testTheSavingsFilterHidesThePaymentRows() {
        let app = launch("withContracts")
        XCTAssertTrue(app.buttons.matching(identifier: "history.scheduled").firstMatch.waitForExistence(timeout: 10))
        let savings = app.switches["節約可能な取引のみ"]
        XCTAssertTrue(savings.exists)
        // A tap in the middle of the row misses the switch; tap its trailing edge.
        savings.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        let gone = NSPredicate(format: "exists == false")
        wait(for: [XCTNSPredicateExpectation(predicate: gone,
                                             object: app.buttons.matching(identifier: "history.scheduled").firstMatch)],
             timeout: 10)
        XCTAssertFalse(app.staticTexts["支払予定（総支出に含みません）"].exists)
        app.terminate()
    }

    /// `withRecordedPayments` has an installment payment with interest (10,100 in all) paid today, and a
    /// subscription payment paid today.
    @MainActor func testARecordedInstallmentPaymentShowsTheWholePaymentAndItsSplit() {
        let app = launch("withRecordedPayments")
        let payment = any("history.payment", in: app).firstMatch
        // The payment row follows the four transactions of the same day, below the fold of the lazy list.
        for _ in 0..<5 where !payment.exists { app.swipeUp() }
        XCTAssertTrue(payment.waitForExistence(timeout: 10))
        XCTAssertEqual(any("history.payment", in: app).count, 1, "the subscription is a transaction, not a payment row")
        let label = payment.label
        XCTAssertTrue(label.contains("シナリオ分割払い"), label)
        XCTAssertTrue(label.contains("10,100円"), label)
        XCTAssertTrue(label.contains("元金"), label)
        XCTAssertTrue(label.contains("利息"), label)
        XCTAssertTrue(label.contains("同じ日の支出に計上済み"), label)
        // The payment row is display-only: it is not a button that opens an editor.
        XCTAssertFalse(app.buttons.matching(identifier: "history.payment").firstMatch.exists)
        app.terminate()
    }

    @MainActor func testTheProcessedListShowsTheAmountAndThePaidDate() {
        let app = launch("withRecordedPayments")
        app.tabBars.buttons["管理"].tap()
        let payments = app.buttons["支払予定"]
        XCTAssertTrue(payments.waitForExistence(timeout: 10))
        payments.tap()
        let installment = app.buttons["payment.recorded.シナリオ分割払い"]
        for _ in 0..<6 where !(installment.exists && installment.isHittable) { app.swipeUp() }
        XCTAssertTrue(installment.exists)
        XCTAssertTrue(installment.label.contains("支払日"), installment.label)
        XCTAssertTrue(installment.label.contains("10,100円"), installment.label)
        let subscription = app.buttons["payment.recorded.シナリオ配信サービス"]
        XCTAssertTrue(subscription.exists)
        XCTAssertTrue(subscription.label.contains("1,490円"), subscription.label)
        app.terminate()
    }
}
