import XCTest
@testable import PersonalKakeiboDomain

final class QuickSubscriptionTests: XCTestCase {
    private let category = UUID()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 15) -> Date {
        Month.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testFourFieldsBecomeAnActiveFixedMonthlySubscription() throws {
        let due = date(2026, 12, 5)
        let contract = try QuickSubscription.makeContract(
            name: "  Netflix ", amount: 1_490, cycle: .monthly, nextDueDate: due, categoryId: category)
        XCTAssertEqual(contract.name, "Netflix")
        XCTAssertEqual(contract.kind, .subscription)
        XCTAssertEqual(contract.expectedAmount, 1_490)
        XCTAssertFalse(contract.isVariable)
        XCTAssertEqual(contract.interval, BillingInterval(count: 1, unit: .month))
        XCTAssertEqual(contract.firstDueDate, Month.calendar.startOfDay(for: due))
        XCTAssertEqual(contract.startDate, contract.firstDueDate)
        XCTAssertEqual(contract.status, .active)
        XCTAssertNil(contract.paymentAccountId)
        XCTAssertEqual(contract.categoryId, category)
    }

    func testYearlyCycleUsesAOneYearInterval() throws {
        let contract = try QuickSubscription.makeContract(
            name: "iCloud+", amount: 12_000, cycle: .yearly, nextDueDate: date(2027, 3, 1), categoryId: category)
        XCTAssertEqual(contract.interval, BillingInterval(count: 1, unit: .year))
        XCTAssertEqual(try contract.interval.monthlyEquivalent(contract.expectedAmount), 1_000)
    }

    func testRejectsAnAmountBelowOneYenAndABlankName() {
        for amount in [Int64(0), -1] {
            XCTAssertThrowsError(try QuickSubscription.makeContract(
                name: "X", amount: amount, cycle: .monthly, nextDueDate: Date(), categoryId: category))
        }
        XCTAssertThrowsError(try QuickSubscription.makeContract(
            name: "  \n", amount: 100, cycle: .monthly, nextDueDate: Date(), categoryId: category))
    }

    func testTheContractFromTheQuickFormPassesTheFinanceValidation() throws {
        let expense = Category(name: "娯楽費", type: .expense)
        let contract = try QuickSubscription.makeContract(
            name: "Spotify", amount: 980, cycle: .monthly, nextDueDate: date(2026, 12, 1), categoryId: expense.id)
        let state = FinanceState(contracts: [contract])
        XCTAssertNoThrow(try FinanceRules.validate(state, categories: [expense], transactions: []))
    }

    func testDefaultCategoryPrefersTheLastUsedOneThatIsStillUsable() {
        let food = Category(name: "食費", type: .expense, sortOrder: 0)
        let fun = Category(name: "娯楽費", type: .expense, sortOrder: 5)
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: fun.id, categories: [food, fun]), fun.id)
    }

    func testDefaultCategoryFallsBackToTheFirstUsableExpenseCategoryInUserOrder() {
        let late = Category(name: "A", type: .expense, sortOrder: 9)
        let first = Category(name: "Z", type: .expense, sortOrder: 1)
        let archived = Category(name: "古い", type: .expense, sortOrder: 0, isArchived: true)
        let income = Category(name: "給与", type: .income, sortOrder: 0)
        let all = [late, archived, income, first]
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: nil, categories: all), first.id)
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: archived.id, categories: all), first.id)
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: income.id, categories: all), first.id)
        XCTAssertEqual(QuickSubscription.defaultCategory(lastUsed: UUID(), categories: all), first.id)
        XCTAssertNil(QuickSubscription.defaultCategory(lastUsed: nil, categories: [income, archived]))
    }
}
