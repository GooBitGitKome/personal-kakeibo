import SwiftUI
import PersonalKakeiboDomain

/// "今月の予算と固定的な支払い": the budget's state and the recurring payments (subscriptions and other fixed
/// costs, installments and loans) of the month selected in `model`, with the share of the budget they take.
/// The rows open the contract list filtered to what they are about.
struct CommitmentCard: View {
    let model: KakeiboViewModel
    let editBudget: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var overview: CommitmentOverview? {
        try? FinanceRules.commitmentOverview(contracts: model.finance.contracts,
                                             pendingPayments: model.pendingPayments,
                                             month: model.month, budget: model.budget?.amount)
    }

    var body: some View {
        Section("今月の予算と固定的な支払い") {
            budgetRows
            if let overview {
                commitmentRows(overview)
            } else {
                Text("固定的な支払いを計算できません。").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var budgetRows: some View {
        if let budget = model.budget, let summary = model.summary {
            VStack(alignment: .leading, spacing: 6) {
                Text("月間予算 " + yen(budget.amount) + "・使用額 " + yen(summary.expense)
                     + "・残額 " + yen(budget.amount - summary.expense))
                ProgressView(value: min(1, Double(summary.expense) / Double(budget.amount)))
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("commitment.budget")
            Button("予算を変更", action: editBudget).accessibilityIdentifier("commitment.setBudget")
        } else {
            Text("月間予算は未設定です。").accessibilityIdentifier("commitment.budget")
            Button("予算を設定", action: editBudget).accessibilityIdentifier("commitment.setBudget")
        }
    }

    @ViewBuilder private func commitmentRows(_ overview: CommitmentOverview) -> some View {
        row("サブスク等の月額換算の目安", "約" + yen(overview.monthlyEstimate), filter: .subscription)
            .accessibilityIdentifier("commitment.estimate")
        row("今月の未確定のサブスク",
            "\(overview.unconfirmedSubscriptionCount)件・" + yen(overview.unconfirmedSubscriptionAmount),
            filter: .subscription)
            .accessibilityIdentifier("commitment.unconfirmed")
        row("分割・借入の今月の支払予定", yen(overview.installmentAndLoanDue), filter: .installmentAndLoan)
            .accessibilityIdentifier("commitment.installment")
        VStack(alignment: .leading, spacing: 4) {
            labelAndValue(Text("固定的な支払いの合計").font(.headline),
                          Text("約" + yen(overview.total)).font(.headline).monospacedDigit())
            if let percent = overview.budgetPercent {
                Text(overview.exceedsBudget ? "予算を超えています（予算の\(percent)%）" : "予算の\(percent)%")
                    .foregroundStyle(overview.exceedsBudget ? Color.red : Color.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("commitment.total")
        Text("月額換算は、年額や変動額を含む概算で、実際の請求額とは異なります。分割・借入は、今月が支払日で未確定の予定額です。")
            .font(.caption).foregroundStyle(.secondary)
    }

    private func row(_ title: String, _ value: String, filter: ContractFilter) -> some View {
        Button {
            model.contractFilter = filter
            model.managementPath = [.contracts]
            model.selectedTab = 3
        } label: {
            HStack {
                labelAndValue(Text(title), Text(value).monospacedDigit())
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.primary)
        }
    }

    /// Side by side as usual; at the accessibility text sizes the value goes under the label, because two columns
    /// broke the label into one-character lines and an amount like "10,000円" in the middle.
    @ViewBuilder private func labelAndValue(_ label: Text, _ value: Text) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                label
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack {
                label
                Spacer()
                value
            }
        }
    }
}

/// The monthly budget in a sheet: the same editor as the Settings tab, closed after a successful save.
struct MonthlyBudgetSheet: View {
    let model: KakeiboViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("月間予算") {
                    MonthControl(model: model)
                    MonthlyBudgetEditor(model: model, onSaved: { dismiss() })
                }
            }
            .dismissKeyboardOnSwipe()
            .navigationTitle("月間予算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("閉じる") { dismiss() } } }
        }
    }
}
