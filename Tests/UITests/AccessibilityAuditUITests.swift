import XCTest

/// Runs Apple's accessibility audit on every tab, using the `withContracts` scenario so that each
/// screen has real content. An issue fails the test unless it is listed in `knownIssues` with a reason.
final class AccessibilityAuditUITests: XCTestCase {
    // Keep going after the first issue: the log line below must list every issue on the screen.
    override func setUpWithError() throws { continueAfterFailure = true }

    /// Issues accepted on purpose. Add an entry only with the reason; never ignore an issue silently.
    private func isKnown(_ issue: XCUIAccessibilityAuditIssue) -> Bool { false }

    @MainActor private func audit(tab: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "withContracts"]
        app.launch()
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 10), tab)
        button.tap()
        try app.performAccessibilityAudit { issue in
            let known = self.isKnown(issue)
            if !known {
                // The log is the only place the details show up in CI; keep it for every failing issue.
                print("AUDIT[\(tab)] type=\(issue.auditType.rawValue) \(issue.compactDescription) | "
                      + "\(issue.detailedDescription) | element=\(issue.element?.debugDescription ?? "nil")")
            }
            return known
        }
        app.terminate()
    }

    @MainActor func testEntryTab() throws { try audit(tab: "入力") }
    @MainActor func testHistoryTab() throws { try audit(tab: "履歴") }
    @MainActor func testHomeTab() throws { try audit(tab: "ホーム") }
    @MainActor func testManagementTab() throws { try audit(tab: "管理") }
    @MainActor func testSettingsTab() throws { try audit(tab: "設定") }
}
