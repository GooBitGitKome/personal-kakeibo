import XCTest
@testable import PersonalKakeiboDomain

final class RecordLinkTests: XCTestCase {
    private let now = Month.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
    private let category = UUID()

    private func contract(_ kind: ContractKind, totalPayment: Int64? = nil) -> FinanceContract {
        var value = FinanceContract(name: "テスト", kind: kind, categoryId: category, expectedAmount: 1_000,
                                    startDate: now, firstDueDate: now)
        value.totalPayment = totalPayment
        return value
    }

    private func payment(of contract: FinanceContract, transactionId: UUID?) -> ScheduledPayment {
        ScheduledPayment(contractId: contract.id, seriesId: contract.seriesId, cycleIndex: 0, dueDate: now,
                         coverageStart: now, expectedAmount: 1_000, status: .recorded, transactionId: transactionId)
    }

    func testAnOrdinaryTransactionIsNotTied() {
        let link = FinanceRules.recordLink(of: UUID(), payments: [], contracts: [], refunds: [])
        XCTAssertEqual(link, .none)
        XCTAssertFalse(link.isLocked)
    }

    func testASubscriptionPaymentIsTiedButNotLocked() {
        let subscription = contract(.subscription)
        let id = UUID()
        let tied = payment(of: subscription, transactionId: id)
        let link = FinanceRules.recordLink(of: id, payments: [tied], contracts: [subscription], refunds: [])
        XCTAssertEqual(link, .simplePayment(tied, subscription))
        XCTAssertFalse(link.isLocked)
    }

    func testInstallmentAndLoanInterestAreLocked() {
        let installment = contract(.installment, totalPayment: 12_000)
        let loan = contract(.loan)
        for owner in [installment, loan] {
            let id = UUID()
            let tied = payment(of: owner, transactionId: id)
            let link = FinanceRules.recordLink(of: id, payments: [tied], contracts: [owner], refunds: [])
            XCTAssertEqual(link, .settlementPayment(tied), "\(owner.kind)")
            XCTAssertTrue(link.isLocked)
        }
    }

    func testARefundLocksWhateverTheTransactionIsTiedTo() {
        let subscription = contract(.subscription)
        let id = UUID()
        let tied = payment(of: subscription, transactionId: id)
        let refund = FinanceRefund(originalTransactionId: id, date: now, amount: 100)
        let link = FinanceRules.recordLink(of: id, payments: [tied], contracts: [subscription], refunds: [refund])
        XCTAssertEqual(link, .refunded)
        XCTAssertTrue(link.isLocked)
        XCTAssertEqual(FinanceRules.recordLink(of: id, payments: [], contracts: [], refunds: [refund]), .refunded)
    }

    func testAPaymentWhoseContractIsGoneIsNotChanged() {
        let missing = contract(.subscription)
        let id = UUID()
        let tied = payment(of: missing, transactionId: id)
        let link = FinanceRules.recordLink(of: id, payments: [tied], contracts: [], refunds: [])
        XCTAssertEqual(link, .settlementPayment(tied))
        XCTAssertTrue(link.isLocked)
    }

    func testOnlyTheTransactionOfThePaymentIsTied() {
        let subscription = contract(.subscription)
        let tied = payment(of: subscription, transactionId: UUID())
        XCTAssertEqual(FinanceRules.recordLink(of: UUID(), payments: [tied], contracts: [subscription], refunds: []), .none)
    }
}
