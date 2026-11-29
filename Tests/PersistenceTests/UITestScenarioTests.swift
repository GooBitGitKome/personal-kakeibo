import Foundation
import XCTest
import PersonalKakeiboDomain

final class UITestScenarioTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Month.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @MainActor func testEmptyHasOnlyTheSeededCategories() throws {
        let snapshot = try UITestScenario.makeStore(named: "empty", now: date(2026, 5, 15)).snapshot()
        XCTAssertEqual(snapshot.categories.count, 9)
        XCTAssertTrue(snapshot.finance.accounts.isEmpty)
        XCTAssertTrue(snapshot.finance.contracts.isEmpty)
        XCTAssertTrue(snapshot.transactions.isEmpty)
        XCTAssertTrue(snapshot.budgets.isEmpty)
    }

    @MainActor func testAccountsOnlyHasAPayerAndALiabilityAccountAndNothingElse() throws {
        let snapshot = try UITestScenario.makeStore(named: "accountsOnly", now: date(2026, 5, 15)).snapshot()
        let kinds = Set(snapshot.finance.accounts.map(\.kind))
        XCTAssertEqual(snapshot.finance.accounts.count, 2)
        XCTAssertEqual(kinds, [.bank, .creditCard])
        XCTAssertTrue(snapshot.finance.contracts.isEmpty)
        XCTAssertTrue(snapshot.transactions.isEmpty)
    }

    /// The scenario must give the same screens on any run date, including the end and the start of a month.
    @MainActor func testWithContractsHasNoMissingOrDuplicateMonthsOnAnyRunDate() throws {
        let runDates = [date(2026, 1, 31), date(2026, 2, 28), date(2026, 3, 1), date(2026, 12, 31), date(2028, 2, 29)]
        for now in runDates {
            let snapshot = try UITestScenario.makeStore(named: "withContracts", now: now).snapshot()
            let note = "run date \(now)"
            XCTAssertEqual(snapshot.finance.accounts.count, 3, note)
            XCTAssertEqual(snapshot.finance.contracts.count, 2, note)
            XCTAssertEqual(snapshot.budgets.map(\.monthKey), [Month(date: now).key], note)

            let subscription = try XCTUnwrap(snapshot.finance.contracts.first { $0.kind == .subscription }, note)
            let installment = try XCTUnwrap(snapshot.finance.contracts.first { $0.kind == .installment }, note)
            for contract in [subscription, installment] {
                let keys = snapshot.finance.payments
                    .filter { $0.contractId == contract.id && $0.status == .pending }
                    .map { Month(date: $0.dueDate).key }
                XCTAssertEqual(keys.count, Set(keys).count, "duplicate month: \(note)")
                let this = Month(date: now), next = this.shifted(1)
                XCTAssertTrue(keys.contains(this.key), "missing this month: \(note)")
                XCTAssertTrue(keys.contains(next.key), "missing next month: \(note)")
            }
            let installmentCount = snapshot.finance.payments.filter { $0.contractId == installment.id }.count
            XCTAssertEqual(installmentCount, 12, note)
        }
    }

    @MainActor func testUnknownScenarioFailsWithoutCreatingData() {
        XCTAssertThrowsError(try UITestScenario.makeStore(named: "nope")) { error in
            XCTAssertTrue(error is UITestScenario.Failure)
            XCTAssertTrue(error.localizedDescription.contains("nope"))
        }
    }

    func testIsolatedDefaultsCarryOnlyTheWelcomeFlag() throws {
        let launchSuite = "kakeibo.uitest.launch." + UUID().uuidString
        let launch = try XCTUnwrap(UserDefaults(suiteName: launchSuite))
        defer {
            launch.removePersistentDomain(forName: launchSuite)
            UserDefaults(suiteName: UITestScenario.suiteName)?
                .removePersistentDomain(forName: UITestScenario.suiteName)
        }
        launch.set(true, forKey: "hasCompletedWelcome")
        launch.set(UUID().uuidString, forKey: "defaultExpense")

        let isolated = try UITestScenario.isolatedDefaults(launch: launch)
        XCTAssertTrue(isolated.bool(forKey: "hasCompletedWelcome"))
        XCTAssertNil(isolated.string(forKey: "defaultExpense"))
        launch.set(false, forKey: "hasCompletedWelcome")
        XCTAssertFalse(try UITestScenario.isolatedDefaults(launch: launch).bool(forKey: "hasCompletedWelcome"))
    }

    func testNoScenarioIsRequestedWithoutTheLaunchArgument() throws {
        let suite = "kakeibo.uitest.none." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertNil(UITestScenario.requestedName(defaults))
        defaults.set("empty", forKey: UITestScenario.argumentKey)
        XCTAssertEqual(UITestScenario.requestedName(defaults), "empty")
    }
}
