import Foundation

/// Why a recorded payment cannot be taken back. Each case has its own message so the screen can say what to do.
public enum PaymentRevertRefusal: Error, Equatable, LocalizedError {
    /// The payment is not recorded (any more).
    case notRecorded
    /// A refund refers to the payment's transaction.
    case refunded
    /// An installment plan whose terms were changed, that was prepaid or cancelled: the pending payments were
    /// rebuilt from the principal left at that time, so an earlier payment cannot be put back.
    case planChanged
    /// An installment plan's payments are taken back from the newest one, so the remaining principal stays in step
    /// with the pending payments.
    case notLatest
    /// The status a payment would go back to is not offered for it: an installment plan only goes back to pending.
    case statusNotAllowed

    public var errorDescription: String? {
        switch self {
        case .notRecorded: "この支払いは、記録済みではありません。"
        case .refunded: "返金の記録があるため、取り消せません。"
        case .planChanged: "条件の変更・繰上返済・取消をした分割払いの記録は、取り消せません。"
        case .notLatest: "分割払いの記録は、新しい回から順に取り消してください。"
        case .statusNotAllowed: "分割払いの記録は、未確定に戻すことだけができます。"
        }
    }
}

extension FinanceRules {
    /// The statuses a recorded payment of `contract` can go back to: an installment plan only to pending (skipping
    /// would leave principal unpaid, like `skipPayment`), every other contract to pending or skipped.
    public static func revertStatuses(for contract: FinanceContract) -> [ScheduledPaymentStatus] {
        contract.totalPayment != nil ? [.pending] : [.pending, .skipped]
    }

    /// Nil when `payment` can be taken back to `status`, otherwise why not.
    public static func revertRefusal(of payment: ScheduledPayment, to status: ScheduledPaymentStatus,
                                     in state: FinanceState) -> PaymentRevertRefusal? {
        guard let current = state.payments.first(where: { $0.id == payment.id }), current.status == .recorded,
              let contract = state.contracts.first(where: { $0.id == current.contractId })
        else { return .notRecorded }
        guard revertStatuses(for: contract).contains(status) else { return .statusNotAllowed }
        if let transactionId = current.transactionId,
           state.refunds.contains(where: { $0.originalTransactionId == transactionId }) { return .refunded }
        guard contract.totalPayment != nil else { return nil }
        let own = state.payments.filter { $0.contractId == contract.id }
        if own.contains(where: { $0.status == .cancelled || $0.status == .skipped })
            || state.postings.contains(where: { $0.eventId == contract.id && $0.kind == .installmentCancellation }) {
            return .planChanged
        }
        let newest = own.filter { $0.status == .recorded }.max { $0.cycleIndex < $1.cycleIndex }
        return newest?.id == current.id ? nil : .notLatest
    }
}
