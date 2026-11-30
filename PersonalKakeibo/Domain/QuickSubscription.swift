import Foundation

/// What the quick subscription form decides for the fields it does not show.
public enum QuickSubscription {
    /// The two billing cycles the quick form offers; anything else is set in the full contract editor.
    public enum Cycle: String, CaseIterable, Identifiable, Sendable {
        case monthly, yearly

        public var id: Self { self }
        public var label: String { self == .monthly ? "月ごと" : "年ごと" }
        public var unit: BillingUnit { self == .monthly ? .month : .year }
    }

    /// A fixed-amount, active subscription whose period starts on its next due date. Category, payer and
    /// every other optional field are filled in by the caller from the "details" section.
    public static func makeContract(name: String, amount: Int64, cycle: Cycle, nextDueDate: Date,
                                    categoryId: UUID, id: UUID = UUID()) throws -> FinanceContract {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, amount >= 1 else { throw FinanceError.invalid }
        let due = Month.calendar.startOfDay(for: nextDueDate)
        return FinanceContract(id: id, name: trimmed, kind: .subscription, categoryId: categoryId,
                               expectedAmount: amount, isVariable: false,
                               interval: BillingInterval(count: 1, unit: cycle.unit),
                               startDate: due, firstDueDate: due, status: .active)
    }

    /// The category to preselect: the one used by the last saved contract if it is still a usable expense
    /// category, otherwise the first usable expense category in the user's order.
    public static func defaultCategory(lastUsed: UUID?, categories: [Category]) -> UUID? {
        let usable = categories.filter { $0.type == .expense && !$0.isArchived }
        if let lastUsed, usable.contains(where: { $0.id == lastUsed }) { return lastUsed }
        return usable.sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }.first?.id
    }
}
