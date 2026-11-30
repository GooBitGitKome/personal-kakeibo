import XCTest
@testable import PersonalKakeiboDomain

final class CommitmentOverviewTests: XCTestCase {
    private let category = UUID()
    private let month = try! Month(key: "2026-11")

    private func day(_ month: Int, _ day: Int) -> Date {
        Month.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func contract(_ kind: ContractKind, amount: Int64, unit: BillingUnit = .month,
                          status: ContractStatus = .active) -> FinanceContract {
        FinanceContract(name: kind.rawValue + String(amount), kind: kind, categoryId: category,
                        expectedAmount: amount, interval: BillingInterval(count: 1, unit: unit),
                        startDate: day(1, 1), firstDueDate: day(1, 1), status: status)
    }

    private func payment(_ contract: FinanceContract, amount: Int64, due: Date) -> ScheduledPayment {
        ScheduledPayment(contractId: contract.id, seriesId: contract.seriesId, cycleIndex: 0,
                         dueDate: due, coverageStart: due, expectedAmount: amount)
    }

    private func overview(_ contracts: [FinanceContract], _ payments: [ScheduledPayment] = [],
                          budget: Int64? = nil) throws -> CommitmentOverview {
        try FinanceRules.commitmentOverview(contracts: contracts, pendingPayments: payments,
                                            month: month, budget: budget)
    }

    func testAYearlySubscriptionIsAThousandAMonth() throws {
        let result = try overview([contract(.subscription, amount: 12_000, unit: .year)])
        XCTAssertEqual(result.monthlyEstimate, 1_000)
    }

    func testEndedContractsInstallmentsAndLoansAreNotInTheEstimate() throws {
        let contracts = [contract(.subscription, amount: 1_000),
                         contract(.insurance, amount: 3_000),
                         contract(.fixedCost, amount: 500),
                         contract(.subscription, amount: 9_999, status: .ended),
                         contract(.installment, amount: 8_000),
                         contract(.loan, amount: 20_000)]
        XCTAssertEqual(try overview(contracts).monthlyEstimate, 4_500)
    }

    func testThisMonthsInstallmentAndLoanPaymentsAreCountedSeparately() throws {
        let subscription = contract(.subscription, amount: 1_000)
        let installment = contract(.installment, amount: 8_000)
        let loan = contract(.loan, amount: 20_000)
        let payments = [payment(installment, amount: 8_000, due: day(11, 20)),
                        payment(loan, amount: 5_000, due: day(11, 1)),
                        payment(installment, amount: 8_000, due: day(12, 20)),
                        payment(installment, amount: 8_000, due: day(10, 31))]
        let result = try overview([subscription, installment, loan], payments)
        XCTAssertEqual(result.monthlyEstimate, 1_000)
        XCTAssertEqual(result.installmentAndLoanDue, 13_000)
        XCTAssertEqual(result.total, 14_000)
    }

    func testUnconfirmedSubscriptionsOfTheMonthAreCountedAndEndedOnesAreNot() throws {
        let netflix = contract(.subscription, amount: 1_490)
        let spotify = contract(.subscription, amount: 980)
        let old = contract(.subscription, amount: 700, status: .ended)
        let insurance = contract(.insurance, amount: 3_000)
        let payments = [payment(netflix, amount: 1_490, due: day(11, 5)),
                        payment(spotify, amount: 980, due: day(11, 28)),
                        payment(spotify, amount: 980, due: day(12, 28)),
                        payment(old, amount: 700, due: day(11, 5)),
                        payment(insurance, amount: 3_000, due: day(11, 5))]
        let result = try overview([netflix, spotify, old, insurance], payments)
        XCTAssertEqual(result.unconfirmedSubscriptionCount, 2)
        XCTAssertEqual(result.unconfirmedSubscriptionAmount, 2_470)
    }

    func testTheShareOfTheBudgetIsAWholePercent() throws {
        let subscription = contract(.subscription, amount: 40_000)
        let installment = contract(.installment, amount: 20_000)
        let result = try overview([subscription, installment],
                                  [payment(installment, amount: 20_000, due: day(11, 10))], budget: 100_000)
        XCTAssertEqual(result.total, 60_000)
        XCTAssertEqual(result.budgetPercent, 60)
        XCTAssertFalse(result.exceedsBudget)
    }

    func testExceedingTheBudgetIsReported() throws {
        let result = try overview([contract(.subscription, amount: 120_000)], budget: 100_000)
        XCTAssertEqual(result.budgetPercent, 120)
        XCTAssertTrue(result.exceedsBudget)
        let exact = try overview([contract(.subscription, amount: 100_000)], budget: 100_000)
        XCTAssertEqual(exact.budgetPercent, 100)
        XCTAssertFalse(exact.exceedsBudget)
    }

    func testWithoutABudgetThereIsNoShare() throws {
        let result = try overview([contract(.subscription, amount: 1_000)], budget: nil)
        XCTAssertNil(result.budgetPercent)
        XCTAssertFalse(result.exceedsBudget)
    }

    func testNothingRegisteredGivesZeros() throws {
        let result = try overview([], budget: 50_000)
        XCTAssertEqual(result, CommitmentOverview(monthlyEstimate: 0, installmentAndLoanDue: 0,
            unconfirmedSubscriptionCount: 0, unconfirmedSubscriptionAmount: 0,
            total: 0, budgetPercent: 0, exceedsBudget: false))
    }
}
