import Foundation

/// The kind filter shown at the top of the contract list.
public enum ContractFilter: String, CaseIterable, Identifiable, Sendable {
    case all, subscription, installmentAndLoan, insuranceAndOther

    public var id: Self { self }

    public var label: String {
        switch self {
        case .all: "すべて"
        case .subscription: "サブスク"
        case .installmentAndLoan: "分割・借入"
        case .insuranceAndOther: "保険・その他"
        }
    }

    /// Installment plans and loans form one group; insurance and other fixed costs form another.
    public func includes(_ kind: ContractKind) -> Bool {
        switch self {
        case .all: true
        case .subscription: kind == .subscription
        case .installmentAndLoan: kind == .installment || kind == .loan
        case .insuranceAndOther: kind == .insurance || kind == .fixedCost
        }
    }

    public func apply(to contracts: [FinanceContract]) -> [FinanceContract] {
        contracts.filter { includes($0.kind) }
    }
}
