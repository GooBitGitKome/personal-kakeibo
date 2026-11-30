import SwiftUI
import PersonalKakeiboDomain

/// Registers a subscription from four things: the service, the amount, the cycle and the next due date.
/// Everything else (category, payer, end and deadline dates, memo, ...) sits under "詳細" with defaults.
struct SubscriptionQuickView: View {
    let model: KakeiboViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var amount = ""
    @State private var cycle: QuickSubscription.Cycle = .monthly
    @State private var nextDue = Date()
    @State private var categoryId: UUID?
    @State private var paymentAccountId: UUID?
    @State private var isVariable = false
    @State private var recordAutomatically = false
    @State private var hasEnd = false
    @State private var end = Date()
    @State private var hasRenewal = false
    @State private var renewal = Date()
    @State private var hasDeadline = false
    @State private var deadline = Date()
    @State private var usesOwnStart = false
    @State private var start = Date()
    @State private var memo = ""
    @State private var showDetails = false
    @State private var choosingService = false
    @State private var error: String?
    @FocusState private var nameFocused: Bool
    @FocusState private var amountFocused: Bool
    /// Set while the service list reports a manual entry, so that closing it does not also focus the amount.
    @State private var manualEntryRequested = false
    /// The form appears again after the service list closes; only the first appearance may take the focus.
    @State private var hasTakenInitialFocus = false

    init(model: KakeiboViewModel) {
        self.model = model
        _categoryId = State(initialValue: QuickSubscription.defaultCategory(
            lastUsed: model.preferences.lastContractCategory, categories: model.categories))
    }

    private var expenseCategories: [PersonalKakeiboDomain.Category] {
        model.categories.filter { $0.type == .expense && !$0.isArchived }
    }

    var body: some View {
        NavigationStack {
            Form {
                essentials
                detailsToggle
                if showDetails { detailFields }
            }
            .navigationTitle("契約を追加")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $choosingService) {
                // Focus is moved from the list's own onDisappear, the point where a focus change takes
                // effect (a change made while the list is still popping is dropped).
                SubscriptionServicePickerView(name: $name, onManualEntry: {
                    manualEntryRequested = true
                    amountFocused = false
                    nameFocused = true
                }, onClosed: {
                    if !manualEntryRequested {
                        nameFocused = false
                        amountFocused = true
                    }
                    manualEntryRequested = false
                })
            }
            .onAppear {
                guard !hasTakenInitialFocus else { return }
                hasTakenInitialFocus = true
                amountFocused = true
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.accessibilityIdentifier("subscription.save")
                }
            }
            .alert("保存できませんでした", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("閉じる") { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    @ViewBuilder private var essentials: some View {
        Section {
            Button("サービスから選ぶ") {
                nameFocused = false
                amountFocused = false
                choosingService = true
            }
            TextField("サービス・契約名", text: $name)
                .focused($nameFocused)
                .accessibilityIdentifier("contract.name")
            UnitField(title: "予定支払額", unit: "円", text: $amount, identifier: "contract.amount",
                      focus: $amountFocused)
            Picker("周期", selection: $cycle) {
                ForEach(QuickSubscription.Cycle.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("subscription.cycle")
            DatePicker("次の支払日", selection: $nextDue, displayedComponents: .date)
            Text("対象期間の開始日は、次の支払日になります。詳細で変更できます。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// An explicit button (not a DisclosureGroup) that reports its state to VoiceOver and to UI tests.
    private var detailsToggle: some View {
        Section {
            Button {
                showDetails.toggle()
            } label: {
                HStack {
                    Text("詳細").foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: showDetails ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .accessibilityIdentifier("subscription.detailsToggle")
            .accessibilityValue(showDetails ? "開いています" : "閉じています")
        }
    }

    @ViewBuilder private var detailFields: some View {
        Section("詳細") {
            Picker("支出カテゴリ", selection: $categoryId) {
                ForEach(expenseCategories) { Text($0.name).tag(Optional($0.id)) }
            }
            .accessibilityIdentifier("contract.category")
            Picker("支払元", selection: $paymentAccountId) {
                Text("未指定").tag(Optional<UUID>.none)
                ForEach(model.activeAccounts.filter { $0.kind != .loan }) {
                    Text($0.name).tag(Optional($0.id))
                }
            }
            Toggle("金額が毎回変わる", isOn: $isVariable)
            Toggle("支払日に自動確定", isOn: $recordAutomatically).disabled(isVariable)
            Toggle("対象期間の開始日を指定", isOn: $usesOwnStart)
            if usesOwnStart { DatePicker("対象期間の開始", selection: $start, displayedComponents: .date) }
            Toggle("終了日を設定", isOn: $hasEnd)
            if hasEnd { DatePicker("終了日", selection: $end, displayedComponents: .date) }
            Toggle("更新日を設定", isOn: $hasRenewal)
            if hasRenewal { DatePicker("更新日", selection: $renewal, displayedComponents: .date) }
            Toggle("解約期限を設定", isOn: $hasDeadline)
            if hasDeadline { DatePicker("解約期限", selection: $deadline, displayedComponents: .date) }
            TextField("メモ", text: $memo, axis: .vertical)
        }
    }

    private func save() {
        do {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                error = "サービス・契約名を入力してください。"
                return
            }
            guard let categoryId else { throw FinanceError.invalid }
            let value = try AmountValidator.parse(amount)
            var contract = try QuickSubscription.makeContract(
                name: name, amount: value, cycle: cycle, nextDueDate: nextDue, categoryId: categoryId)
            contract.paymentAccountId = paymentAccountId
            contract.isVariable = isVariable
            contract.automaticallyRecordPayment = recordAutomatically && !isVariable
            if usesOwnStart { contract.startDate = Month.calendar.startOfDay(for: start) }
            contract.endDate = hasEnd ? end : nil
            contract.renewalDate = hasRenewal ? renewal : nil
            contract.cancellationDeadline = hasDeadline ? deadline : nil
            contract.memo = memo
            try model.saveContract(contract)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
