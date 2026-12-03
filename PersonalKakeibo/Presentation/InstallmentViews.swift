import SwiftUI
import PersonalKakeiboDomain
import PersonalKakeiboApplication

/// Registers an installment purchase from the purchase amount, the total to pay and the cycle count.
struct InstallmentRegisterView: View {
    let model: KakeiboViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var principal = ""
    @State private var total = ""
    @State private var cycles = "12"
    @State private var purchaseDate = Date()
    @State private var firstDue = Date()
    @State private var categoryId: UUID
    @State private var paymentAccountId: UUID?
    @State private var liabilityAccountId: UUID?
    @State private var memo = ""
    @State private var registerAsset = false
    /// The useful life is entered as whole years plus months (0...11); only the total in months is saved.
    @State private var usefulYears = "3"
    @State private var usefulMonths = "0"
    @State private var residual = "0"
    @State private var assetKind = ""
    /// Until the user types a kind, it follows the selected expense category.
    @State private var assetKindEdited = false
    @State private var useBonus = false
    @State private var bonusMonths: Set<Int> = [6, 12]
    @State private var bonusAmount = ""
    @State private var error: String?
    /// Off by default: a plan without a fee or interest is registered with the total equal to the purchase amount.
    @State private var hasFee = false
    @State private var showDetails = false
    @State private var creatingAccount: QuickAccountRole?

    init(model: KakeiboViewModel) {
        self.model = model
        _categoryId = State(initialValue: model.categories.first { $0.type == .expense && !$0.isArchived }?.id ?? UUID())
        _paymentAccountId = State(initialValue: model.activeAccounts.first { $0.kind == .bank || $0.kind == .cash }?.id)
        _liabilityAccountId = State(initialValue: model.activeAccounts.first { $0.kind.isLiability }?.id)
    }

    private var payers: [FinanceAccount] { model.activeAccounts.filter { $0.kind == .bank || $0.kind == .cash } }
    private var liabilities: [FinanceAccount] { model.activeAccounts.filter { $0.kind.isLiability } }

    private var parsed: (principal: Int64, total: Int64, cycles: Int)? {
        guard let amount = try? AmountValidator.parse(principal), let count = Int(cycles) else { return nil }
        if !hasFee { return (amount, amount, count) }
        guard let sum = try? AmountValidator.parse(total) else { return nil }
        return (amount, sum, count)
    }

    /// Payment dates implied by the first due date and the cycle count (monthly).
    private var dueDates: [Date]? {
        guard let count = Int(cycles), (2...InstallmentSchedule.cycleRange.upperBound).contains(count) else { return nil }
        let first = Month.calendar.startOfDay(for: firstDue)
        return try? (0..<count).map { try BillingInterval().date(from: first, index: $0) }
    }

    private var bonusInput: FinanceUseCases.InstallmentInput.BonusInput? {
        guard useBonus, let extra = try? AmountValidator.parse(bonusAmount) else { return nil }
        return FinanceUseCases.InstallmentInput.BonusInput(months: bonusMonths, amount: extra)
    }

    private func bonusCount(_ dates: [Date]) -> Int {
        BonusSchedule.bonusFlags(dueDates: dates, bonusMonths: bonusMonths).filter { $0 }.count
    }

    private func monthBinding(_ month: Int) -> Binding<Bool> {
        Binding(get: { bonusMonths.contains(month) },
                set: { isOn in
                    if isOn { bonusMonths.insert(month) } else { bonusMonths.remove(month) }
                })
    }

    private func bonusProblem(_ value: (principal: Int64, total: Int64, cycles: Int)) -> String? {
        guard useBonus else { return nil }
        guard let extra = try? AmountValidator.parse(bonusAmount) else {
            return "ボーナス月の加算額は、1円以上の整数で入力してください。"
        }
        if bonusMonths.isEmpty { return "ボーナス月を1つ以上選んでください。" }
        guard let dates = dueDates else { return nil }
        let count = bonusCount(dates)
        if count == 0 { return "支払期間にボーナス月が含まれません。" }
        let extras = extra.multipliedReportingOverflow(by: Int64(count))
        if extras.overflow || value.total - extras.partialValue < Int64(value.cycles) {
            return "加算額が大きすぎます。加算額の合計を引いた毎月の部分が、回数以上になるようにしてください。"
        }
        return nil
    }

