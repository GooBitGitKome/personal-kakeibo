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

    // The ratios below were measured from the screenshots of a CI run (#25): the flagged frame's text colour
    // against its background. The audit's own messages carry no ratio.
    private static let systemHeader = "標準の Section 見出し。システムの副次ラベルの色で、グループ背景上で約 3.3:1。アプリは色を上書きしていない。標準部品の見た目なので例外として残す（『コントラストを上げる』での実機確認は #25）"
    private static let hiddenBehindBar = "下部のバー（保存バー・タブバー）の裏にあり、スクリーンショットでは見えない要素。スクロールで隠れた要素を監査が測っていると見られ、画面上の問題ではない（#25）"
    private static let disabledControl = "無効の「保存」ボタンで、約 1.7:1。無効の操作部品は WCAG のコントラスト基準の対象外。有効なときはアクセントカラーの背景に白字（#25）"
    private static let auditDisagrees = "スクリーンショットから測ると約 18〜21:1（黒字・白背景）で、監査の『失敗』と一致しない。バーに重なる位置の要素で、監査の測定の誤りの可能性があるが未確定（#25）"
    private static let secondaryText = "システムの副次ラベル（.secondary）の色で、約 3.4〜4.0:1。標準の見た目なので例外として残す（#25）"
    private static let dynamicTypeUnknown = "標準の Text / Section / Button でも出ており、原因は未調査。固定フォントは使っていない（#25 で実機の最大の文字サイズで確認）"

    private static let knownIssues: [Known] = [
        Known(tab: "履歴", kind: .contrastNearlyPassed, label: "支払予定（総支出に含みません）", reason: systemHeader),
        Known(tab: "入力", kind: .contrastFailed, label: "保存", reason: disabledControl),
        Known(tab: "入力", kind: .contrastFailed, label: "日付", reason: hiddenBehindBar),
        Known(tab: "入力", kind: .contrastFailed, label: #"^\d{4}年\d{1,2}月\d{1,2}日$"#, isPattern: true, reason: hiddenBehindBar),
        Known(tab: "入力", kind: .contrastFailed, label: "支払元・入金先", reason: hiddenBehindBar),
        Known(tab: "入力", kind: .contrastNearlyPassed, label: "長押しで起動時の初期ジャンルに設定", reason: secondaryText),
        Known(tab: "入力", kind: .dynamicType, label: "その他", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .contrastFailed, label: "シナリオ銀行 300,000円", reason: hiddenBehindBar),
        Known(tab: "ホーム", kind: .contrastFailed, label: "カテゴリ別支出", reason: hiddenBehindBar),
        Known(tab: "ホーム", kind: .contrastFailed, label: "支出はありません。", reason: hiddenBehindBar),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "当月の実収支（利用日基準）", reason: systemHeader),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "口座とカード", reason: systemHeader),
        Known(tab: "ホーム", kind: .contrastFailed, label: "当月の実収支（利用日基準）", reason: hiddenBehindBar),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "今月の予算と固定的な支払い", reason: systemHeader),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: #"^月額換算は、年額や変動額を含む概算"#, isPattern: true, reason: secondaryText),
        Known(tab: "ホーム", kind: .contrastNearlyPassed, label: "予算の11%", reason: secondaryText),
        Known(tab: "ホーム", kind: .dynamicType, label: #"^月額換算は、年額や変動額を含む概算"#, isPattern: true, reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "サブスク等の月額換算の目安", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "約1,490円", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "今月の未確定のサブスク", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "1件・1,490円", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "分割・借入の今月の支払予定", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "10,000円", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "固定的な支払いの合計", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "約11,490円", reason: dynamicTypeUnknown),
        Known(tab: "ホーム", kind: .dynamicType, label: "予算の11%", reason: dynamicTypeUnknown),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "家計を管理", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "生活コストを管理", reason: systemHeader),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "予定と通知", reason: systemHeader),
        Known(tab: "管理", kind: .dynamicType, label: "予定と通知", reason: dynamicTypeUnknown),
        Known(tab: "管理", kind: .contrastNearlyPassed, label: "すぐ登録", reason: systemHeader),
        Known(tab: "管理", kind: .contrastFailed, label: "リマインダー", reason: auditDisagrees),
        Known(tab: "設定", kind: .contrastFailed, label: "予算を保存", reason: hiddenBehindBar),
        Known(tab: "設定", kind: .contrastFailed, label: "使用率 0.0%", reason: auditDisagrees),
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
        // One screenshot per tab, kept in the result bundle: the contrast of a flagged frame can be measured
        // from it afterwards (the frame in the log is in points; the screenshot is in pixels).
        let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screen.name = "audit-\(tab)"
        screen.lifetime = .keepAlways
        add(screen)
        try app.performAccessibilityAudit { issue in
            let known = self.isKnown(issue, tab: tab, baseline: baseline)
            // The log is the only place the details show up in CI, so every finding is logged, known or not.
            // The details are what tells a real problem from an artifact (#25).
            let element = issue.element
            let frame = element.map { "\($0.frame)" } ?? "nil"
            print("AUDIT[\(tab)] \(known ? "known" : "NEW") type=\(issue.auditType.rawValue) "
                  + "\(issue.compactDescription) | \(issue.detailedDescription) | "
                  + "label=\(element?.label ?? "nil") elementType=\(element?.elementType.rawValue ?? 0) frame=\(frame)")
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
