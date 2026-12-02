import SwiftUI
import Charts
import UniformTypeIdentifiers
import PersonalKakeiboDomain

struct ContentView: View {
    @Bindable var model: KakeiboViewModel
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        Group {
            if model.shouldShowWelcome {
                FreshStartView {
                    model.completeWelcome()
                    model.selectedTab = 0
                } addContract: {
                    model.completeWelcome()
                    model.registration = .subscription
                } addInstallment: {
                    model.completeWelcome()
                    model.registration = .installment
                } addAsset: {
                    model.completeWelcome()
                    model.registration = .asset
                } skip: {
                    model.completeWelcome()
                }
            } else {
                TabView(selection: $model.selectedTab) {
                    NavigationStack { EntryView(model: model) }.tag(0).tabItem { Label("入力", systemImage: "plus.circle") }
                    NavigationStack { HistoryView(model: model) }.tag(1).tabItem { Label("履歴", systemImage: "list.bullet") }
                    NavigationStack { AnalyticsView(model: model) }.tag(2).tabItem { Label("ホーム", systemImage: "chart.pie") }
                    NavigationStack(path: $model.managementPath) {
                        MenuView(model: model)
                            .navigationDestination(for: ManagementDestination.self) { destination in
                                switch destination {
                                case .accounts: FinanceAccountsView(model: model)
                                case .payments: ScheduledPaymentsView(model: model)
                                case .contracts: FinanceContractsView(model: model)
                                case .assets: FinanceAssetsView(model: model)
                                case .reminders: RemindersView(model: model)
                                }
                            }
                    }.tag(3).tabItem { Label("管理", systemImage: "square.grid.2x2") }
                    NavigationStack { SettingsView(model: model) }.tag(4).tabItem { Label("設定", systemImage: "gearshape") }
                }
            }
        }
        .sheet(item: $model.registration) { route in
            switch route {
            case .subscription: SubscriptionQuickView(model: model)
            case .installment: InstallmentRegisterView(model: model)
            case .asset: AssetEditorView(model: model, existing: nil)
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refresh() } }
        .alert("操作できませんでした", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("閉じる") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
}

private struct FreshStartView: View {
    let record: () -> Void
    let addContract: () -> Void
    let addInstallment: () -> Void
    let addAsset: () -> Void
    let skip: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: "square.and.pencil").font(.largeTitle)
                        .accessibilityHidden(true)
                    Text("新しい家計簿を始める").font(.largeTitle.bold())
                    Text("最初に記録したいものを選んでください。後から管理画面でも追加できます。")
                        .foregroundStyle(.secondary)
                    Button("収支を記録する", action: record)
                        .buttonStyle(.borderedProminent)
                    Button("サブスクリプションを追加", action: addContract)
                        .buttonStyle(.bordered)
                    Button("分割払いを登録", action: addInstallment)
                        .buttonStyle(.bordered)
                    Button("所有物を追加", action: addAsset)
                        .buttonStyle(.bordered)
                    Button("後で始める", action: skip)
                        .buttonStyle(.plain)
                }
                .frame(maxWidth: 520, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(24)
            }
            .navigationTitle("はじめに")
        }
    }
}
struct MonthControl: View {
    let model: KakeiboViewModel
    @State private var choosingMonth = false
    @State private var selectedDate = Date()
    var body: some View {
        HStack {
            Button { model.moveMonth(-1) } label: { Image(systemName: "chevron.left").frame(minWidth: 44, minHeight: 44) }.accessibilityLabel("前の月")
            Spacer()
            Button {
                selectedDate = model.month.start
                choosingMonth = true
            } label: {
                Text(model.month.key).font(.headline).frame(minHeight: 44)
            }.accessibilityLabel("年月を選択、" + model.month.key)
            Spacer()
            Button { model.moveMonth(1) } label: { Image(systemName: "chevron.right").frame(minWidth: 44, minHeight: 44) }.accessibilityLabel("次の月")
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $choosingMonth) {
            NavigationStack {
                VStack {
                    TransactionCalendar(date: $selectedDate, recordedDates: [], selectsVisibleMonth: true)
                    Text("カレンダーの年月を押すと、年と月を選択できます。")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }.padding()
                .navigationTitle("年月を選択")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { choosingMonth = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完了") { model.selectMonth(selectedDate); choosingMonth = false }
                    }
                }
            }.presentationDetents([.large])
        }
    }
}
struct EntryView: View {
    @Bindable var model: KakeiboViewModel
    @FocusState private var memoFocused: Bool
    private var saveDisabled: Bool {
        model.isSaving || model.amount.isEmpty || model.categoryId == nil
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Picker("収支区分", selection: $model.type) { Text("支出").tag(TransactionType.expense); Text("収入").tag(TransactionType.income) }.pickerStyle(.segmented)
                    .onChange(of: model.type) { _, _ in model.selectDefaultCategory() }
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        Text(model.amount.isEmpty ? "0円" : model.amount + "円").font(.largeTitle).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing).minimumScaleFactor(0.5).accessibilityLabel("入力金額 " + (model.amount.isEmpty ? "0" : model.amount) + "円")
                        Button { model.clearAmount() } label: {
                            Image(systemName: "xmark.circle").font(.title2).frame(width: 44, height: 44)
                        }.accessibilityLabel("金額を全消去").disabled(model.amount.isEmpty)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                        ForEach(["1","2","3","4","5","6","7","8","9","00","0","⌫"], id: \.self) { digit in
                            Button {
                                model.message = nil
                                if digit == "⌫" { if !model.amount.isEmpty { model.amount.removeLast() } }
                                else { model.appendAmount(digit) }
                            } label: { Text(digit).font(.title2).frame(maxWidth: .infinity, minHeight: 52)
                                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                            }.buttonStyle(.plain)
                                .accessibilityLabel(digit == "⌫" ? "1桁削除" : digit == "00" ? "ゼロを2桁入力" : digit)
                        }
                    }
                }
                if model.choices.isEmpty { Text("設定でジャンルを追加してください。") }
                else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ジャンル").font(.headline)
                        CategoryButtons(categories: model.choices, selection: $model.categoryId,
                            defaultId: model.preferences.defaultCategory(for: model.type), setDefault: model.setDefaultCategory)
                        Text("長押しで起動時の初期ジャンルに設定").font(.caption).foregroundStyle(.secondary)
                    }
                }
                VStack(spacing: 0) {
                    RecordedDatePicker(date: $model.date, transactions: model.transactions)
                    if !model.activeAccounts.isEmpty {
                        Divider()
                        HStack {
                            Text("支払元・入金先")
                            Spacer(minLength: 8)
                            Picker("支払元・入金先", selection: $model.selectedAccountId) {
                                Text("未指定").tag(Optional<UUID>.none)
                                ForEach(model.activeAccounts) { account in
                                    Text(account.name).tag(Optional(account.id))
                                }
                            }
                            .labelsHidden()
                        }.frame(minHeight: 44)
                    }
                    Divider()
                    TextField("メモ（任意・1,000文字まで）", text: $model.memo, axis: .vertical)
                        .focused($memoFocused)
                        .padding(.vertical, 12)
                    Divider()
                    Toggle("節約可能", isOn: $model.isSavingsEligible)
                        .padding(.vertical, 8)
                        .accessibilityHint("節約できる取引として記録します。保存成功後はオフに戻ります。")
                }
                .padding(.horizontal, 16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }.padding().frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .dismissKeyboardOnSwipe()
        .navigationTitle("収支を入力")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if let message = model.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                Button {
                    memoFocused = false
                    model.save()
                } label: {
                    Text(model.isSaving ? "保存中…" : "保存")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(saveDisabled ? Color.secondary : Color.white)
                        .background(saveDisabled ? Color(uiColor: .tertiarySystemFill) : Color.accentColor,
                                    in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(saveDisabled)
            }
            .frame(maxWidth: 568)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }
}
struct HistoryView: View {
    @Bindable var model: KakeiboViewModel
    @State private var filter: UUID?
    @State private var savingsOnly = false
    @State private var editing: PersonalKakeiboDomain.Transaction?
    @State private var deleting: PersonalKakeiboDomain.Transaction?
    @State private var refunding: PersonalKakeiboDomain.Transaction?
    @State private var reverting: PersonalKakeiboDomain.Transaction?
    var rows: [PersonalKakeiboDomain.Transaction] { model.monthly.filter { (filter == nil || $0.categoryId == filter) && (!savingsOnly || $0.isSavingsEligible) } }

