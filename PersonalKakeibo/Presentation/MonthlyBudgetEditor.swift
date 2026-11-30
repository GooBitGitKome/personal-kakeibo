import SwiftUI
import PersonalKakeiboDomain

/// The monthly budget of the month selected in `model`: how it stands, and a field to set it.
/// Rows only, so the caller supplies the `Section` (Settings tab) or the sheet (Home card) around it.
struct MonthlyBudgetEditor: View {
    let model: KakeiboViewModel
    /// Called after the budget has been saved, so a sheet can close.
    var onSaved: () -> Void = {}
    @State private var budgetAmount = ""
    /// Shown here and not through `model.error`: that alert hangs on the root view and would not appear
    /// over the sheet this editor is also used in.
    @State private var error: String?

    var body: some View {
        if let budget = model.budget, let summary = model.summary {
            Text("予算 " + yen(budget.amount))
            Text("使用額 " + yen(summary.expense))
            Text("残額 " + yen(budget.amount - summary.expense))
            Text("使用率 " + (Double(summary.expense) / Double(budget.amount) * 100).formatted(.number.precision(.fractionLength(1))) + "%")
            ProgressView(value: min(1, Double(summary.expense) / Double(budget.amount)))
        } else { Text("予算未設定") }
        TextField("予算額", text: $budgetAmount).keyboardType(.numberPad)
            .accessibilityIdentifier("budget.amount")
        Button("予算を保存", action: save)
            .accessibilityIdentifier("budget.save")
            .alert("操作できませんでした", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("閉じる") { error = nil }
            } message: { Text(error ?? "") }
    }

    private func save() {
        do {
            try model.setBudget(budgetAmount)
            budgetAmount = ""
            model.refresh()
            onSaved()
        } catch { self.error = error.localizedDescription }
    }
}
