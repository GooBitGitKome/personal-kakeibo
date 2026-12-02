import XCTest
@testable import PersonalKakeiboDomain

final class HistoryPaymentsTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Month.calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    private let category = UUID()
    private lazy var bank = FinanceAccount(name: "銀行", kind: .bank, openingDate: date(2026, 1, 1), openingBalance: 0)
    private let december = Month(date: Month.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!)

    private func contract(_ name: String, _ kind: ContractKind, totalPayment: Int64? = nil) -> FinanceContract {
        var value = FinanceContract(name: name, kind: kind, categoryId: category, expectedAmount: 1_000,
                                    startDate: date(2026, 11, 1), firstDueDate: date(2026, 11, 1))
        value.totalPayment = totalPayment
        value.paymentAccountId = bank.id
        return value
    }

    private func payment(_ contract: FinanceContract, due: Date, status: ScheduledPaymentStatus = .pending,
                         amount: Int64 = 1_000, settlement: UUID? = nil) -> ScheduledPayment {
        ScheduledPayment(contractId: contract.id, seriesId: contract.seriesId, cycleIndex: 0, dueDate: due,
                         coverageStart: due, expectedAmount: amount,
                         actualAmount: status == .recorded ? amount : nil,
                         principalAmount: status == .recorded ? amount - 100 : nil,
                         interestAmount: status == .recorded ? 100 : nil,
                         status: status, settlementEventId: settlement)
    }

    private func rows(_ payments: [ScheduledPayment], _ contracts: [FinanceContract],
                      postings: [AccountPosting] = []) -> [HistoryPaymentRow] {
        FinanceRules.historyPayments(payments: payments, contracts: contracts, accounts: [bank],
                                     postings: postings, month: december)
    }

    func testPendingPaymentsOfEveryKindAreListedForTheMonthTheyFallDueIn() {
        let subscription = contract("配信", .subscription)
        let installment = contract("パソコン", .installment, totalPayment: 12_000)
        let loan = contract("ローン", .loan)
        let all = [
            payment(subscription, due: date(2026, 12, 20)),
            payment(installment, due: date(2026, 12, 5), amount: 10_100),
            payment(loan, due: date(2026, 12, 31)),
            payment(subscription, due: date(2027, 1, 1)),
            payment(subscription, due: date(2026, 11, 30))]
        let result = rows(all, [subscription, installment, loan])
        XCTAssertEqual(result.map(\.contractName), ["パソコン", "配信", "ローン"])
        XCTAssertEqual(result.map(\.date), [date(2026, 12, 5), date(2026, 12, 20), date(2026, 12, 31)])
        XCTAssertTrue(result.allSatisfy { $0.phase == .scheduled && $0.accountName == "銀行" })
        XCTAssertEqual(result.first?.amount, 10_100)
    }

    func testARecordedInstallmentPaymentIsListedByItsSettlementDateWithItsSplit() {
        let installment = contract("パソコン", .installment, totalPayment: 12_000)
        let event = UUID()
        // Due in November, paid on 3 December: it belongs to December.
        let paid = payment(installment, due: date(2026, 11, 10), status: .recorded, amount: 10_100, settlement: event)
        let settlement = AccountPosting(accountId: bank.id, eventId: event, kind: .loanSettlement,
                                        date: date(2026, 12, 3), amount: -10_100)
        let result = rows([paid], [installment], postings: [settlement])
        XCTAssertEqual(result.count, 1)
        let row = result[0]
        XCTAssertEqual(row.phase, .recorded)
        XCTAssertEqual(row.date, date(2026, 12, 3))
        XCTAssertEqual(row.amount, 10_100)
        XCTAssertEqual(row.principal, 10_000)
        XCTAssertEqual(row.interest, 100)
        XCTAssertTrue(rows([paid], [installment]).isEmpty, "without the settlement it falls back to the due date")
    }

    func testARecordedSubscriptionPaymentIsNotListedBecauseItIsATransaction() {
        let subscription = contract("配信", .subscription)
        let paid = payment(subscription, due: date(2026, 12, 10), status: .recorded)
        XCTAssertTrue(rows([paid], [subscription]).isEmpty)
    }

    func testSkippedAndCancelledPaymentsAndPaymentsWithoutAContractAreLeftOut() {
        let subscription = contract("配信", .subscription)
        let stray = contract("契約なし", .subscription)
        let all = [payment(subscription, due: date(2026, 12, 10), status: .skipped),
                   payment(subscription, due: date(2026, 12, 11), status: .cancelled),
                   payment(stray, due: date(2026, 12, 12))]
        XCTAssertTrue(rows(all, [subscription]).isEmpty)
    }

    func testAPaymentWithoutAnAccountHasNoAccountName() {
        var subscription = contract("配信", .subscription)
        subscription.paymentAccountId = nil
        XCTAssertNil(rows([payment(subscription, due: date(2026, 12, 10))], [subscription]).first?.accountName)
    }
}