    /// Contract payments of the month (display-only). A filter on the genre or on savings applies to
    /// transactions only, so while one is on there are no payment rows.
    private var paymentRows: [HistoryPaymentRow] {
        guard filter == nil, !savingsOnly else { return [] }
        return FinanceRules.historyPayments(payments: model.finance.payments, contracts: model.finance.contracts,
                                            accounts: model.finance.accounts, postings: model.finance.postings,
                                            month: model.month)
    }

    private enum Item: Identifiable {
        case transaction(PersonalKakeiboDomain.Transaction)
        case payment(HistoryPaymentRow)
        var id: UUID {
            switch self {
            case .transaction(let entry): entry.id
            case .payment(let row): row.id
            }
        }
        var date: Date {
            switch self {
            case .transaction(let entry): entry.occurredAt
            case .payment(let row): row.date
            }
        }
        var isTransaction: Bool {
            if case .transaction = self { true } else { false }
        }
    }

    /// The transactions and the recorded installment and loan payments, newest first; on the same date a
    /// transaction comes first and the original order is kept.
    private var items: [Item] {
        let recorded: [Item] = paymentRows.filter { $0.phase == .recorded }.map { Item.payment($0) }
        let all: [Item] = rows.map { Item.transaction($0) } + recorded
        func newestFirst(_ lhs: (offset: Int, element: Item), _ rhs: (offset: Int, element: Item)) -> Bool {
            if lhs.element.date != rhs.element.date { return lhs.element.date > rhs.element.date }
            if lhs.element.isTransaction != rhs.element.isTransaction { return lhs.element.isTransaction }
            return lhs.offset < rhs.offset
        }
        return all.enumerated().sorted(by: newestFirst).map { $0.element }
    }
    var body: some View {
        List {
            MonthControl(model: model)
            if let summary = model.summary { Text("当月の総支出 " + yen(summary.expense)) }
            if let message = model.message { Text(message).foregroundStyle(.secondary) }
            Picker("ジャンルで絞り込み", selection: $filter) {
                Text("すべて").tag(Optional<UUID>.none)
                ForEach(model.categories) { Text($0.name + ($0.type == .income ? "（収入）" : "（支出）")).tag(Optional($0.id)) }
            }
            Toggle("節約可能な取引のみ", isOn: $savingsOnly)
            let scheduled = paymentRows.filter { $0.phase == .scheduled }
            if !scheduled.isEmpty {
                Section {
                    ForEach(scheduled) { row in scheduledRow(row) }
                } header: {
                    Text("支払予定（総支出に含みません）")
                }
            }
            if items.isEmpty { Text("この月の取引はありません。") }
            ForEach(items) { item in
                switch item {
                case .transaction(let entry): transactionRow(entry)
                case .payment(let row): recordedPaymentRow(row)
                }
            }
            ForEach(model.finance.refunds.filter { model.month.range.contains($0.date) }) { refund in
                VStack(alignment: .leading) {
                    Text("返金 " + yen(refund.amount))
                    Text(refund.date, style: .date).foregroundStyle(.secondary)
                    if !refund.memo.isEmpty { Text(refund.memo).foregroundStyle(.secondary) }
                }
            }
        }.navigationTitle("履歴").refreshable { model.refresh() }
            .sheet(item: $editing) { EditTransactionView(model: model, entry: $0) }
            .sheet(item: $refunding) { RefundEditorView(model: model, original: $0) }
            .confirmationDialog("取引を削除しますか？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("削除", role: .destructive) { if let entry = deleting { model.delete(entry.id) }; deleting = nil }
                Button("キャンセル", role: .cancel) { deleting = nil }
            } message: { if let entry = deleting { Text(yen(entry.amount) + "・" + (model.categories.first { $0.id == entry.categoryId }?.name ?? "")) } }
            .confirmationDialog("支払いの記録を取り消しますか？", isPresented: Binding(get: { reverting != nil }, set: { if !$0 { reverting = nil } }), titleVisibility: .visible) {
                Button("未確定に戻す") { revert(to: .pending) }
                Button("スキップにする", role: .destructive) { revert(to: .skipped) }
                Button("キャンセル", role: .cancel) { reverting = nil }
            } message: {
                Text("「未確定に戻す」は、支払予定に戻します。自動記録の契約では、次の起動で再び記録されます。「スキップにする」は、この回を払わなかったものとして残し、取り消せません。")
            }
    }
    @ViewBuilder private func transactionRow(_ entry: PersonalKakeiboDomain.Transaction) -> some View {
        Button { editing = entry } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text((entry.type == .income ? "収入 " : "支出 ") + yen(entry.amount)).foregroundStyle(.primary)
                Text(model.categories.first { $0.id == entry.categoryId }?.name ?? "不明なジャンル").foregroundStyle(.secondary)
                Text(entry.occurredAt, style: .date).foregroundStyle(.secondary)
                if let tag = model.managementTag(for: entry) {
                    Label(tag, systemImage: "tag")
                        .font(.caption).foregroundStyle(.blue)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                }
                if entry.isSavingsEligible { Label("節約可能", systemImage: "leaf").foregroundStyle(.green) }
                if !entry.memo.isEmpty { Text(entry.memo).foregroundStyle(.secondary) }
            }
        }.swipeActions {
            // Only the records registered together with others are held back: the interest of an
            // installment or loan payment is changed from the management screen, and a refunded
            // transaction stays. A subscription payment is taken back through a choice of what it becomes.
            switch model.recordLink(of: entry) {
            case .none:
                Button("削除", role: .destructive) { deleting = entry }
            case .simplePayment:
                Button("削除", role: .destructive) { reverting = entry }
            case .settlementPayment:
                Button("管理で変更") { model.openPaymentsInManagement() }
            case .refunded:
                EmptyView()
            }
            if entry.type == .expense { Button("返金") { refunding = entry } }
        }
    }

    /// A payment that falls due this month and is not confirmed yet. Opening it goes to the scheduled
    /// payments in management, the one place payments are recorded.
    private func scheduledRow(_ row: HistoryPaymentRow) -> some View {
        Button { model.openPaymentsInManagement() } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(row.contractName).foregroundStyle(.primary)
                    Spacer()
                    Label("未確定", systemImage: "clock").font(.caption).foregroundStyle(.primary)
                }
                Text("予定 " + yen(row.amount)).foregroundStyle(.primary)
                Text(row.date, style: .date).foregroundStyle(.primary)
                if let account = row.accountName { Text("支払元 " + account).foregroundStyle(.primary) }
            }
        }
        .accessibilityIdentifier("history.scheduled")
        .accessibilityHint("管理の支払予定を開きます")
    }

    /// An installment or loan payment settled this month: the whole payment with its split. Display-only.
    private func recordedPaymentRow(_ row: HistoryPaymentRow) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("分割・返済の支払い " + yen(row.amount)).foregroundStyle(.primary)
            Text(row.contractName).foregroundStyle(.primary)
            Text(row.date, style: .date).foregroundStyle(.primary)
            if let principal = row.principal, let interest = row.interest {
                Text("元金 " + yen(principal) + "・利息 " + yen(interest)).foregroundStyle(.primary)
                if interest > 0 {
                    Text("うち利息は、同じ日の支出に計上済みです。").foregroundStyle(.primary)
                }
            }
            if let account = row.accountName { Text("支払元 " + account).foregroundStyle(.primary) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("表示専用です")
        .accessibilityIdentifier("history.payment")
    }
    private func revert(to status: ScheduledPaymentStatus) {
        guard let entry = reverting else { return }
        reverting = nil
        guard case .simplePayment(let payment, _) = model.recordLink(of: entry) else { return }
        model.perform { try model.revertRecordedPayment(payment, to: status) }
    }
}
private struct RefundEditorView: View {
    let model: KakeiboViewModel
    let original: PersonalKakeiboDomain.Transaction
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var date = Date()
    @State private var accountId: UUID?
    @State private var memo = ""
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Text("元の支出 " + yen(original.amount))
                TextField("返金額", text: $amount).keyboardType(.numberPad)
                DatePicker("返金日", selection: $date, displayedComponents: .date)
                Picker("返金先", selection: $accountId) {
                    Text("未指定").tag(Optional<UUID>.none)
                    ForEach(model.activeAccounts) { Text($0.name).tag(Optional($0.id)) }
                }
                TextField("メモ", text: $memo, axis: .vertical)
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("返金を記録")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        do {
                            try model.refund(transactionId: original.id,
                                amount: AmountValidator.parse(amount), date: date,
                                accountId: accountId, memo: memo)
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                }
            }
        }
    }
}
struct EditTransactionView: View {
    let model: KakeiboViewModel
    let entry: PersonalKakeiboDomain.Transaction
    @Environment(\.dismiss) private var dismiss
    @State private var amount: String
    @State private var category: UUID
    @State private var date: Date
    @State private var memo: String
    @State private var isSavingsEligible: Bool
    @State private var error: String?
    init(model: KakeiboViewModel, entry: PersonalKakeiboDomain.Transaction) {
        self.model = model; self.entry = entry
        _amount = State(initialValue: String(entry.amount)); _category = State(initialValue: entry.categoryId)
        _date = State(initialValue: entry.occurredAt); _memo = State(initialValue: entry.memo)
        _isSavingsEligible = State(initialValue: entry.isSavingsEligible)
    }
    private var link: RecordLink { model.recordLink(of: entry) }
    private var locked: Bool { link.isLocked }
    private var lockedReason: String? {
        switch link {
        case .settlementPayment:
            "分割払い・ローンの支払いの記録のため、ここでは変更できません。管理の「支払予定」で、日付の変更と、誤って確認した記録の取り消しができます。金額を変えるには、残りの条件の変更または繰上返済を使ってください。"
        case .refunded:
            "返金の記録があるため、変更できません。"
        case .none, .simplePayment:
            nil
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Text(entry.type == .expense ? "支出" : "収入")
                if let reason = lockedReason {
                    Section {
                        Text(reason).accessibilityIdentifier("edit.lockedReason")
                        if case .settlementPayment = link {
                            Button("管理の「支払予定」を開く") { dismiss(); model.openPaymentsInManagement() }
                                .accessibilityIdentifier("edit.openPayments")
                        }
                    }
                }
                TextField("金額", text: $amount).keyboardType(.numberPad).disabled(locked)
                    .accessibilityIdentifier("edit.amount")
                CategoryButtons(categories: model.categories.filter { $0.type == entry.type && (!$0.isArchived || $0.id == entry.categoryId) }.sorted { $0.sortOrder < $1.sortOrder }, selection: Binding(get: { Optional(category) }, set: { if let id = $0 { category = id } })).disabled(locked)
                RecordedDatePicker(date: $date, transactions: model.transactions).disabled(locked)
                TextField("メモ", text: $memo, axis: .vertical).disabled(locked)
                    .accessibilityIdentifier("edit.memo")
                Toggle("節約可能", isOn: $isSavingsEligible).disabled(locked)
                    .accessibilityIdentifier("edit.savings")
                if let error { Text(error).foregroundStyle(.red) }
            }.dismissKeyboardOnSwipe().navigationTitle("取引を編集").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") {
                    do { try model.update(entry, amount: amount, category: category, date: date, memo: memo, isSavingsEligible: isSavingsEligible); dismiss() }
                    catch { self.error = error.localizedDescription }
                }.disabled(locked).accessibilityIdentifier("edit.save") }
            }
        }
    }
}
private enum HomeMode: String, CaseIterable {
    case real = "実家計簿", effective = "実質家計簿"
}