    /// Why saving is not possible yet, or nil when the input is valid.
    private var problem: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "名前を入力してください。" }
        guard let value = parsed else {
            return hasFee ? "購入額と支払総額は、1円以上の整数で入力してください。"
                          : "購入額は、1円以上の整数で入力してください。"
        }
        if !(2...InstallmentSchedule.cycleRange.upperBound).contains(value.cycles) {
            return "回数は2回以上1,200回以下で入力してください。"
        }
        if value.total < value.principal { return "支払総額は購入額以上である必要があります。" }
        if value.total < Int64(value.cycles) { return "支払総額は回数以上である必要があります。" }
        if let message = bonusProblem(value) { return message }
        if registerAsset, let message = assetProblem { return message }
        if payers.isEmpty { return "支払元（現金・銀行口座）を追加してください。" }
        if liabilities.isEmpty { return "未払口座（クレジットカード・借入金）を追加してください。" }
        if paymentAccountId == nil || liabilityAccountId == nil { return "支払元と未払口座を選んでください。" }
        return nil
    }

    /// A whole number from a field; an empty field counts as 0, anything else that is not digits is nil.
    private func wholeNumber(_ text: String) -> Int? {
        if text.isEmpty { return 0 }
        guard text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(text)
    }

    /// The useful life in months (years × 12 + months), or nil when it is not 1...1,200 months.
    private var usefulTotalMonths: Int? {
        guard let years = wholeNumber(usefulYears), let months = wholeNumber(usefulMonths),
              years <= 100, months <= 11 else { return nil }
        let total = years * 12 + months
        return (1...1_200).contains(total) ? total : nil
    }

    private var residualValue: Int64? {
        if residual.isEmpty { return 0 }
        guard residual.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int64(residual)
    }

    private var categoryName: String { model.categories.first { $0.id == categoryId }?.name ?? "その他" }

    private var assetKindName: String {
        let raw = (assetKindEdited ? assetKind : categoryName).trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "その他" : raw
    }

    private var assetKindBinding: Binding<String> {
        Binding(get: { assetKindEdited ? assetKind : categoryName },
                set: { assetKind = $0; assetKindEdited = true })
    }

    /// Why the asset fields cannot be saved, or nil. The same limits as `FinanceRules.validate` applies.
    private var assetProblem: String? {
        guard wholeNumber(usefulYears) != nil, wholeNumber(usefulMonths) != nil else {
            return "使用予定の年と月は、0以上の整数で入力してください。"
        }
        if let months = wholeNumber(usefulMonths), months > 11 { return "使用予定の月は、0〜11で入力してください。" }
        if usefulTotalMonths == nil { return "使用予定は、1か月以上1,200か月（100年）以下で入力してください。" }
        guard let residualValue else { return "予想残存価値は、0円以上の整数で入力してください。" }
        if let price = parsed?.principal, residualValue > price { return "予想残存価値は、購入額以下で入力してください。" }
        if assetKindName.count > 100 { return "所有物の種類は、100文字以内で入力してください。" }
        return nil
    }

    /// "What will this add to the effective monthly cost?", from the same spreading as the effective budget.
    private var assetEstimate: AssetCostEstimate? {
        guard registerAsset, assetProblem == nil, let price = parsed?.principal,
              let months = usefulTotalMonths, let residualValue else { return nil }
        return FinanceRules.assetCostEstimate(price: price, residual: residualValue, usefulMonths: months)
    }

    /// True when the reason saving is blocked is a field inside "詳細", so the section must be opened.
    private var problemInDetails: Bool {
        guard let value = parsed else { return false }
        return bonusProblem(value) != nil || (registerAsset && assetProblem != nil)
    }

    /// The schedule for the amounts entered, independent of the accounts: the same functions as when saving.
    private var schedule: [InstallmentPayment]? {
        guard let value = parsed,
              (2...InstallmentSchedule.cycleRange.upperBound).contains(value.cycles),
              value.total >= value.principal, value.total >= Int64(value.cycles),
              bonusProblem(value) == nil else { return nil }
        if let bonus = bonusInput, let dates = dueDates {
            return try? BonusSchedule.make(principal: value.principal, total: value.total, dueDates: dates,
                                           bonusMonths: bonus.months, bonusAmount: bonus.amount)
        }
        return try? InstallmentSchedule.make(principal: value.principal, total: value.total, cycles: value.cycles)
    }

    private var preview: [InstallmentPayment]? { problem == nil ? schedule : nil }

    /// "What do I pay each month?", shown right under the amount and cycle fields.
    private var estimate: String? {
        guard let schedule, let last = schedule.last else { return nil }
        if let bonus = bonusInput, let dates = dueDates {
            let flags = BonusSchedule.bonusFlags(dueDates: dates, bonusMonths: bonus.months)
            let normal = zip(schedule, flags).first { !$0.1 }?.0.amount
            let bonusMonth = zip(schedule, flags).first { $0.1 }?.0.amount
            var parts: [String] = []
            if let normal { parts.append("通常月 " + yen(normal)) }
            if let bonusMonth { parts.append("ボーナス月 " + yen(bonusMonth)) }
            parts.append("最終回 " + yen(last.amount))
            return parts.joined(separator: "・")
        }
        let first = schedule[0].amount
        if schedule.count == 1 || last.amount == first { return "毎回 " + yen(first) }
        let range = schedule.count == 2 ? "1回目" : "1〜\(schedule.count - 1)回目"
        return range + " " + yen(first) + "・最終回 " + yen(last.amount)
    }

    @ViewBuilder private var purchaseSection: some View {
        Section("購入") {
            TextField("名前（例: パソコン）", text: $name).accessibilityIdentifier("installment.name")
            Picker("支出カテゴリ", selection: $categoryId) {
                ForEach(model.categories.filter { $0.type == .expense && !$0.isArchived }) {
                    Text($0.name).tag($0.id)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("installment.category")
            UnitField(title: "購入額（元本）", unit: "円", text: $principal, identifier: "installment.principal")
            Toggle("手数料・利息あり", isOn: $hasFee).accessibilityIdentifier("installment.hasFee")
            if hasFee {
                UnitField(title: "支払総額（手数料・利息を含む）", unit: "円", text: $total, identifier: "installment.total")
            } else {
                Text("手数料・利息がある場合はオンにして、支払総額を入力してください。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            UnitField(title: "支払回数", unit: "回", text: $cycles, identifier: "installment.cycles", prompt: "12")
            DatePicker("初回支払日", selection: $firstDue, displayedComponents: .date)
            if let estimate {
                Text(estimate).font(.headline).monospacedDigit()
                    .accessibilityIdentifier("installment.estimate")
            }
            Text("毎月払いです。各回は円未満を切り捨て、余りは最終回に足します。")
                .font(.caption).foregroundStyle(.secondary)
            if !registerAsset {
                Text("所有物として登録すると、購入額が使用期間に配分されて実質家計簿に反映されます（詳細で設定）。")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("installment.assetHint")
            }
        }
    }

    @ViewBuilder private var conditionsSection: some View {
        Section("支払条件") {
            if payers.isEmpty {
                Button("支払元（現金・銀行口座）を追加") { creatingAccount = .payer }
                    .accessibilityIdentifier("installment.addPayer")
            } else {
                Picker("支払元の口座", selection: $paymentAccountId) {
                    Text("選択").tag(Optional<UUID>.none)
                    ForEach(payers) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            if liabilities.isEmpty {
                Button("未払口座（カード・借入金）を追加") { creatingAccount = .liability }
                    .accessibilityIdentifier("installment.addLiability")
            } else {
                Picker("未払口座", selection: $liabilityAccountId) {
                    Text("選択").tag(Optional<UUID>.none)
                    ForEach(liabilities) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            Text("購入額は未払口座の残高に加わります。購入額は支出に計上せず、手数料・利息だけを支払月の費用にします。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var bonusFields: some View {
        Toggle("ボーナス月に加算する", isOn: $useBonus).accessibilityIdentifier("installment.useBonus")
        if useBonus {
            UnitField(title: "ボーナス月ごとの加算額", unit: "円", text: $bonusAmount, identifier: "installment.bonusAmount")
            ForEach(1...12, id: \.self) { month in
                Toggle("\(month)月", isOn: monthBinding(month))
            }
            Text("選んだ月の支払日に、加算額を足します。支払日は初回支払日と同じ日です。加算額を除いた総額を、毎月の部分として回数で割ります。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// An explicit button, not a DisclosureGroup: a plain action that XCUITest and VoiceOver can drive and
    /// that reports its state ("開いています" / "閉じています").
    @ViewBuilder private var detailsSection: some View {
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
            .accessibilityIdentifier("installment.detailsToggle")
            .accessibilityValue(showDetails ? "開いています" : "閉じています")
            if showDetails {
                DatePicker("購入日", selection: $purchaseDate, displayedComponents: .date)
                bonusFields
                Toggle("購入した所有物として登録", isOn: $registerAsset)
                    .accessibilityIdentifier("installment.registerAsset")
                if registerAsset {
                    UnitField(title: "使用予定（年）", unit: "年", text: $usefulYears,
                              identifier: "installment.usefulYears", prompt: "3")
                    UnitField(title: "使用予定（月）", unit: "か月", text: $usefulMonths,
                              identifier: "installment.usefulMonths", prompt: "0")
                    UnitField(title: "予想残存価値", unit: "円", text: $residual,
                              identifier: "installment.residual", prompt: "0")
                    TextField("所有物の種類", text: assetKindBinding)
                        .accessibilityIdentifier("installment.assetKind")
                    if let estimate = assetEstimate {
                        Text("実質コストの目安: 毎月 約" + yen(estimate.firstMonthly) + " × \(estimate.months)か月（購入月から）")
                            .accessibilityIdentifier("installment.assetEstimate")
                    }
                }
                TextField("メモ", text: $memo, axis: .vertical).accessibilityIdentifier("installment.memo")
            }
        }
    }

    @ViewBuilder private var previewSection: some View {
        if let preview, let first = preview.first, let last = preview.last {
            Section("支払予定") {
                Text("\(preview.count)回・合計 \(yen(installmentTotal(preview)))")
                Text("1回目 \(describe(first))")
                Text("最終回 \(describe(last))")
                Text("手数料・利息の合計 \(yen(installmentInterest(preview)))")
                if let bonus = bonusInput, let dates = dueDates {
                    Text("ボーナス月に\(bonusCount(dates))回、\(yen(bonus.amount))を加算")
                }
            }
            .accessibilityIdentifier("installment.preview")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                purchaseSection
                conditionsSection
                detailsSection
                previewSection
                if let problem {
                    Text(problem).foregroundStyle(.red).accessibilityIdentifier("installment.problem")
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .onChange(of: problemInDetails) { _, inDetails in if inDetails { showDetails = true } }
            .navigationTitle("分割払いを登録")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("登録") { save() }
                        .disabled(problem != nil)
                        .accessibilityIdentifier("installment.save")
                }
                // The number pad has no return key, and on a small iPhone the keyboard covers the account buttons and
                // the problem text at the bottom of the form: give it a way to close.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("閉じる") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .accessibilityIdentifier("installment.hideKeyboard")
                }
            }
            .sheet(item: $creatingAccount) { role in
                QuickAccountView(model: model, role: role) { id in
                    switch role {
                    case .payer: paymentAccountId = id
                    case .liability: liabilityAccountId = id
                    }
                }
            }
        }
    }

    private func save() {
        guard problem == nil, let value = parsed,
              let paymentAccountId, let liabilityAccountId else { return }
        let asset: FinanceUseCases.InstallmentInput.AssetInput?
        if registerAsset, let months = usefulTotalMonths, let residualValue {
            asset = .init(category: assetKindName, usefulMonths: months, expectedResidual: residualValue)
        } else {
            asset = nil
        }
        let input = FinanceUseCases.InstallmentInput(name: name, categoryId: categoryId,
            principal: value.principal, totalPayment: value.total, cycles: value.cycles,
            purchaseDate: purchaseDate, firstDueDate: firstDue, paymentAccountId: paymentAccountId,
            liabilityAccountId: liabilityAccountId, memo: memo, asset: asset, bonus: bonusInput)
        do { try model.registerInstallment(input); dismiss() }
        catch { self.error = error.localizedDescription }
    }
}

/// Progress of one installment plan with cancel, prepayment and term changes.
struct InstallmentDetailView: View {
    let model: KakeiboViewModel
    let contractId: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingCancel = false
    @State private var sheet: InstallmentAction?
    @State private var error: String?

    private var contract: FinanceContract? { model.finance.contracts.first { $0.id == contractId } }
    private var status: InstallmentStatus? { try? model.finance.installmentStatus(for: contractId) }
    private var payments: [ScheduledPayment] {
        model.finance.payments.filter { $0.contractId == contractId }.sorted { $0.dueDate < $1.dueDate }
    }

    var body: some View {
        NavigationStack {
            List {
                if let contract, let status {
                    Section("内容") {
                        Text(contract.name).font(.headline)
                        row("購入額（元本）", yen(contract.principal ?? 0))
                        row("支払総額", yen(contract.totalPayment ?? 0))
                        if let months = contract.bonusMonths, let extra = contract.bonusAmount {
                            row("ボーナス月", bonusMonthsText(months)).accessibilityIdentifier("installment.bonusMonths")
                            row("ボーナス加算額", yen(extra))
                        }
                        if contract.status == .ended { Text("終了済み").foregroundStyle(.secondary) }
                    }
                    Section("残り") {
                        row("支払済みの回数", "\(status.paidCount)回")
                        row("残りの回数", "\(status.remainingCount)回").accessibilityIdentifier("installment.remainingCount")
                        row("残りの支払額", yen(status.remainingPayment)).accessibilityIdentifier("installment.remainingPayment")
                        row("残りの元本", yen(status.remainingPrincipal)).accessibilityIdentifier("installment.remainingPrincipal")
                    }
                    Section("操作") {
                        if contract.bonusAmount == nil {
                            Button("残りの条件を変更") { sheet = .terms(status) }
                                .disabled(status.remainingCount == 0)
                        } else {
                            Text("ボーナス払いの残りの条件は変更できません。取り消して、登録し直してください。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Button("一括で繰上返済") { sheet = .prepay(status) }
                            .disabled(status.remainingCount == 0 || status.remainingPrincipal <= 0)
                        Button("取消（未払いの予定をすべて取り消す）", role: .destructive) { confirmingCancel = true }
                            .disabled(status.remainingCount == 0)
                        Text("確認済みの支払は変わりません。支払いの確認は「支払予定」から行います。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Section("支払予定") {
                        ForEach(payments) { payment in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(payment.dueDate.formatted(date: .abbreviated, time: .omitted))
                                    Text(label(payment)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(yen(payment.actualAmount ?? payment.expectedAmount)).monospacedDigit()
                            }
                        }
                    }
                } else {
                    Text("この分割払いは見つかりません。")
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("分割払い")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("閉じる") { dismiss() } } }
            .sheet(item: $sheet) { InstallmentActionView(model: model, contractId: contractId, action: $0) }
            .confirmationDialog("分割払いを取り消しますか？", isPresented: $confirmingCancel, titleVisibility: .visible) {
                Button("取り消す", role: .destructive) { cancel() }
                Button("やめる", role: .cancel) {}
            } message: {
                if let status {
                    Text("未払いの\(status.remainingCount)回分を取り消し、未払口座から残りの元本 \(yen(status.remainingPrincipal)) を戻します。確認済みの支払は変わりません。")
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).monospacedDigit() }
    }

    private func label(_ payment: ScheduledPayment) -> String {
        let text: String
        switch payment.status {
        case .pending:
            text = "予定・元本 \(yen(payment.plannedPrincipal ?? 0))・利息 \(yen(payment.plannedInterest ?? 0))"
        case .recorded:
            text = "確認済み・元本 \(yen(payment.principalAmount ?? 0))・利息 \(yen(payment.interestAmount ?? 0))"
        case .cancelled: text = "取消済み"
        case .skipped: text = "スキップ"
        }
        return isBonusPayment(payment) ? "ボーナス月・\(text)" : text
    }

    private func isBonusPayment(_ payment: ScheduledPayment) -> Bool {
        guard let months = contract?.bonusMonths else { return false }
        return months.contains(Month.calendar.component(.month, from: payment.dueDate))
    }

    private func bonusMonthsText(_ months: [Int]) -> String {
        months.map { "\($0)月" }.joined(separator: "・")
    }

    private func cancel() {
        guard let status else { return }
        do {
            try model.cancelInstallment(contractId, date: Date(), expectedPendingCount: status.remainingCount,
                expectedRemainingPrincipal: status.remainingPrincipal)
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

enum InstallmentAction: Identifiable {
    case prepay(InstallmentStatus)
    case terms(InstallmentStatus)
    var id: String {
        switch self {
        case .prepay: return "prepay"
        case .terms: return "terms"
        }
    }
    var status: InstallmentStatus {
        switch self {
        case .prepay(let value): return value
        case .terms(let value): return value
        }
    }
}

/// Prepayment and term-change forms. Both show what will happen and ask before applying it.
struct InstallmentActionView: View {
    let model: KakeiboViewModel
    let contractId: UUID
    let action: InstallmentAction
    @Environment(\.dismiss) private var dismiss
    @State private var fee = "0"
    @State private var date = Date()
    @State private var remainingTotal = ""
    @State private var remainingCycles = ""
    @State private var confirming = false
    @State private var error: String?

    private var status: InstallmentStatus { action.status }

    private var feeValue: Int64? {
        fee.isEmpty ? 0 : Int64(fee).flatMap { $0 >= 0 ? $0 : nil }
    }

    private var termsPreview: [InstallmentPayment]? {
        guard let total = try? AmountValidator.parse(remainingTotal), let cycles = Int(remainingCycles) else { return nil }
        return try? InstallmentSchedule.make(principal: status.remainingPrincipal, total: total, cycles: cycles)
    }

    private var problem: String? {
        switch action {
        case .prepay:
            return feeValue == nil ? "手数料は0円以上の整数で入力してください。" : nil
        case .terms:
            guard let total = try? AmountValidator.parse(remainingTotal), Int(remainingCycles) != nil else {
                return "残りの支払総額と回数を入力してください。"
            }
            if total < status.remainingPrincipal { return "残りの支払総額は残りの元本以上である必要があります。" }
            if termsPreview == nil { return "回数は1回以上1,200回以下で、残りの支払総額は回数以上にしてください。" }
            return nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                switch action {
                case .prepay:
                    Section("繰上返済") {
                        row("残りの元本", yen(status.remainingPrincipal))
                        DatePicker("支払日", selection: $date, displayedComponents: .date)
                        TextField("手数料（任意）", text: $fee).keyboardType(.numberPad)
                        row("支払額", yen(status.remainingPrincipal + (feeValue ?? 0)))
                        Text("残りの元本は支出に計上せず、手数料だけを支出にします。未払いの予定\(status.remainingCount)回分は取り消されます。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                case .terms:
                    Section("残りの条件") {
                        row("残りの元本", yen(status.remainingPrincipal))
                        row("現在の残りの支払額", "\(yen(status.remainingPayment))・\(status.remainingCount)回")
                        TextField("新しい残りの支払総額", text: $remainingTotal).keyboardType(.numberPad)
                        TextField("新しい残りの回数", text: $remainingCycles).keyboardType(.numberPad)
                    }
                    if let preview = termsPreview, problem == nil, let first = preview.first, let last = preview.last {
                        Section("作り直す予定") {
                            Text("\(preview.count)回・合計 \(yen(installmentTotal(preview)))")
                            Text("1回目 \(yen(first.amount))／最終回 \(yen(last.amount))")
                            Text("確認済みの支払と残りの元本は変わりません。")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if let problem { Text(problem).foregroundStyle(.red) }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(action.id == "prepay" ? "一括で繰上返済" : "残りの条件を変更")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("実行") { confirming = true }.disabled(problem != nil)
                }
            }
            .alert("実行しますか？", isPresented: $confirming) {
                Button("実行") { apply() }
                Button("やめる", role: .cancel) {}
            } message: { Text(summary) }
        }
    }

    private var summary: String {
        switch action {
        case .prepay:
            let payment = yen(status.remainingPrincipal + (feeValue ?? 0))
            let principal = yen(status.remainingPrincipal)
            let fee = yen(feeValue ?? 0)
            return "\(payment)を支払元の口座から支払い、未払口座から\(principal)を引きます。手数料は\(fee)です。"
        case .terms:
            return "未払いの\(status.remainingCount)回分を取り消し、新しい予定に作り直します。"
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).monospacedDigit() }
    }

    private func apply() {
        do {
            switch action {
            case .prepay:
                guard let feeValue else { return }
                try model.prepayInstallment(contractId, date: date, fee: feeValue,
                    expectedPendingCount: status.remainingCount, expectedRemainingPrincipal: status.remainingPrincipal)
            case .terms:
                guard let total = try? AmountValidator.parse(remainingTotal), let cycles = Int(remainingCycles) else { return }
                try model.changeInstallmentTerms(contractId, remainingTotal: total, remainingCycles: cycles,
                    expectedPendingCount: status.remainingCount, expectedRemainingPrincipal: status.remainingPrincipal)
            }
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

private func installmentTotal(_ list: [InstallmentPayment]) -> Int64 {
    list.reduce(Int64(0)) { $0 + $1.amount }
}

private func installmentInterest(_ list: [InstallmentPayment]) -> Int64 {
    list.reduce(Int64(0)) { $0 + $1.interest }
}

private func describe(_ payment: InstallmentPayment) -> String {
    let amount = yen(payment.amount)
    let principal = yen(payment.principal)
    let interest = yen(payment.interest)
    return "\(amount)（元本 \(principal)・利息 \(interest)）"
}
