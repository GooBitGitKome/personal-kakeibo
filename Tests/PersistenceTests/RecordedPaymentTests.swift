import Foundation
import SwiftData
import XCTest
import PersonalKakeiboDomain
import PersonalKakeiboApplication

/// The records of a payment that has been confirmed: what the history may adjust, what is rewritten from the
/// management screen (and reflected in the payments that follow), what is taken back, and what stays locked.
final class RecordedPaymentTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Month.calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    private let far = Month.calendar.date(from: DateComponents(year: 2035, month: 1, day: 1))!

    private struct Setup {
        let store: Store
        let useCases: FinanceUseCases
        let bank: FinanceAccount
        let loan: FinanceAccount
        let category: PersonalKakeiboDomain.Category
    }

    @MainActor private func setup() throws -> Setup {
        let schema = Schema(versionedSchema: KakeiboSchema.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let store = Store(container: try ModelContainer(for: schema,
            migrationPlan: KakeiboMigrationPlan.self, configurations: config))
        try store.seed()
        let useCases = FinanceUseCases(repository: store)
        let start = date(2026, 10, 1)
        let bank = FinanceAccount(name: "銀行", kind: .bank, openingDate: start, openingBalance: 500_000)
        let loan = FinanceAccount(name: "未払", kind: .loan, openingDate: start, openingBalance: 0)
        try useCases.saveAccount(bank); try useCases.saveAccount(loan)
        let category = try XCTUnwrap(store.categories(type: .expense).first)
        return Setup(store: store, useCases: useCases, bank: bank, loan: loan, category: category)
    }

    /// A monthly subscription first due on `first`, with its payments generated.
    @MainActor private func subscribe(_ s: Setup, first: Date) throws -> FinanceContract {
        var contract = FinanceContract(name: "配信", kind: .subscription, categoryId: s.category.id,
                                       expectedAmount: 1_000, startDate: first, firstDueDate: first)
        contract.paymentAccountId = s.bank.id
        try s.useCases.saveContract(contract, effectiveFrom: date(2026, 10, 1))
        return contract
    }

    /// Records the earliest pending payment of a contract on `day`.
    @MainActor @discardableResult
    private func record(_ s: Setup, _ contract: FinanceContract, on day: Date, amount: Int64 = 1_000) throws -> ScheduledPayment {
        let finance = try s.store.snapshot().finance
        let payment = try XCTUnwrap(finance.payments
            .filter { $0.contractId == contract.id && $0.status == .pending }.min { $0.dueDate < $1.dueDate })
        try s.useCases.recordPayment(payment, amount: amount, categoryId: s.category.id, date: day,
                                     accountId: s.bank.id, memo: contract.name)
        return payment
    }

    /// An installment plan with interest (121,200 for 120,000 over 12 months) whose first payment is recorded.
    @MainActor private func installmentWithOnePaid(_ s: Setup, firstDue: Date, paidOn: Date) throws
        -> (contractId: UUID, payment: ScheduledPayment) {
        let id = try s.useCases.registerInstallment(.init(name: "パソコン", categoryId: s.category.id,
            principal: 120_000, totalPayment: 121_200, cycles: 12, purchaseDate: date(2026, 11, 1),
            firstDueDate: firstDue, paymentAccountId: s.bank.id, liabilityAccountId: s.loan.id))
        let finance = try s.store.snapshot().finance
        let payment = try XCTUnwrap(finance.payments.filter { $0.contractId == id && $0.status == .pending }
            .min { $0.dueDate < $1.dueDate })
        let split = try XCTUnwrap(try finance.suggestedSplit(for: payment, amount: payment.expectedAmount))
        try s.useCases.recordPayment(payment, amount: payment.expectedAmount, categoryId: s.category.id,
                                     date: paidOn, accountId: s.bank.id, principal: split.principal, memo: "パソコン")
        return (id, payment)
    }

    @MainActor private func transaction(_ s: Setup, memo: String) throws -> Transaction {
        try XCTUnwrap(try s.store.snapshot().transactions.first { $0.memo == memo })
    }

    // MARK: - The history adjusts a subscription's record, and nothing else

    @MainActor func testEditingASubscriptionRecordKeepsItsPaymentAndPostingInStep() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        var edited = try transaction(s, memo: "配信")
        edited.amount = 1_200
        edited.occurredAt = date(2026, 11, 15)
        try s.useCases.updateManual(edited, accountId: s.bank.id)

        let finance = try s.store.snapshot().finance
        let recorded = try XCTUnwrap(finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(recorded.status, .recorded)
        XCTAssertEqual(recorded.actualAmount, 1_200)
        XCTAssertEqual(recorded.dueDate, date(2026, 11, 10))
        let posting = try XCTUnwrap(finance.postings.first { $0.eventId == edited.id && $0.kind == .transaction })
        XCTAssertEqual(posting.date, date(2026, 11, 15))
        XCTAssertEqual(posting.amount, -1_200)
        // An adjustment of one record: the contract and the payments that follow stay as they were.
        XCTAssertEqual(finance.contracts.first { $0.id == contract.id }?.expectedAmount, 1_000)
        let next = try XCTUnwrap(finance.payments.filter { $0.contractId == contract.id && $0.status == .pending }
            .min { $0.dueDate < $1.dueDate })
        XCTAssertEqual(next.expectedAmount, 1_000)
        XCTAssertEqual(next.dueDate, date(2026, 12, 10))
    }

    @MainActor func testTheInterestOfAnInstallmentPaymentAndARefundedTransactionAreLocked() throws {
        let s = try setup()
        _ = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 12))
        let interest = try transaction(s, memo: "パソコン")
        var edited = interest
        edited.occurredAt = date(2026, 11, 20)
        let before = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.updateManual(edited, accountId: nil)) {
            XCTAssertEqual($0 as? FinanceError, .linkedToPayment)
        }
        XCTAssertThrowsError(try s.store.delete(id: interest.id)) {
            XCTAssertEqual($0 as? FinanceError, .linkedToPayment)
        }
        XCTAssertEqual(try s.store.snapshot(), before)

        let expense = Transaction(type: .expense, amount: 3_000, categoryId: s.category.id,
                                  occurredAt: date(2026, 11, 5), memo: "返金のある支出")
        try s.useCases.recordManual(expense, accountId: s.bank.id)
        try s.useCases.refund(originalTransactionId: expense.id, amount: 1_000, date: date(2026, 11, 6),
                              accountId: s.bank.id, memo: "")
        var changed = expense
        changed.memo = "変えない"
        let withRefund = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.updateManual(changed, accountId: s.bank.id)) {
            XCTAssertEqual($0 as? FinanceError, .refunded)
        }
        XCTAssertThrowsError(try s.store.delete(id: expense.id)) {
            XCTAssertEqual($0 as? FinanceError, .refunded)
        }
        XCTAssertEqual(try s.store.snapshot(), withRefund)
    }

    // MARK: - Management rewrites a subscription's record and what follows

    @MainActor func testRewritingASubscriptionPaymentReflectsTheAmountAndTheDayInTheFollowingPayments() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        try s.useCases.correctRecordedPayment(paymentId: payment.id, date: date(2026, 11, 15), amount: 1_200,
                                              categoryId: s.category.id, memo: "訂正")

        let snapshot = try s.store.snapshot()
        let finance = snapshot.finance
        let recorded = try XCTUnwrap(finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(recorded.status, .recorded)
        XCTAssertEqual(recorded.actualAmount, 1_200)
        XCTAssertEqual(recorded.dueDate, date(2026, 11, 10))
        let transaction = try XCTUnwrap(snapshot.transactions.first { $0.id == recorded.transactionId })
        XCTAssertEqual(transaction.amount, 1_200)
        XCTAssertEqual(transaction.occurredAt, date(2026, 11, 15))
        XCTAssertEqual(transaction.memo, "訂正")
        let posting = try XCTUnwrap(finance.postings.first { $0.eventId == transaction.id && $0.kind == .transaction })
        XCTAssertEqual(posting.date, date(2026, 11, 15))
        XCTAssertEqual(posting.amount, -1_200)

        // What follows takes the new amount and day. The month that is recorded is not generated a second time.
        let updated = try XCTUnwrap(finance.contracts.first { $0.id == contract.id })
        XCTAssertEqual(updated.expectedAmount, 1_200)
        XCTAssertEqual(Month.calendar.component(.day, from: updated.firstDueDate), 15)
        let pending = finance.payments.filter { $0.contractId == contract.id && $0.status == .pending }
            .sorted { $0.dueDate < $1.dueDate }
        XCTAssertFalse(pending.isEmpty)
        XCTAssertEqual(pending.first?.dueDate, date(2026, 12, 15))
        XCTAssertTrue(pending.allSatisfy { $0.expectedAmount == 1_200 })
        XCTAssertTrue(pending.allSatisfy { Month.calendar.component(.day, from: $0.dueDate) == 15 })
        let november = Month(date: date(2026, 11, 1))
        XCTAssertEqual(finance.payments.filter {
            $0.contractId == contract.id && $0.status != .cancelled && Month(date: $0.dueDate) == november }.count, 1)
        try s.useCases.ensurePayments(through: far)
        let later = try s.store.snapshot().finance
        XCTAssertEqual(later.payments.filter {
            $0.contractId == contract.id && $0.status != .cancelled && Month(date: $0.dueDate) == november }.count, 1)
    }

    @MainActor func testTheBillingDayIsClampedToTheShortMonthsThatFollow() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 10))
        try s.useCases.correctRecordedPayment(paymentId: payment.id, date: date(2026, 11, 30), amount: 1_000,
                                              categoryId: s.category.id, memo: "配信")
        let pending = try s.store.snapshot().finance.payments
            .filter { $0.contractId == contract.id && $0.status == .pending }
        func due(_ year: Int, _ month: Int) -> Date? {
            pending.first { Month(date: $0.dueDate) == Month(date: date(year, month, 1)) }?.dueDate
        }
        XCTAssertEqual(due(2026, 12), date(2026, 12, 30))
        XCTAssertEqual(due(2027, 2), date(2027, 2, 28))
        XCTAssertEqual(due(2027, 3), date(2027, 3, 30))
    }

    @MainActor func testADayThatTheFirstMonthIsTooShortForMovesTheAnchorForwardByWholeCycles() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2027, 2, 10))
        try record(s, contract, on: date(2027, 2, 10))
        let march = try record(s, contract, on: date(2027, 3, 10))
        // 31 does not exist in February, the month the contract is anchored in.
        try s.useCases.correctRecordedPayment(paymentId: march.id, date: date(2027, 3, 31), amount: 1_000,
                                              categoryId: s.category.id, memo: "配信")
        let pending = try s.store.snapshot().finance.payments
            .filter { $0.contractId == contract.id && $0.status == .pending }.sorted { $0.dueDate < $1.dueDate }
        XCTAssertEqual(pending.first?.dueDate, date(2027, 4, 30))
        XCTAssertEqual(pending.dropFirst().first?.dueDate, date(2027, 5, 31))
    }

    @MainActor func testRewritingARecordTouchesNothingWhenItIsRefused() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        let before = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.correctRecordedPayment(
            paymentId: payment.id, date: date(2026, 11, 15), amount: 0, categoryId: s.category.id, memo: ""))
        let pending = try XCTUnwrap(before.finance.payments.first { $0.status == .pending })
        XCTAssertThrowsError(try s.useCases.correctRecordedPayment(
            paymentId: pending.id, date: date(2026, 11, 15), amount: 1_000, categoryId: s.category.id, memo: ""))
        XCTAssertEqual(try s.store.snapshot(), before)
    }

    // MARK: - Management rewrites an installment payment's date, and only that

    @MainActor func testRewritingAnInstallmentPaymentMovesItsRecordsTogetherAndKeepsTheAmounts() throws {
        let s = try setup()
        let (contractId, payment) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 12))
        let before = try s.store.snapshot()
        let recordedBefore = try XCTUnwrap(before.finance.payments.first { $0.id == payment.id })
        let interest = try XCTUnwrap(before.transactions.first { $0.id == recordedBefore.transactionId })

        try s.useCases.correctRecordedPayment(paymentId: payment.id, date: date(2026, 11, 20),
                                              amount: try XCTUnwrap(recordedBefore.actualAmount),
                                              categoryId: s.category.id, memo: "訂正")
        let snapshot = try s.store.snapshot()
        let recorded = try XCTUnwrap(snapshot.finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(recorded.actualAmount, recordedBefore.actualAmount)
        XCTAssertEqual(recorded.principalAmount, recordedBefore.principalAmount)
        XCTAssertEqual(recorded.interestAmount, recordedBefore.interestAmount)
        XCTAssertEqual(recorded.dueDate, date(2026, 11, 10))
        let settlements = snapshot.finance.postings.filter {
            $0.eventId == recorded.settlementEventId && $0.kind == .loanSettlement }
        XCTAssertFalse(settlements.isEmpty)
        XCTAssertTrue(settlements.allSatisfy { $0.date == date(2026, 11, 20) })
        let moved = try XCTUnwrap(snapshot.transactions.first { $0.id == interest.id })
        XCTAssertEqual(moved.occurredAt, date(2026, 11, 20))
        XCTAssertEqual(moved.memo, "訂正")
        XCTAssertEqual(moved.amount, interest.amount)
        let following = snapshot.finance.payments.filter {
            $0.contractId == contractId && $0.status == .pending }.sorted { $0.dueDate < $1.dueDate }
        XCTAssertEqual(following.first?.dueDate, date(2026, 12, 20))
        XCTAssertTrue(following.allSatisfy { Month.calendar.component(.day, from: $0.dueDate) == 20 })
        XCTAssertEqual(following.map(\.expectedAmount),
                       before.finance.payments.filter { $0.contractId == contractId && $0.status == .pending }
                           .sorted { $0.dueDate < $1.dueDate }.map(\.expectedAmount))
    }

    @MainActor func testAnInstallmentPaymentsAmountCannotBeRewritten() throws {
        let s = try setup()
        let (_, payment) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 12))
        let before = try s.store.snapshot()
        let paid = try XCTUnwrap(before.finance.payments.first { $0.id == payment.id }?.actualAmount)
        XCTAssertThrowsError(try s.useCases.correctRecordedPayment(
            paymentId: payment.id, date: date(2026, 11, 20), amount: paid + 1, categoryId: s.category.id, memo: ""))
        XCTAssertEqual(try s.store.snapshot(), before)
    }

    // MARK: - What the reflection does to a following payment that was edited by hand

    @MainActor func testAHandEditedFollowingPaymentIsKeptForAnAmountChangeAndRebuiltForADayChange() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let first = try record(s, contract, on: date(2026, 11, 10))
        let second = try XCTUnwrap(try s.store.snapshot().finance.payments
            .filter { $0.contractId == contract.id && $0.status == .pending }.min { $0.dueDate < $1.dueDate })
        try s.useCases.editPayment(second, amount: 777, dueDate: second.dueDate)

        // The amount alone changes: the contract's payments are generated again in place, and a payment that was
        // edited by hand is not touched.
        try s.useCases.correctRecordedPayment(paymentId: first.id, date: date(2026, 11, 10), amount: 1_200,
                                              categoryId: s.category.id, memo: "配信")
        let kept = try XCTUnwrap(try s.store.snapshot().finance.payments.first { $0.id == second.id })
        XCTAssertEqual(kept.status, .pending)
        XCTAssertEqual(kept.expectedAmount, 777)
        XCTAssertTrue(kept.isOverridden)

        // The day changes: a new series starts after this payment and the pending ones are cancelled, the
        // hand-edited one with them.
        try s.useCases.correctRecordedPayment(paymentId: first.id, date: date(2026, 11, 15), amount: 1_200,
                                              categoryId: s.category.id, memo: "配信")
        let finance = try s.store.snapshot().finance
        XCTAssertEqual(finance.payments.first { $0.id == second.id }?.status, .cancelled)
        let next = try XCTUnwrap(finance.payments.filter { $0.contractId == contract.id && $0.status == .pending }
            .min { $0.dueDate < $1.dueDate })
        XCTAssertEqual(next.dueDate, date(2026, 12, 15))
        XCTAssertEqual(next.expectedAmount, 1_200)
        XCTAssertFalse(next.isOverridden)
    }

    // MARK: - Taking a subscription payment back

    @MainActor func testTakingARecordBackToPendingRemovesItsRecordsAndLetsItBeRecordedAgain() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        let transactionId = try transaction(s, memo: "配信").id
        try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .pending)

        let snapshot = try s.store.snapshot()
        XCTAssertTrue(snapshot.transactions.isEmpty)
        XCTAssertFalse(snapshot.finance.postings.contains { $0.eventId == transactionId })
        let back = try XCTUnwrap(snapshot.finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(back.status, .pending)
        XCTAssertNil(back.actualAmount)
        XCTAssertNil(back.transactionId)
        XCTAssertEqual(try FinanceRules.accountBalance(s.bank, postings: snapshot.finance.postings, asOf: far), 500_000)
        try s.useCases.recordPayment(back, amount: 1_000, categoryId: s.category.id, date: date(2026, 11, 12),
                                     accountId: s.bank.id, memo: "配信")
        XCTAssertEqual(try s.store.snapshot().transactions.count, 1)
    }

    @MainActor func testTakingARecordBackAsSkippedKeepsItOutOfThePendingPayments() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .skipped)
        let snapshot = try s.store.snapshot()
        XCTAssertTrue(snapshot.transactions.isEmpty)
        let skipped = try XCTUnwrap(snapshot.finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(skipped.status, .skipped)
        XCTAssertNil(skipped.transactionId)
        XCTAssertNil(skipped.actualAmount)
        XCTAssertFalse(snapshot.finance.payments.contains { $0.id == payment.id && $0.status == .pending })
    }

    @MainActor func testTakingARecordBackIsRefusedForRefundsStatusesItCannotHaveAndOtherStates() throws {
        let s = try setup()
        let (_, installment) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 12))
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        let before = try s.store.snapshot()
        // An installment plan only goes back to pending: skipping would leave principal unpaid.
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: installment.id, to: .skipped)) {
            XCTAssertEqual($0 as? PaymentRevertRefusal, .statusNotAllowed)
        }
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .cancelled))
        let pending = try XCTUnwrap(before.finance.payments.first { $0.status == .pending })
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: pending.id, to: .pending))
        XCTAssertEqual(try s.store.snapshot(), before)

        let tied = try transaction(s, memo: "配信")
        try s.useCases.refund(originalTransactionId: tied.id, amount: 100, date: date(2026, 11, 13),
                              accountId: s.bank.id, memo: "")
        let refunded = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .pending)) {
            XCTAssertEqual($0 as? PaymentRevertRefusal, .refunded)
        }
        XCTAssertEqual(try s.store.snapshot(), refunded)
    }

    // MARK: - Taking an installment or loan payment back (confirmed by mistake)

    @MainActor private func recordNextInstallment(_ s: Setup, _ contractId: UUID, on day: Date) throws -> ScheduledPayment {
        let finance = try s.store.snapshot().finance
        let payment = try XCTUnwrap(finance.payments.filter { $0.contractId == contractId && $0.status == .pending }
            .min { $0.dueDate < $1.dueDate })
        let split = try XCTUnwrap(try finance.suggestedSplit(for: payment, amount: payment.expectedAmount))
        try s.useCases.recordPayment(payment, amount: payment.expectedAmount, categoryId: s.category.id, date: day,
                                     accountId: s.bank.id, principal: split.principal, memo: "パソコン")
        return payment
    }

    @MainActor func testTakingTheNewestInstallmentPaymentBackRestoresTheAccountsAndThePlan() throws {
        let s = try setup()
        let (contractId, payment) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 12))
        let paidState = try s.store.snapshot()
        let recorded = try XCTUnwrap(paidState.finance.payments.first { $0.id == payment.id })
        XCTAssertNotNil(recorded.settlementEventId)
        let bankBefore = try FinanceRules.accountBalance(s.bank, postings: paidState.finance.postings, asOf: far)
        XCTAssertLessThan(bankBefore, 500_000)

        try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .pending)
        let snapshot = try s.store.snapshot()
        let back = try XCTUnwrap(snapshot.finance.payments.first { $0.id == payment.id })
        XCTAssertEqual(back.status, .pending)
        XCTAssertNil(back.actualAmount)
        XCTAssertNil(back.principalAmount)
        XCTAssertNil(back.interestAmount)
        XCTAssertNil(back.transactionId)
        XCTAssertNil(back.settlementEventId)
        XCTAssertEqual(back.expectedAmount, recorded.expectedAmount)
        XCTAssertFalse(snapshot.finance.postings.contains { $0.eventId == recorded.settlementEventId })
        XCTAssertFalse(snapshot.transactions.contains { $0.id == recorded.transactionId })
        XCTAssertEqual(try FinanceRules.accountBalance(s.bank, postings: snapshot.finance.postings, asOf: far), 500_000)
        XCTAssertEqual(try FinanceRules.accountBalance(s.loan, postings: snapshot.finance.postings, asOf: far), 120_000)
        let status = try XCTUnwrap(try snapshot.finance.installmentStatus(for: contractId))
        XCTAssertEqual(status, InstallmentStatus(paidCount: 0, remainingCount: 12, remainingPayment: 121_200,
                                                 remainingPrincipal: 120_000))
        // It can be confirmed again.
        _ = try recordNextInstallment(s, contractId, on: date(2026, 11, 12))
        XCTAssertEqual(try XCTUnwrap(try s.store.snapshot().finance.installmentStatus(for: contractId)).paidCount, 1)
    }

    @MainActor func testOnlyTheNewestInstallmentPaymentCanBeTakenBack() throws {
        let s = try setup()
        let (contractId, first) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 10))
        let second = try recordNextInstallment(s, contractId, on: date(2026, 12, 10))
        let before = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: first.id, to: .pending)) {
            XCTAssertEqual($0 as? PaymentRevertRefusal, .notLatest)
        }
        XCTAssertEqual(try s.store.snapshot(), before)
        try s.useCases.revertRecordedPayment(paymentId: second.id, to: .pending)
        try s.useCases.revertRecordedPayment(paymentId: first.id, to: .pending)
        XCTAssertEqual(try XCTUnwrap(try s.store.snapshot().finance.installmentStatus(for: contractId)).paidCount, 0)
    }

    @MainActor func testTakingTheLastPaymentBackOpensTheEndedPlanAgain() throws {
        let s = try setup()
        let id = try s.useCases.registerInstallment(.init(name: "パソコン", categoryId: s.category.id,
            principal: 20_000, totalPayment: 20_000, cycles: 2, purchaseDate: date(2026, 11, 1),
            firstDueDate: date(2026, 11, 10), paymentAccountId: s.bank.id, liabilityAccountId: s.loan.id))
        _ = try recordNextInstallment(s, id, on: date(2026, 11, 10))
        let last = try recordNextInstallment(s, id, on: date(2026, 12, 10))
        XCTAssertEqual(try s.store.snapshot().finance.contracts.first { $0.id == id }?.status, .ended)
        try s.useCases.revertRecordedPayment(paymentId: last.id, to: .pending)
        let snapshot = try s.store.snapshot()
        XCTAssertEqual(snapshot.finance.contracts.first { $0.id == id }?.status, .active)
        XCTAssertEqual(try XCTUnwrap(try snapshot.finance.installmentStatus(for: id)).remainingPrincipal, 10_000)
    }

    @MainActor func testAPlanWhoseTermsChangedCannotTakeAnEarlierPaymentBack() throws {
        let s = try setup()
        let (contractId, first) = try installmentWithOnePaid(s, firstDue: date(2026, 11, 10), paidOn: date(2026, 11, 10))
        let status = try XCTUnwrap(try s.store.snapshot().finance.installmentStatus(for: contractId))
        try s.useCases.changeInstallmentTerms(contractId, remainingTotal: status.remainingPrincipal, remainingCycles: 5,
            expectedPendingCount: status.remainingCount, expectedRemainingPrincipal: status.remainingPrincipal)
        let before = try s.store.snapshot()
        XCTAssertThrowsError(try s.useCases.revertRecordedPayment(paymentId: first.id, to: .pending)) {
            XCTAssertEqual($0 as? PaymentRevertRefusal, .planChanged)
        }
        XCTAssertEqual(try s.store.snapshot(), before)
    }

    @MainActor func testALoanPaymentCanBeTakenBackAsSkipped() throws {
        let s = try setup()
        let loan = FinanceContract(name: "ローン", kind: .loan, categoryId: s.category.id, expectedAmount: 5_000,
                                   startDate: date(2026, 11, 10), firstDueDate: date(2026, 11, 10),
                                   paymentAccountId: s.bank.id, liabilityAccountId: s.loan.id)
        try s.useCases.saveContract(loan, effectiveFrom: date(2026, 10, 1))
        let payment = try XCTUnwrap(try s.store.snapshot().finance.payments
            .filter { $0.contractId == loan.id && $0.status == .pending }.min { $0.dueDate < $1.dueDate })
        try s.useCases.recordPayment(payment, amount: 5_000, categoryId: s.category.id, date: date(2026, 11, 10),
                                     accountId: s.bank.id, principal: 4_500, memo: "ローン")
        try s.useCases.revertRecordedPayment(paymentId: payment.id, to: .skipped)
        let snapshot = try s.store.snapshot()
        XCTAssertEqual(snapshot.finance.payments.first { $0.id == payment.id }?.status, .skipped)
        XCTAssertTrue(snapshot.transactions.isEmpty)
        XCTAssertEqual(try FinanceRules.accountBalance(s.bank, postings: snapshot.finance.postings, asOf: far), 500_000)
    }

    // MARK: - Editing a subscription's schedule after a payment was recorded

    @MainActor func testMovingTheBillingDayAfterARecordedPaymentDoesNotBillThatMonthAgain() throws {
        let s = try setup()
        var contract = try subscribe(s, first: date(2026, 11, 10))
        try record(s, contract, on: date(2026, 11, 10))
        contract.firstDueDate = date(2026, 11, 15)
        contract.startDate = date(2026, 11, 15)
        try s.useCases.saveContract(contract, effectiveFrom: date(2026, 11, 12))
        try s.useCases.ensurePayments(through: far)

        let payments = try s.store.snapshot().finance.payments.filter { $0.contractId == contract.id && $0.status != .cancelled }
        let november = Month(date: date(2026, 11, 1))
        XCTAssertEqual(payments.filter { Month(date: $0.dueDate) == november }.map(\.status), [.recorded])
        let next = try XCTUnwrap(payments.filter { $0.status == .pending }.min { $0.dueDate < $1.dueDate })
        XCTAssertEqual(next.dueDate, date(2026, 12, 15))
        XCTAssertEqual(payments.filter { Month(date: $0.dueDate) == Month(date: date(2026, 12, 1)) }.count, 1)
    }

    @MainActor func testAFailedSaveLeavesTheRecordAsItWas() throws {
        let s = try setup()
        let contract = try subscribe(s, first: date(2026, 11, 10))
        let payment = try record(s, contract, on: date(2026, 11, 12))
        let before = try s.store.snapshot()
        let failing = FinanceUseCases(repository: Store(container: s.store.container,
                                                        beforeSave: { throw StoreError.conflict }))
        XCTAssertThrowsError(try failing.revertRecordedPayment(paymentId: payment.id, to: .pending))
        XCTAssertThrowsError(try failing.correctRecordedPayment(paymentId: payment.id, date: date(2026, 11, 15),
                                                                amount: 1_200, categoryId: s.category.id, memo: ""))
        XCTAssertEqual(try s.store.snapshot(), before)
    }
}