struct AnalyticsView: View {
    let model: KakeiboViewModel
    @State private var mode: HomeMode = .real
    @State private var trend: [(month: String, income: Int64, expense: Int64)] = []
    @State private var effectiveTrend: [(month: String, amount: Int64)] = []
    @State private var annual: (income: Int64, expense: Int64)?
    @State private var editingBudget = false

    private var dueThisMonth: Int64? {
        try? model.pendingPayments.filter { model.month.range.contains($0.dueDate) }
            .reduce(Int64(0)) { try FinanceRules.add($0, $1.expectedAmount) }
    }
    private var normalizedContracts: Int64 {
        let decimal = model.finance.contracts.filter {
            $0.status != .ended && $0.kind != .loan && $0.kind != .installment
        }.reduce(Decimal.zero) { sum, contract in
            sum + ((try? contract.interval.monthlyEquivalent(contract.expectedAmount)) ?? .zero)
        }
        return NSDecimalNumber(decimal: decimal).int64Value
    }
    private var upcoming: [ScheduledPayment] {
        let end = model.month.shifted(12).start
        return model.pendingPayments.filter { $0.dueDate >= model.month.start && $0.dueDate < end }
    }
    private var modePicker: some View {
        Picker("表示", selection: $mode) {
            ForEach(HomeMode.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
        }.pickerStyle(.segmented)
    }
    /// Changes whenever the data behind the trend charts changes. Kept out of `body` so the
    /// type checker does not have to solve the concatenation together with the whole list.
    private var trendTaskID: String {
        let transactions = String(model.transactions.count)
        let payments = String(model.finance.payments.count)
        let assets = String(model.finance.assets.count)
        return model.month.key + transactions + payments + assets
    }
    var body: some View {
        List {
            MonthControl(model: model)
            CommitmentCard(model: model) { editingBudget = true }
            modePicker
            if mode == .real {
                realContent
            } else {
                effectiveContent
            }
            upcomingContent
            deadlineContent
        }
        .navigationTitle("ホーム")
        .toolbar { ToolbarItem(placement: .primaryAction) { RegistrationMenu(model: model) } }
        .sheet(isPresented: $editingBudget) { MonthlyBudgetSheet(model: model) }
        .task(id: trendTaskID) {
            loadTrend()
        }
    }
    @ViewBuilder private var realContent: some View {
        if let summary = model.summary {
                    Section("当月の実収支（利用日基準）") {
                        Text("収入 " + yen(summary.income))
                        Text("支出 " + yen(summary.expense))
                        Text("収支 " + yen(summary.balance))
                        Text("未払いの支払予定 " + (dueThisMonth.map(yen) ?? "計算不可"))
                    }
                    Section("口座とカード") {
                        if model.accountBalancesIncomplete {
                            Text("口座未指定の取引があり、残高は未確定です。")
                                .foregroundStyle(.orange)
                        }
                        ForEach(model.activeAccounts) { account in
                            Text(account.name + " " + (model.balance(for: account).map(yen) ?? "計算不可"))
                        }
                    }
                    Section("カテゴリ別支出") {
                        let positive = model.categories.filter {
                            (summary.expensesByCategory[$0.id] ?? 0) > 0
                        }
                        if positive.isEmpty { Text("支出はありません。") }
                        else {
                            Chart(positive) { category in
                                SectorMark(angle: .value("支出",
                                    Double(summary.expensesByCategory[category.id] ?? 0)))
                                    .foregroundStyle(by: .value("ジャンル", category.name))
                            }.frame(height: 220).accessibilityHidden(true)
                        }
                        ForEach(model.categories.filter { summary.expensesByCategory[$0.id] != nil }) {
                            Text($0.name + " " + yen(summary.expensesByCategory[$0.id] ?? 0))
                        }
                    }
                    if let annual {
                        Section("選択年の収支") {
                            Text("収入 " + yen(annual.income))
                            Text("支出 " + yen(annual.expense))
                        }
                    }
                    Section("12か月の推移") {
                        Chart(Array(trend.enumerated()), id: \.offset) { item in
                            BarMark(x: .value("月", item.element.month),
                                    y: .value("収入", Double(item.element.income)))
                                .foregroundStyle(by: .value("区分", "収入"))
                                .position(by: .value("区分", "収入"))
                            BarMark(x: .value("月", item.element.month),
                                    y: .value("支出", Double(item.element.expense)))
                                .foregroundStyle(by: .value("区分", "支出"))
                                .position(by: .value("区分", "支出"))
                        }.frame(height: 230).accessibilityHidden(true)
                        ForEach(Array(trend.enumerated()), id: \.offset) { item in
                            Text(item.element.month + "：収入 " + yen(item.element.income)
                                 + "／支出 " + yen(item.element.expense))
                        }
                    }
        } else { Text("集計できません。エラーを確認して再読み込みしてください。") }
    }
    @ViewBuilder private var effectiveContent: some View {
        if let cost = model.effective {
                    Section("当月の実質生活コスト") {
                        Text("継続契約 " + yen(cost.contracts))
                        Text("所有物 " + yen(cost.assets))
                        Text("合計 " + yen(cost.total)).font(.headline)
                        Text("契約の比較用月額 約" + yen(normalizedContracts))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Section("12か月の実質コスト") {
                        Chart(Array(effectiveTrend.enumerated()), id: \.offset) { item in
                            BarMark(x: .value("月", item.element.month),
                                    y: .value("実質コスト", Double(item.element.amount)))
                        }.frame(height: 230).accessibilityHidden(true)
                        ForEach(Array(effectiveTrend.enumerated()), id: \.offset) { item in
                            Text(item.element.month + " " + yen(item.element.amount))
                        }
                    }
        } else { Text("実質コストを計算できません。") }
    }
    @ViewBuilder private var upcomingContent: some View {
            Section("これからの支払い") {
                if upcoming.isEmpty { Text("予定はありません。") }
                ForEach(upcoming.prefix(12)) { payment in
                    let contractName = model.contract(for: payment)?.name ?? "支払予定"
                    let dueText = payment.dueDate.formatted(date: .abbreviated, time: .omitted)
                    let amountText = yen(payment.expectedAmount)
                    Text(contractName + "・" + dueText + "・" + amountText)
                }
            }
    }
    @ViewBuilder private var deadlineContent: some View {
            Section("契約の期限") {
                let today = Month.calendar.startOfDay(for: Date())
                let end = Month.calendar.date(byAdding: .day, value: 30, to: today)!
                ForEach(model.finance.contracts.filter { contract in
                    contract.status != .ended &&
                    ([contract.renewalDate, contract.cancellationDeadline].compactMap { $0 }
                        .contains { $0 >= today && $0 <= end })
                }) { contract in
                    Text(contract.name + "・更新または解約期限を確認")
                }
            }
    }
    private func loadTrend() {
        do {
            trend = try (-11...0).map { offset in
                let month = model.month.shifted(offset)
                let summary = try MonthlySummary.calculate(model.transactions, in: month.range,
                    refunds: model.finance.refunds)
                return (month.key, summary.income, summary.expense)
            }
            effectiveTrend = try (-11...0).map { offset in
                let month = model.month.shifted(offset)
                return (month.key, try FinanceRules.effectiveMonth(model.finance, month: month).total)
            }
            let year = Month.calendar.component(.year, from: model.month.start)
            let january = try Month(key: String(format: "%04d-01", year))
            var income: Int64 = 0; var expense: Int64 = 0
            for offset in 0..<12 {
                let value = try MonthlySummary.calculate(model.transactions,
                    in: january.shifted(offset).range, refunds: model.finance.refunds)
                income = try FinanceRules.add(income, value.income)
                expense = try FinanceRules.add(expense, value.expense)
            }
            annual = (income, expense)
        } catch {
            trend = []; effectiveTrend = []; annual = nil
            model.error = error.localizedDescription
        }
    }
}
