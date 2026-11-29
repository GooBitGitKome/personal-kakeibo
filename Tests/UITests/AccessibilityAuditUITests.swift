import XCTest

/// Runs Apple's accessibility audit on every tab, using the `withContracts` scenario so that each
/// screen has real content. An issue fails the test unless it is listed in `knownIssues` with a reason.
final class AccessibilityAuditUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    /// Issues accepted on purpose. Add an entry only with the reason; never ignore an issue silently.
    private func isKnown(_ issue: XCUIAccessibilityAuditIssue) -> Bool { false }

    @MainActor private func audit(tab: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "withContracts"]
        app.launch()
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 10), tab)
        button.tap()
        try app.performAccessibilityAudit { issue in self.isKnown(issue) }
        app.terminate()
    }

    @MainActor func testEntryTab() throws { try audit(tab: "入力") }
    @MainActor func testHistoryTab() throws { try audit(tab: "履歴") }
    @MainActor func testHomeTab() throws { try audit(tab: "ホーム") }
    @MainActor func testManagementTab() throws { try audit(tab: "管理") }
    @MainActor func testSettingsTab() throws { try audit(tab: "設定") }
}
