import Foundation
import PersonalKakeiboDomain

extension FinanceUseCases {
    /// Rewrites a recorded payment from the management screen and reflects it in the payments that follow it.
    ///
    /// - A subscription (or any contract that is not an installment plan or a loan): the date, amount, category
    ///   and memo of the transaction, its account posting and the payment's actual amount change together; the
    ///   contract's expected amount and billing day follow, and the payments after this one are generated again.
    /// - An installment plan or a loan: the settlement postings, the interest transaction and the payment move to
    ///   the new date together and the following payments take the new day of the month. The amount and its split
    ///   into principal and interest stay: they are changed with the term change or the prepayment.
    public func correctRecordedPayment(paymentId: UUID, date: Date, amount: Int64,
                                       categoryId: UUID, memo: String) throws {
        try apply { snapshot in
            guard let index = snapshot.finance.payments.firstIndex(where: { $0.id == paymentId }),
                  snapshot.finance.payments[index].status == .recorded,
                  let contract = snapshot.finance.contracts.first(where: {
                      $0.id == snapshot.finance.payments[index].contractId })
            else { throw FinanceError.changed }
            guard amount > 0, Planning.isSupportedDate(date), memo.count <= 1_000 else { throw FinanceError.invalid }
            let day = Month.calendar.startOfDay(for: date)
            let payment = snapshot.finance.payments[index]
            if FinanceRules.isSettlementContract(contract) {
                guard amount == payment.actualAmount else { throw FinanceError.invalid }
                try Self.correctSettlement(payment, of: contract, date: day, categoryId: categoryId,
                                           memo: memo, in: &snapshot)
            } else {
                try Self.correctSimple(payment, of: contract, date: day, amount: amount, categoryId: categoryId,
                                       memo: memo, in: &snapshot)
            }
        }
    }

    /// Takes back a recorded payment: its transaction, account postings and (for an installment or loan) its
    /// settlement are removed and the payment goes back to `status` (`.pending` shows it among the scheduled
    /// payments again, `.skipped` keeps it as not paid), in one save. `FinanceRules.revertRefusal` says when it
    /// cannot: an installment plan goes back to pending only, from its newest payment, and not after its terms
    /// were changed, it was prepaid or cancelled.
    public func revertRecordedPayment(paymentId: UUID, to status: ScheduledPaymentStatus) throws {
        try repository.revertRecordedPayment(id: paymentId, to: status)
    }

    // MARK: - Subscriptions and other contracts with one transaction per payment

    private static func correctSimple(_ payment: ScheduledPayment, of contract: FinanceContract, date: Date,
                                      amount: Int64, categoryId: UUID, memo: String,
                                      in snapshot: inout BackupSnapshot) throws {
        guard let transactionId = payment.transactionId,
              let index = snapshot.transactions.firstIndex(where: { $0.id == transactionId })
        else { throw FinanceError.missing }
        if snapshot.finance.refunds.contains(where: { $0.originalTransactionId == transactionId }) {
            throw FinanceError.refunded
        }
        var transaction = snapshot.transactions[index]
        transaction.amount = amount
        transaction.occurredAt = date
        transaction.categoryId = categoryId
        transaction.memo = memo
        transaction.updatedAt = Date()
        try AmountValidator.validate(transaction, category: snapshot.categories.first { $0.id == categoryId },
                                     previous: snapshot.transactions[index])
        snapshot.transactions[index] = transaction
        if let postingIndex = snapshot.finance.postings.firstIndex(where: {
               $0.eventId == transactionId && $0.kind == .transaction }),
           let account = snapshot.finance.accounts.first(where: {
               $0.id == snapshot.finance.postings[postingIndex].accountId }) {
            snapshot.finance.postings[postingIndex].date = date
            snapshot.finance.postings[postingIndex].amount = try postingAmount(amount, for: account)
        }
        if let paymentIndex = snapshot.finance.payments.firstIndex(where: { $0.id == payment.id }) {
            snapshot.finance.payments[paymentIndex].actualAmount = amount
            snapshot.finance.payments[paymentIndex].updatedAt = Date()
        }

        // Reflect it in what follows: the amount, and the billing day when it changed.
        var next = contract
        next.expectedAmount = amount
        next.updatedAt = Date()
        if let newDay = billingDayChange(of: contract, to: date) {
            next = try reanchored(next, toDay: newDay)
        }
        let effectiveFrom = nextMonthStart(after: payment.dueDate, and: date)
        try saveContract(next, effectiveFrom: effectiveFrom, in: &snapshot)
    }

    // MARK: - Installment plans and loans: a settlement is recorded with the transaction

