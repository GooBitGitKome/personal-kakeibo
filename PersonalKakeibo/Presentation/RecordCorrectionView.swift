import SwiftUI
import PersonalKakeiboDomain
import PersonalKakeiboApplication

/// Rewrites a recorded payment from the management screen. The history cannot change these records on its own;
/// here the transaction, its account postings and the payment are changed together, and the payments that
/// follow take the new amount and billing day.
struct RecordCorrectionView: View {
    let model: KakeiboViewModel
    let payment: ScheduledPayment
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var amount: String
    @State private var categoryId: UUID
    @State private var memo: String
    @State private var error: String?
    @State private var confirmingRevert = false

    init(model: KakeiboViewModel, payment: ScheduledPayment) {
        self.model = model
        self.payment = payment
        let transaction = model.transactions.first { $0.id == payment.transactionId }
        let settlementDate = model.finance.postings.first {
            $0.eventId == payment.settlementEventId && $0.kind == .loanSettlement }?.date
        _date = State(initialValue: transaction?.occurredAt ?? settlementDate ?? payment.dueDate)
        _amount = State(initialValue: String(payment.actualAmount ?? payment.expectedAmount))
        _categoryId = State(initialValue: transaction?.categoryId
            ?? model.contract(for: payment)?.categoryId
            ?? model.categories.first { $0.type == .expense }?.id ?? UUID())
        _memo = State(initialValue: transaction?.memo ?? "")
    }

    private var contract: FinanceContract? { model.contract(for: payment) }
    private var settlement: Bool { contract.map(FinanceRules.isSettlementContract) ?? true }
    private var hasTransaction: Bool { payment.transactionId != nil }
    /// What the payment can go back to, and why not when it cannot (an installment plan: pending only, newest first).
    private var revertStatuses: [ScheduledPaymentStatus] { contract.map(FinanceRules.revertStatuses) ?? [] }
    private var revertRefusal: PaymentRevertRefusal? {
        FinanceRules.revertRefusal(of: payment, to: .pending, in: model.finance)
    }
    private var canSkip: Bool { revertStatuses.contains(.skipped) }

    private var enteredAmount: Int64? { try? AmountValidator.parse(amount) }

    private var problem: String? {
        if settlement { return nil }
        return enteredAmount == nil ? "金額は、1円以上の整数で入力してください。" : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(contract?.name ?? "支払予定").font(.headline)
                    DatePicker(settlement ? "精算日" : "支払日", selection: $date, displayedComponents: .date)
                        .accessibilityIdentifier("correction.date")
                    if settlement {
                        LabeledContent("金額") { Text(yen(payment.actualAmount ?? payment.expectedAmount)) }
                            .accessibilityIdentifier("correction.amountFixed")
                        Text("分割払い・ローンの金額と、元本・利息の内訳は、ここでは変えられません。金額を変えるには、契約の「残りの条件の変更」または「繰上返済」を使ってください。")
                            .font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("correction.amountNote")
                    } else {
                        UnitField(title: "金額", unit: "円", text: $amount, identifier: "correction.amount")
                    }
                    if !settlement || hasTransaction {
                        Picker("支出カテゴリ", selection: $categoryId) {
                            ForEach(model.categories.filter { $0.type == .expense && !$0.isArchived }) {
                                Text($0.name).tag($0.id)
                            }
                        }
                        TextField("メモ", text: $memo, axis: .vertical).accessibilityIdentifier("correction.memo")
                    }
                }
                Section {
                    Text(settlement
                         ? "保存すると、これ以降の未確定の予定の支払日が、この日にちに変わります。"
                         : "保存すると、これ以降の未確定の予定の金額と支払日が、この内容に変わります。")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("correction.reflectNote")
                }
                Section {
                    if let refusal = revertRefusal {
                        Text(refusal.localizedDescription).font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("correction.revertRefusal")
                    } else {
                        Button("記録を取り消す", role: .destructive) { confirmingRevert = true }
                            .accessibilityIdentifier("correction.revert")
                        if settlement {
                            Text("誤って確認した場合に使います。元本・利息の記録と、口座の動きも元に戻り、この回は未確定の予定に戻ります。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if let problem { Text(problem).foregroundStyle(.red).accessibilityIdentifier("correction.problem") }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("記録を訂正")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(problem != nil)
                        .accessibilityIdentifier("correction.save")
                }
            }
            .confirmationDialog("支払いの記録を取り消しますか？", isPresented: $confirmingRevert, titleVisibility: .visible) {
                Button("未確定に戻す") { revert(to: .pending) }
                if canSkip {
                    Button("スキップにする", role: .destructive) { revert(to: .skipped) }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text(canSkip
                     ? "「未確定に戻す」は、支払予定に戻します。自動記録の契約では、次の起動で再び記録されます。「スキップにする」は、この回を払わなかったものとして残し、取り消せません。"
                     : "この回の記録（元本・利息・口座の動き）を消して、未確定の予定に戻します。")
            }
        }
    }

    private func save() {
        let value = settlement ? (payment.actualAmount ?? payment.expectedAmount) : enteredAmount
        guard let value else { return }
        do {
            try model.correctRecordedPayment(payment, date: date, amount: value, categoryId: categoryId, memo: memo)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }

    private func revert(to status: ScheduledPaymentStatus) {
        do {
            try model.revertRecordedPayment(payment, to: status)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
