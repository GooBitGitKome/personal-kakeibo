import XCTest

/// The installment registration screen, started from the `empty` scenario (no accounts at all).
final class InstallmentRegistrationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func openRegistration() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedWelcome", "YES", "-uiTestScenario", "empty"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["管理"].waitForExistence(timeout: 10))
        app.tabBars.buttons["管理"].tap()
        let contracts = app.buttons["サブスク・分割払い・保険"]
        XCTAssertTrue(contracts.waitForExistence(timeout: 5))
        contracts.tap()
        let add = app.buttons["contracts.addInstallment"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(app.navigationBars["分割払いを登録"].waitForExistence(timeout: 5))
        return app
    }

    /// On a small iPhone the keyboard covers the bottom of the form; close it with the button above the keyboard,
    /// as a user would, before scrolling to the rows there.
    @MainActor private func hideKeyboard(in app: XCUIApplication) {
        let close = app.buttons["installment.hideKeyboard"]
        guard app.keyboards.firstMatch.exists, close.exists else { return }
        close.tap()
        let gone = NSPredicate(format: "exists == false")
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: app.keyboards.firstMatch)], timeout: 3)
    }

    /// The form is lazy: a row below the fold does not exist until it is scrolled into view.
    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        hideKeyboard(in: app)
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists && element.isHittable, "not reachable: \(element)")
    }

    @MainActor private func scrollToTop(of app: XCUIApplication) {
        let name = app.textFields["installment.name"]
        for _ in 0..<6 where !name.exists { app.swipeDown() }
    }

    @MainActor private func type(_ text: String, into field: XCUIElement, replacing: Bool = false) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        if replacing {
            // The number is right-aligned: a tap in the middle of the field puts the caret before it, and
            // deleting there removes nothing. Tap the trailing edge so the caret goes after the text.
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
            let current = (field.value as? String) ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        } else {
            field.tap()
        }
        field.typeText(text)
    }

    @MainActor func testRegistrationIsBlockedUntilAccountsExist() {
        let app = openRegistration()
        let save = app.navigationBars.buttons["installment.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)

        let name = app.textFields["installment.name"]
        name.tap()
        name.typeText("パソコン")
        XCTAssertFalse(save.isEnabled)

        // The form is lazy: the explanation sits below the fold and exists only once scrolled into view.
        let problem = app.staticTexts["installment.problem"]
        hideKeyboard(in: app)
        for _ in 0..<5 where !problem.exists { app.swipeUp() }
        XCTAssertTrue(problem.exists)
        app.navigationBars.buttons["キャンセル"].tap()
        XCTAssertTrue(app.buttons["contracts.addInstallment"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testFeeFreeEstimateAndAccountsCreatedInlineLeadToARegisteredPlan() {
        let app = openRegistration()
        type("パソコン", into: app.textFields["installment.name"])
        type("100000", into: app.textFields["installment.principal"])
        type("3", into: app.textFields["installment.cycles"], replacing: true)

        let estimate = app.staticTexts["installment.estimate"]
        XCTAssertTrue(estimate.waitForExistence(timeout: 5))
        XCTAssertTrue(estimate.label.contains("33,333円"), estimate.label)
        XCTAssertTrue(estimate.label.contains("最終回 33,334円"), estimate.label)

        let save = app.navigationBars.buttons["installment.save"]
        XCTAssertFalse(save.isEnabled)

        let addPayer = app.buttons["installment.addPayer"]
        reveal(addPayer, in: app)
        addPayer.tap()
        XCTAssertTrue(app.navigationBars["支払元を追加"].waitForExistence(timeout: 5))
        type("テスト銀行", into: app.textFields["quickAccount.name"])
        app.navigationBars.buttons["quickAccount.create"].tap()

        let addLiability = app.buttons["installment.addLiability"]
        reveal(addLiability, in: app)
        addLiability.tap()
        XCTAssertTrue(app.navigationBars["未払口座を追加"].waitForExistence(timeout: 5))
        type("テストカード", into: app.textFields["quickAccount.name"])
        app.navigationBars.buttons["quickAccount.create"].tap()

        // The typed values survive the two sheets, and both new accounts are already selected.
        scrollToTop(of: app)
        XCTAssertEqual(app.textFields["installment.name"].value as? String, "パソコン")
        let enabled = NSPredicate(format: "isEnabled == true")
        wait(for: [XCTNSPredicateExpectation(predicate: enabled, object: save)], timeout: 10)
        save.tap()
        XCTAssertTrue(app.staticTexts["パソコン"].waitForExistence(timeout: 10))
        app.terminate()
    }

    @MainActor func testCancellingAccountCreationCreatesNothing() {
        let app = openRegistration()
        type("パソコン", into: app.textFields["installment.name"])
        let addPayer = app.buttons["installment.addPayer"]
        reveal(addPayer, in: app)
        addPayer.tap()
        XCTAssertTrue(app.navigationBars["支払元を追加"].waitForExistence(timeout: 5))
        type("やめる口座", into: app.textFields["quickAccount.name"])
        // The registration screen below the sheet has a cancel button too; name the sheet's navigation bar.
        app.navigationBars["支払元を追加"].buttons["キャンセル"].tap()
        XCTAssertTrue(app.navigationBars["分割払いを登録"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["installment.addPayer"].exists)
        scrollToTop(of: app)
        XCTAssertEqual(app.textFields["installment.name"].value as? String, "パソコン")
        app.terminate()
    }

    @MainActor func testFeeToggleIsOffByDefaultAndShowsTheTotalWhenOn() {
        let app = openRegistration()
        let toggle = app.switches["installment.hasFee"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.textFields["installment.total"].exists)
        // A tap in the middle of the row misses the switch; tap its trailing edge.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(app.textFields["installment.total"].waitForExistence(timeout: 5))

        type("100000", into: app.textFields["installment.principal"])
        type("110000", into: app.textFields["installment.total"])
        type("10", into: app.textFields["installment.cycles"], replacing: true)
        let estimate = app.staticTexts["installment.estimate"]
        XCTAssertTrue(estimate.waitForExistence(timeout: 5))
        XCTAssertTrue(estimate.label.contains("11,000円"), estimate.label)
        app.terminate()
    }

    @MainActor func testDetailsAreFoldedByDefaultAndOpenWithTheButton() {
        let app = openRegistration()
        // Opened before anything is typed: with the number pad up, a button near the bottom edge can sit under it.
        let bonus = app.switches["installment.useBonus"]
        XCTAssertFalse(bonus.exists)
        let details = app.buttons["installment.detailsToggle"]
        reveal(details, in: app)
        XCTAssertEqual(details.value as? String, "閉じています")
        details.tap()
        let opened = NSPredicate(format: "value == %@", "開いています")
        wait(for: [XCTNSPredicateExpectation(predicate: opened, object: details)], timeout: 5)
        for _ in 0..<6 where !bonus.exists { app.swipeUp() }
        XCTAssertTrue(bonus.exists)
        app.terminate()
    }

    @MainActor func testNumberFieldsShowTheirNameAndUnitEvenWhenFilled() {
        let app = openRegistration()
        // The cycle count starts as "12"; without a visible name and unit it is a bare number.
        let cycles = app.textFields["installment.cycles"]
        XCTAssertTrue(cycles.waitForExistence(timeout: 5))
        XCTAssertEqual(cycles.value as? String, "12")
        XCTAssertEqual(cycles.label, "支払回数（回）")
        XCTAssertTrue(app.staticTexts["支払回数"].exists)

        type("100000", into: app.textFields["installment.principal"])
        XCTAssertEqual(app.textFields["installment.principal"].label, "購入額（元本）（円）")
        XCTAssertTrue(app.staticTexts["購入額（元本）"].exists)
        app.terminate()
    }

    @MainActor private func control(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor private func chooseCategory(_ name: String, in app: XCUIApplication) {
        let picker = control("installment.category", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let option = app.buttons[name].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
    }

    @MainActor func testExpenseCategoryIsOnTheFirstScreenAndSelectable() {
        let app = openRegistration()
        // On the first screen with the details still folded: the asset switch, which lives in the details, is not there.
        let category = control("installment.category", in: app)
        XCTAssertTrue(category.waitForExistence(timeout: 5))
        XCTAssertTrue(category.isHittable)
        XCTAssertFalse(app.switches["installment.registerAsset"].exists)

        chooseCategory("交通費", in: app)
        let deadline = Date().addingTimeInterval(5)
        func shown() -> Bool { ((category.value as? String) ?? "").contains("交通費") || category.label.contains("交通費") }
        while Date() < deadline && !shown() { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
        XCTAssertTrue(shown(), "label: \(category.label), value: \(String(describing: category.value))")

        // Without the asset registration the screen says what registering it would do.
        let hint = control("installment.assetHint", in: app)
        for _ in 0..<6 where !hint.exists { app.swipeUp() }
        XCTAssertTrue(hint.exists)
        app.terminate()
    }

    @MainActor func testAssetFieldsShowTheEstimateAndRejectAnOutOfRangeLife() {
        let app = openRegistration()
        chooseCategory("交通費", in: app)
        type("パソコン", into: app.textFields["installment.name"])
        type("120000", into: app.textFields["installment.principal"])

        let details = app.buttons["installment.detailsToggle"]
        reveal(details, in: app)
        details.tap()
        let assetSwitch = app.switches["installment.registerAsset"]
        // The number pad is still up from the amount; put it away so it cannot cover the switch.
        app.navigationBars["分割払いを登録"].tap()
        // A tap in the middle of the row misses the switch, and on some simulators the trailing edge does too.
        // Tap until the switch reports on, first the trailing edge, then the switch itself.
        for attempt in 0..<3 where (assetSwitch.value as? String) != "1" {
            reveal(assetSwitch, in: app)
            if attempt == 0 {
                assetSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            } else {
                assetSwitch.switches.firstMatch.exists ? assetSwitch.switches.firstMatch.tap() : assetSwitch.tap()
            }
        }
        XCTAssertEqual(assetSwitch.value as? String, "1", "the asset switch did not turn on")

        let years = app.textFields["installment.usefulYears"]
        let months = app.textFields["installment.usefulMonths"]
        let residual = app.textFields["installment.residual"]
        let kind = app.textFields["installment.assetKind"]
        // The new rows are below the fold of the lazy form: scroll the lowest one into view so all of them exist.
        XCTAssertTrue(years.waitForExistence(timeout: 10))
        reveal(kind, in: app)
        XCTAssertTrue(months.exists)
        XCTAssertEqual(years.value as? String, "3")
        XCTAssertEqual(months.value as? String, "0")
        // The kind follows the selected expense category until it is typed over.
        XCTAssertEqual(kind.value as? String, "交通費")

        type("12000", into: residual, replacing: true)
        let estimate = app.staticTexts["installment.assetEstimate"]
        XCTAssertTrue(estimate.waitForExistence(timeout: 5))
        XCTAssertTrue(estimate.label.contains("毎月 約3,000円 × 36か月"), estimate.label)

        // Months run 0...11: 12 is rejected, the reason is shown and the estimate goes away.
        type("12", into: months, replacing: true)
        let problem = app.staticTexts["installment.problem"]
        for _ in 0..<6 where !problem.exists { app.swipeUp() }
        XCTAssertTrue(problem.waitForExistence(timeout: 5))
        XCTAssertTrue(problem.label.contains("0〜11"), problem.label)
        let gone = NSPredicate(format: "exists == false")
        wait(for: [XCTNSPredicateExpectation(predicate: gone, object: estimate)], timeout: 5)
        app.terminate()
    }
}
