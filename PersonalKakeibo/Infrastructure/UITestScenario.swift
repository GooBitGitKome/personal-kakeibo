import Foundation
import SwiftData
import PersonalKakeiboDomain
import PersonalKakeiboApplication

/// Initial states for UI tests, selected by the launch argument `-uiTestScenario <name>`.
///
/// The argument is read from `UserDefaults` like the existing `-hasCompletedWelcome`. A scenario
/// runs on an in-memory store and its own `UserDefaults` suite, so nothing from the device, the
/// shared store or a previous test is visible. Dates are built from `now`, never from fixed days.
enum UITestScenario: String, CaseIterable {
    case empty, accountsOnly, withContracts

    static let argumentKey = "uiTestScenario"
    static let suiteName = "com.example.PersonalKakeibo.uitest"

    enum Failure: LocalizedError {
        case unknown(String), defaultsUnavailable
        var errorDescription: String? {
            switch self {
            case .defaultsUnavailable: "UIテスト用の設定領域を開けません。"
            case .unknown(let name):
                "UIテストのシナリオ「\(name)」は存在しません。使えるのは "
                    + UITestScenario.allCases.map(\.rawValue).joined(separator: "、") + " です。"
            }
        }
    }

    /// The requested scenario name, or nil for a normal launch.
    static func requestedName(_ defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: argumentKey)
    }

    /// Preferences that start empty. Only the welcome flag is carried over from `launch`, so that
    /// `-hasCompletedWelcome YES` keeps working with a scenario.
    static func isolatedDefaults(launch: UserDefaults = .standard) throws -> UserDefaults {
        guard let defaults = UserDefaults(suiteName: suiteName) else { throw Failure.defaultsUnavailable }
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(launch.bool(forKey: "hasCompletedWelcome"), forKey: "hasCompletedWelcome")
        return defaults
    }

    /// Builds the in-memory store for `name`; throws `Failure.unknown` for an unknown name.
    @MainActor static func makeStore(named name: String, now: Date = Date()) throws -> Store {
        guard let scenario = UITestScenario(rawValue: name) else { throw Failure.unknown(name) }
        let schema = Schema(versionedSchema: KakeiboSchema.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true,
                                               cloudKitDatabase: .none)
        let store = Store(container: try ModelContainer(for: schema, migrationPlan: KakeiboMigrationPlan.self,
                                                        configurations: configuration))
        try store.seed()
        try scenario.populate(store, now: now)
        return store
    }

    @MainActor private func populate(_ store: Store, now: Date) throws {
        switch self {
        case .empty: return
        case .accountsOnly: _ = try accounts(store, now: now)
        case .withContracts: try withContracts(store, now: now)
        }
    }

    private struct Accounts { let cash, bank, card: FinanceAccount }

    private static func months(_ count: Int, from date: Date) -> Date {
        Month.calendar.date(byAdding: .month, value: count, to: date) ?? date
    }

    @MainActor private func accounts(_ store: Store, now: Date) throws -> Accounts {
        let opening = Self.months(-2, from: now)
        let accounts = Accounts(
            cash: FinanceAccount(name: "シナリオ現金", kind: .cash, openingDate: opening, openingBalance: 0),
            bank: FinanceAccount(name: "シナリオ銀行", kind: .bank, openingDate: opening, openingBalance: 300_000),
            card: FinanceAccount(name: "シナリオカード", kind: .creditCard, openingDate: opening, openingBalance: 0))
        let useCases = FinanceUseCases(repository: store)
        // `accountsOnly` has a payer and a liability account; the cash account is added for contracts.
        try useCases.saveAccount(accounts.bank)
        try useCases.saveAccount(accounts.card)
        if self == .withContracts { try useCases.saveAccount(accounts.cash) }
        return accounts
    }

    @MainActor private func withContracts(_ store: Store, now: Date) throws {
        let accounts = try accounts(store, now: now)
        guard let category = try store.categories(type: .expense).first else { throw FinanceError.invalid }
        let today = Month.calendar.startOfDay(for: now)
        let useCases = FinanceUseCases(repository: store)
        try useCases.saveContract(FinanceContract(
            name: "シナリオ配信サービス", kind: .subscription, categoryId: category.id,
            expectedAmount: 1_490, startDate: today, firstDueDate: today))
        try useCases.registerInstallment(FinanceUseCases.InstallmentInput(
            name: "シナリオ分割払い", categoryId: category.id, principal: 120_000, totalPayment: 120_000,
            cycles: 12, purchaseDate: Self.months(-1, from: today), firstDueDate: today,
            paymentAccountId: accounts.bank.id, liabilityAccountId: accounts.card.id))
        try useCases.ensurePayments(through: Self.months(3, from: today))
        try SettingsUseCases(categories: store, budgets: store)
            .setBudget(month: Month(date: now), amountText: "100000")
    }
}
