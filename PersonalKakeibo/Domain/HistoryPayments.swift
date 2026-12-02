import Foundation

/// A contract payment shown in the history. It is display-only: it is not a transaction and no total counts it.
public struct HistoryPaymentRow: Equatable, Identifiable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Not confirmed yet: it falls due in the month.
        case scheduled
        /// An installment or loan payment settled in the month (a subscription's recorded payment is already a
        /// transaction in the history, so it is not listed again).
        case recorded
    }

    /// The payment's id.
    public let id: UUID
    public let contractName: String
    public let kind: ContractKind
    public let phase: Phase
    /// The due date of a scheduled payment, the settlement date of a recorded one.
    public let date: Date
    /// The expected amount of a scheduled payment, what was paid for a recorded one.
    public let amount: Int64
    public let principal: Int64?
    public let interest: Int64?
    /// The account the payment leaves from, by name.
    public let accountName: String?
}

extension FinanceRules {
    /// The contract payments the history shows for `month`: every pending payment that falls due in it, and the
    /// recorded installment and loan payments settled in it. Skipped and cancelled payments are left out. Sorted by
    /// date, earliest first.
    public static func historyPayments(payments: [ScheduledPayment], contracts: [FinanceContract],
                                       accounts: [FinanceAccount], postings: [AccountPosting],
                                       month: Month) -> [HistoryPaymentRow] {
        let contractsById = Dictionary(contracts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let accountNames = Dictionary(accounts.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var rows: [HistoryPaymentRow] = []
        for payment in payments {
            guard let contract = contractsById[payment.contractId] else { continue }
            let accountName = contract.paymentAccountId.flatMap { accountNames[$0] }
            switch payment.status {
            case .pending:
                guard Month(date: payment.dueDate) == month else { continue }
                rows.append(HistoryPaymentRow(
                    id: payment.id, contractName: contract.name, kind: contract.kind, phase: .scheduled,
                    date: payment.dueDate, amount: payment.expectedAmount, principal: nil, interest: nil,
                    accountName: accountName))
            case .recorded:
                guard isSettlementContract(contract) else { continue }
                let settled = postings.first {
                    $0.eventId == payment.settlementEventId && $0.kind == .loanSettlement }?.date ?? payment.dueDate
                guard Month(date: settled) == month else { continue }
                rows.append(HistoryPaymentRow(
                    id: payment.id, contractName: contract.name, kind: contract.kind, phase: .recorded,
                    date: settled, amount: payment.actualAmount ?? payment.expectedAmount,
                    principal: payment.principalAmount, interest: payment.interestAmount,
                    accountName: accountName))
            case .skipped, .cancelled:
                continue
            }
        }
        return rows.enumerated().sorted {
            $0.element.date != $1.element.date ? $0.element.date < $1.element.date : $0.offset < $1.offset
        }.map(\.element)
    }
}
