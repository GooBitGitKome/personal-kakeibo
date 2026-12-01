import Foundation

/// How a transaction is tied to other records. The tie is derived from the payments and refunds that point at
/// the transaction; nothing is stored on the transaction itself.
public enum RecordLink: Equatable, Sendable {
    /// Not tied to anything: an ordinary transaction.
    case none
    /// The one transaction of a recorded payment of a subscription or another contract that is not an
    /// installment plan or a loan. The payment, the transaction and its account posting move together.
    case simplePayment(ScheduledPayment, FinanceContract)
    /// The interest transaction of a recorded installment or loan payment. The settlement postings (principal
    /// and amount paid) are recorded with it, so changing the transaction alone would unbalance the accounts.
    case settlementPayment(ScheduledPayment)
    /// A refund refers to the transaction.
    case refunded

    /// A record the history must not change: it was registered together with others and has to stay in step.
    public var isLocked: Bool {
        switch self {
        case .settlementPayment, .refunded: true
        case .none, .simplePayment: false
        }
    }
}

extension FinanceRules {
    /// Installment plans and loans record a settlement (principal and interest) instead of one transaction.
    public static func isSettlementContract(_ contract: FinanceContract) -> Bool {
        contract.totalPayment != nil || contract.kind == .installment || contract.kind == .loan
    }

    /// Refunds win over payments: a refunded transaction is locked whatever it is tied to as well.
    public static func recordLink(of transactionId: UUID, payments: [ScheduledPayment],
                                  contracts: [FinanceContract], refunds: [FinanceRefund]) -> RecordLink {
        if refunds.contains(where: { $0.originalTransactionId == transactionId }) { return .refunded }
        guard let payment = payments.first(where: { $0.transactionId == transactionId }) else { return .none }
        // A payment whose contract is gone is treated as locked: it cannot be judged, so it is not changed.
        guard let contract = contracts.first(where: { $0.id == payment.contractId }) else {
            return .settlementPayment(payment)
        }
        return isSettlementContract(contract) ? .settlementPayment(payment) : .simplePayment(payment, contract)
    }
}
