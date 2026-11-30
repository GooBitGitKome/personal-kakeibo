import XCTest

/// Runs Apple's accessibility audit on every tab, using the `withContracts` scenario so that each
/// screen has real content. An issue fails the test unless it is in `knownIssues`.
///
/// `knownIssues` is a baseline of findings that are not yet resolved or explained; they are tracked in
/// https://github.com/GooBitGitKome/personal-kakeibo/issues/25. A new finding, or the same finding on
/// another element, fails the test. Remove an entry when its finding is fixed or explained.
final class AccessibilityAuditUITests: XCTestCase {
    // Keep going after the first issue: the log line below must list every issue on the screen.
    override func setUpWithError() throws { continueAfterFailure = true }

    private enum Kind: String, CaseIterable {
        case contrastFailed = "Contrast failed"
        case contrastNearlyPassed = "Contrast nearly passed"
        case dynamicType = "Dynamic Type font sizes are partially unsupported"
    }

    private struct Known {
        let tab: String
        let kind: Kind
        /// An exact label, or a regular expression when `isPattern` is true (the date changes every day).
        let label: String
        var isPattern = false
        let reason: String
    }

    private static let systemHeader = "標準の Section 見出し。アプリは色を上書きしていない（#25 で調査）"
    private static let underBar = "下部のバー（保存バー・タブバー）に重なる位置。バーの素材の上で測られた可能性がある（未検証、#25 で調査）"
    private static let dynamicTypeUnknown = "標準の Text / Section / Button でも出ており、原因は未調査（#25 で調査）"
    private static let secondaryText = "副次テキストまたは選択中の表示の色（未検証、#25 で調査）"
    private static let tintedButton = "標準の Button（アクセントカラーの文字）。アクセントカラーの見直しで解消できる可能性がある（未検証、#25 で調査）"

    private static let knownIssues: [Known] = [
        Known(tab: "入力", kind: .contrastFailed, label: "保存", reason: underBar),
        Known(tab: "入力", kind: .contrastFailed, label: "日付", reason: underBar),
        Known(tab: "入力", kind: .contrastFailed, label: #"^\d{4}年\d{1,2}月\d{1,2}日$"#, isPattern: true, reason: underBar),
        Known(tab: "入力", kind: .contrastFailed, label: "支払元・入金先", reason: underBar),
        Known(tab: "入力", kind: .contrastNearlyPassed, label: "食費", reason: secondaryText),
        Known(tab: "入力", kind: .contrastNearlyPassed, label: "長押しで起動時の初期ジャンルに設定", reason: secondaryText),
        Known(tab: "入力", kind: .dynamicType, label: "その他", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .contrastFailed, label: "シナリオ銀行 300,000円", reason: underBar),
        Known(tab: "ホーム", kind: .contrastFailed, label: "カテゴリ別支出", reason: underBar),
        Known(tab: "ホーム", kind: .contrastFailed, label: "支出はありません。", reason: underBar),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "当月の実収支（利用日基準）", reason: systemHeader),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "口座とカード", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "家計を管理", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "生活コストを管理", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "予定と通知", reason: systemHeader),
        Known(tab: "管理", kind: .dynamicType, label: "予定と通知", reason: dynamicTypeUnknown),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "すぐ登録", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "サブスクを追加", reason: tintedButton),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "分割払いを登録", reason: tintedButton),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "所有物を追加", reason: tintedButton),
        Known(tab: "管理", kind: .contrastFailed, label: "リマインダー", reason: underBar),
        Known(tab: "設定", kind: .contrastFailed, label: "予算を保存", reason: underBar),
        Known(tab: "設定", kind: .contrastFailed, label: "使用率 0.0%", reason: underBar),
        Known(tab: "設定", kind: .contrastNearlyPassed, label: "ジャンル", reason: systemHeader),
        Known(tab: "設定", kind: .contrastNearlyPassed, label: "予算・通知", reason: systemHeader),
        Known(tab: "設定", kind: .contrastNearlyPassed, label: "月間予算", reason: systemHeader),
        Known(tab: "設定", kind: .dynamicType, label: "予算 100,000円", reason: dynamicTypeUnknown),
        Known(tab: "設定", kind: .dynamicType, label: "使用額 0円", reason: dynamicTypeUnknown),
        Known(tab: "設定", kind: .dynamicType, label: "残額 100,000円", reason: dynamicTypeUnknown),
        Known(tab: "設定", kind: .dynamicType, label: "使用率 0.0%", reason: dynamicTypeUnknown)
    ]

    /// CI showed that some findings arrive without an element (`issue.element == nil`) even though the
    /// same finding had one in an earlier run. Those cannot be matched by label, so each one uses up one
    /// baseline entry of the same tab and kind that no labelled finding has named: an extra finding fails.
    private final class Baseline {
        var unclaimed: [Int]
        init(tab: String) {
            unclaimed = AccessibilityAuditUITests.knownIssues.indices
                .filter { AccessibilityAuditUITests.knownIssues[$0].tab == tab }
        }
    }

    private func isKnown(_ issue: XCUIAccessibilityAuditIssue, tab: String, baseline: Baseline) -> Bool {
        guard let kind = Kind.allCases.first(where: { issue.compactDescription.hasPrefix($0.rawValue) }) else {
            return false
        }
        guard let element = issue.element else {
            guard let position = baseline.unclaimed.firstIndex(where: { Self.knownIssues[$0].kind == kind }) else {
                return false
            }
            baseline.unclaimed.remove(at: position)
            return true
        }
        let label = element.label
        guard let index = Self.knownIssues.firstIndex(where: { known in
            guard known.tab == tab, known.kind == kind else { return false }
            return known.isPattern ? label.range(of: known.label, options: .regularExpression) != nil
                                   : label == known.label
        }) else { return false }
        baseline.unclaimed.removeAll { $0 == index }
        return true
    }

    @MainActor private func audit(tab: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "withContracts"]
        app.launch()
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 10), tab)
        button.tap()
        let baseline = Baseline(tab: tab)
        try app.performAccessibilityAudit { issue in
            let known = self.isKnown(issue, tab: tab, baseline: baseline)
            if !known {
                // The log is the only place the details show up in CI; keep it for every new issue.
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