    private static func correctSettlement(_ payment: ScheduledPayment, of contract: FinanceContract, date: Date,
                                          categoryId: UUID, memo: String,
                                          in snapshot: inout BackupSnapshot) throws {
        guard let eventId = payment.settlementEventId else { throw FinanceError.invalid }
        var moved = false
        for index in snapshot.finance.postings.indices
        where snapshot.finance.postings[index].eventId == eventId
            && snapshot.finance.postings[index].kind == .loanSettlement {
            snapshot.finance.postings[index].date = date
            moved = true
        }
        guard moved else { throw FinanceError.missing }
        if let transactionId = payment.transactionId,
           let index = snapshot.transactions.firstIndex(where: { $0.id == transactionId }) {
            if snapshot.finance.refunds.contains(where: { $0.originalTransactionId == transactionId }) {
                throw FinanceError.refunded
            }
            var transaction = snapshot.transactions[index]
            transaction.occurredAt = date
            transaction.categoryId = categoryId
            transaction.memo = memo
            transaction.updatedAt = Date()
            try AmountValidator.validate(transaction, category: snapshot.categories.first { $0.id == categoryId },
                                         previous: snapshot.transactions[index])
            snapshot.transactions[index] = transaction
        }
        if let paymentIndex = snapshot.finance.payments.firstIndex(where: { $0.id == payment.id }) {
            snapshot.finance.payments[paymentIndex].updatedAt = Date()
        }

        let calendar = Month.calendar
        if contract.totalPayment != nil {
            // A plan's payments are all created when it is registered and never generated again: move the
            // stored ones that are still pending to the new day of the month.
            let day = calendar.component(.day, from: date)
            for index in snapshot.finance.payments.indices
            where snapshot.finance.payments[index].contractId == contract.id
                && snapshot.finance.payments[index].status == .pending
                && snapshot.finance.payments[index].cycleIndex > payment.cycleIndex {
                snapshot.finance.payments[index].dueDate = try sameMonth(snapshot.finance.payments[index].dueDate,
                                                                         onDay: day)
                snapshot.finance.payments[index].updatedAt = Date()
            }
        } else if let newDay = billingDayChange(of: contract, to: date) {
            // A loan without a plan: its payments are generated from the contract.
            var next = try reanchored(contract, toDay: newDay)
            next.updatedAt = Date()
            let effectiveFrom = nextMonthStart(after: payment.dueDate, and: date)
            try saveContract(next, effectiveFrom: effectiveFrom, in: &snapshot)
        }
    }

    // MARK: - Billing day

    /// The new day of the month when `date` is not on the contract's billing day and the contract can follow it:
    /// billed by month or year, and without a fixed number of cycles (a new series would start counting again).
    private static func billingDayChange(of contract: FinanceContract, to date: Date) -> Int? {
        guard contract.maximumCycles == nil,
              contract.interval.unit == .month || contract.interval.unit == .year else { return nil }
        let calendar = Month.calendar
        let day = calendar.component(.day, from: date)
        return day == calendar.component(.day, from: contract.firstDueDate) ? nil : day
    }

    /// The same month as `date`, on `day` (or its last day when the month is shorter).
    private static func sameMonth(_ date: Date, onDay day: Int) throws -> Date {
        let calendar = Month.calendar
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date)),
              let days = calendar.range(of: .day, in: .month, for: start),
              let result = calendar.date(byAdding: .day, value: min(day, days.count) - 1, to: start)
        else { throw FinanceError.invalid }
        return result
    }

    /// Moves the day of the month a contract is billed on. The first due date and the start date move together,
    /// so the coverage of each payment stays lined up with its due date. When the first due date's month is too
    /// short for `day`, both move forward by whole billing intervals until a month is long enough.
    private static func reanchored(_ contract: FinanceContract, toDay day: Int) throws -> FinanceContract {
        let calendar = Month.calendar
        let step = contract.interval.count * (contract.interval.unit == .year ? 12 : 1)
        let firstMonth = Month(date: calendar.startOfDay(for: contract.firstDueDate)).start
        for shift in 0...60 {
            guard let monthStart = calendar.date(byAdding: .month, value: step * shift, to: firstMonth),
                  let days = calendar.range(of: .day, in: .month, for: monthStart)
            else { throw FinanceError.invalid }
            guard days.count >= day else { continue }
            guard let due = calendar.date(byAdding: .day, value: day - 1, to: monthStart),
                  let start = calendar.date(byAdding: .month, value: step * shift,
                                            to: calendar.startOfDay(for: contract.startDate))
            else { throw FinanceError.invalid }
            var moved = contract
            moved.firstDueDate = due
            moved.startDate = start
            return moved
        }
        throw FinanceError.invalid
    }

    /// Where the regenerated payments start: the first day of the month after both the payment's due date and the
    /// corrected date. The new series would otherwise create a payment in the month that is already recorded.
    private static func nextMonthStart(after dueDate: Date, and corrected: Date) -> Date {
        Month(date: max(dueDate, corrected)).shifted(1).start
    }
}
