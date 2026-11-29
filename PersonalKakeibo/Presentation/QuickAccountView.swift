import SwiftUI
import PersonalKakeiboDomain

/// Which account the installment registration is missing.
enum QuickAccountRole: String, Identifiable {
    case payer, liability

    var id: String { rawValue }

    /// Payers are cash or bank accounts; liabilities are cards or loans.
    var kinds: [AccountKind] { self == .payer ? [.bank, .cash] : [.creditCard, .loan] }
    var title: String { self == .payer ? "支払元を追加" : "未払口座を追加" }
}

/// Creates an account from a name and a kind only (balance 0, opening date today), so that a missing
/// account never stops a registration. The account can be edited later in Accounts.
struct QuickAccountView: View {
    let model: KakeiboViewModel
    let role: QuickAccountRole
    let onCreated: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var kind: AccountKind
    @State private var error: String?

    init(model: KakeiboViewModel, role: QuickAccountRole, onCreated: @escaping (UUID) -> Void) {
        self.model = model; self.role = role; self.onCreated = onCreated
        _kind = State(initialValue: role.kinds[0])
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("口座名", text: $name).accessibilityIdentifier("quickAccount.name")
                Picker("種類", selection: $kind) {
                    ForEach(role.kinds, id: \.self) { Text($0.label).tag($0) }
                }
                Text("残高は0円、開始日は今日で作ります。あとから口座・カード・振替で変更できます。")
                    .font(.caption).foregroundStyle(.secondary)
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(role.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("作成") { create() }
                        .disabled(trimmedName.isEmpty)
                        .accessibilityIdentifier("quickAccount.create")
                }
            }
        }
    }

    private func create() {
        let account = FinanceAccount(name: trimmedName, kind: kind, openingDate: Date(), openingBalance: 0)
        do {
            try model.saveAccount(account)
            onCreated(account.id)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
