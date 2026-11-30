import Foundation

/// What the Home card shows about the payments that recur: the monthly estimate of subscriptions and other
/// fixed costs, what installments and loans ask this month, and how that compares with the budget.
public struct CommitmentOverview: Equatable, Sendable {
    /// Monthly-equivalent total of contracts that are not ended, not installments and not loans, rounded to a yen.
    public let monthlyEstimate: Int64
    /// Sum of the pending installment and loan payments due in the month.
    public let installmentAndLoanDue: Int64
    /// Pending subscription payments due in the month: how many, and their total.
    public let unconfirmedSubscriptionCount: Int
    public let unconfirmedSubscriptionAmount: Int64
    /// `monthlyEstimate + installmentAndLoanDue`.
    public let total: Int64
    /// The share of the monthly budget that `total` takes, rounded to a whole percent; nil without a budget.
    public let budgetPercent: Int?
    /// True when `total` is above the budget (false without a budget).
    public let exceedsBudget: Bool
}

public extension FinanceRules {
    /// - Parameter pendingPayments: payments that are still pending; recorded, skipped and cancelled ones are not counted.
    static func commitmentOverview(contracts: [FinanceContract], pendingPayments: [ScheduledPayment],
                                   month: Month, budget: Int64?) throws -> CommitmentOverview {
        let recurring = contracts.filter { $0.status != .ended && $0.kind != .installment && $0.kind != .loan }
        let decimal = try recurring.reduce(Decimal.zero) { $0 + (try $1.interval.monthlyEquivalent($1.expectedAmount)) }
        let estimate = try yen(rounding: decimal)

        let kinds = Dictionary(contracts.map { ($0.id, $0.kind) }, uniquingKeysWith: { first, _ in first })
        let endedIds = Set(contracts.filter { $0.status == .ended }.map(\.id))
        let inMonth = pendingPayments.filter { month.range.contains($0.dueDate) }
        var installmentDue: Int64 = 0
        var subscriptionCount = 0
        var subscriptionAmount: Int64 = 0
        for payment in inMonth {
            switch kinds[payment.contractId] {
            case .installment, .loan:
                installmentDue = try add(installmentDue, payment.expectedAmount)
            case .subscription where !endedIds.contains(payment.contractId):
                subscriptionCount += 1
                subscriptionAmount = try add(subscriptionAmount, payment.expectedAmount)
            default:
                break
            }
        }

        let total = try add(estimate, installmentDue)
        var percent: Int?
        var exceeds = false
        if let budget, budget > 0 {
            percent = Int((Double(total) / Double(budget) * 100).rounded())
            exceeds = total > budget
        }
        return CommitmentOverview(monthlyEstimate: estimate, installmentAndLoanDue: installmentDue,
                                  unconfirmedSubscriptionCount: subscriptionCount,
                                  unconfirmedSubscriptionAmount: subscriptionAmount,
                                  total: total, budgetPercent: percent, exceedsBudget: exceeds)
    }

    private static func yen(rounding value: Decimal) throws -> Int64 {
        var input = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &input, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number != NSDecimalNumber.notANumber,
              number.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending else {
            throw FinanceError.overflow
        }
        return number.int64Value
    }
}
