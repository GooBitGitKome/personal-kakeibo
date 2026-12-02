import XCTest
@testable import PersonalKakeiboDomain

final class PaymentRevertTests: XCTestCase {
    private let day = Month.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!

    private func plan() -> FinanceContract {
        var value = FinanceContract(name: "パソコン", kind: .installment, categoryId: UUID(), expectedAmount: 1_000,
                                    startDate: day, firstDueDate: day)
        value.totalPayment = 3_000
        return value
    }

    private func payment(_ contract: FinanceContract, _ index: Int, _ status: ScheduledPaymentStatus,
                         transactionId: UUID? = nil) -> ScheduledPayment {
        ScheduledPayment(contractId: contract.id, seriesId: contract.seriesId, cycleIndex: index, dueDate: day,
                         coverageStart: day, expectedAmount: 1_000, status: status, transactionId: transactionId)
    }

    private func state(_ contracts: [FinanceContract], _ payments: [ScheduledPayment],
                       refunds: [FinanceRefund] = [], postings: [AccountPosting] = []) -> FinanceState {
        var value = FinanceState()
        value.contracts = contracts; value.payments = payments; value.refunds = refunds; value.postings = postings
        return value
    }

    func testAPlanGoesBackToPendingOnlyFromItsNewestPayment() {
        let contract = plan()
        let first = payment(contract, 0, .recorded), second = payment(contract, 1, .recorded)
        let third = payment(contract, 2, .pending)
        let all = state([contract], [first, second, third])
        XCTAssertNil(FinanceRules.revertRefusal(of: second, to: .pending, in: all))
        XCTAssertEqual(FinanceRules.revertRefusal(of: first, to: .pending, in: all), .notLatest)
        XCTAssertEqual(FinanceRules.revertRefusal(of: second, to: .skipped, in: all), .statusNotAllowed)
        XCTAssertEqual(FinanceRules.revertRefusal(of: third, to: .pending, in: all), .notRecorded)
    }

    func testAPlanThatWasRebuiltOrCancelledCannotGoBack() {
        let contract = plan()
        let recorded = payment(contract, 0, .recorded)
        XCTAssertEqual(FinanceRules.revertRefusal(of: recorded, to: .pending,
            in: state([contract], [recorded, payment(contract, 1, .cancelled)])), .planChanged)
        let cancellation = AccountPosting(accountId: UUID(), eventId: contract.id, kind: .installmentCancellation,
                                          date: day, amount: -1_000)
        XCTAssertEqual(FinanceRules.revertRefusal(of: recorded, to: .pending,
            in: state([contract], [recorded], postings: [cancellation])), .planChanged)
    }

    func testOtherContractsGoBackToPendingOrSkippedUnlessRefunded() {
        let subscription = FinanceContract(name: "配信", kind: .subscription, categoryId: UUID(), expectedAmount: 1_000,
                                           startDate: day, firstDueDate: day)
        let id = UUID()
        let recorded = payment(subscription, 0, .recorded, transactionId: id)
        let all = state([subscription], [recorded])
        XCTAssertNil(FinanceRules.revertRefusal(of: recorded, to: .pending, in: all))
        XCTAssertNil(FinanceRules.revertRefusal(of: recorded, to: .skipped, in: all))
        XCTAssertEqual(FinanceRules.revertRefusal(of: recorded, to: .cancelled, in: all), .statusNotAllowed)
        let refunded = state([subscription], [recorded],
                             refunds: [FinanceRefund(originalTransactionId: id, date: day, amount: 100)])
        XCTAssertEqual(FinanceRules.revertRefusal(of: recorded, to: .pending, in: refunded), .refunded)
    }
}
