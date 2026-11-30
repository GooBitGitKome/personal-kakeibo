import Foundation
import SwiftData
import XCTest
import PersonalKakeiboDomain

final class LastContractCategoryTests: XCTestCase {
    @MainActor private func makeModel(defaults: UserDefaults) throws -> KakeiboViewModel {
        let schema = Schema(versionedSchema: KakeiboSchema.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let store = Store(container: try ModelContainer(for: schema, migrationPlan: KakeiboMigrationPlan.self,
                                                        configurations: configuration))
        try store.seed()
        return KakeiboViewModel(store: store, preferences: DevicePreferences(defaults: defaults),
                                reminderService: FakeReminders())
    }

    @MainActor func testTheCategoryOfTheLastSavedContractIsRememberedAcrossLaunches() throws {
        let suite = "kakeibo.lastcategory.tests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let model = try makeModel(defaults: defaults)
        XCTAssertNil(model.preferences.lastContractCategory)
        let categories = model.categories.filter { $0.type == .expense }
        let chosen = try XCTUnwrap(categories.last)
        let contract = try QuickSubscription.makeContract(
            name: "Netflix", amount: 1_490, cycle: .monthly, nextDueDate: Date(), categoryId: chosen.id)
        try model.saveContract(contract)
        XCTAssertEqual(model.preferences.lastContractCategory, chosen.id)

        let relaunched = DevicePreferences(defaults: defaults)
        XCTAssertEqual(relaunched.lastContractCategory, chosen.id)
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: relaunched.lastContractCategory,
                                                         categories: model.categories), chosen.id)
    }

    @MainActor func testAnArchivedLastCategoryFallsBackToTheFirstExpenseCategory() throws {
        let suite = "kakeibo.lastcategory.archived." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let model = try makeModel(defaults: defaults)
        let expense = model.categories.filter { $0.type == .expense }.sorted { $0.sortOrder < $1.sortOrder }
        let last = try XCTUnwrap(expense.last)
        model.preferences.setLastContractCategory(last.id)
        var archived = last
        archived.isArchived = true
        let categories = model.categories.map { $0.id == last.id ? archived : $0 }
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: model.preferences.lastContractCategory,
                                                         categories: categories), expense.first?.id)
    }
}
