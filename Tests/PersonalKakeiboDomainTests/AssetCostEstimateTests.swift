import XCTest
@testable import PersonalKakeiboDomain

final class AssetCostEstimateTests: XCTestCase {
    func testEvenSplitOverThreeYears() {
        XCTAssertEqual(FinanceRules.assetCostEstimate(price: 120_000, residual: 0, usefulMonths: 36),
                       AssetCostEstimate(firstMonthly: 3_333, lastMonthly: 3_333, months: 36))
    }

    func testResidualValueIsLeftOutOfTheSpread() {
        XCTAssertEqual(FinanceRules.assetCostEstimate(price: 120_000, residual: 12_000, usefulMonths: 36),
                       AssetCostEstimate(firstMonthly: 3_000, lastMonthly: 3_000, months: 36))
    }

    /// The remainder yen lands where `allocatedYen` puts it, so the estimate is the figure the effective
    /// household budget will show for the first and the last month.
    func testFirstAndLastMonthFollowTheExactShares() throws {
        let estimate = try XCTUnwrap(FinanceRules.assetCostEstimate(price: 10, residual: 0, usefulMonths: 4))
        XCTAssertEqual(estimate.firstMonthly, 3)
        XCTAssertEqual(estimate.lastMonthly, 2)
        XCTAssertEqual(estimate.firstMonthly, try FinanceRules.allocatedYen(10, months: 4, index: 0))
        XCTAssertEqual(estimate.lastMonthly, try FinanceRules.allocatedYen(10, months: 4, index: 3))
    }

    func testResidualEqualToThePriceCostsNothing() {
        XCTAssertEqual(FinanceRules.assetCostEstimate(price: 50_000, residual: 50_000, usefulMonths: 24),
                       AssetCostEstimate(firstMonthly: 0, lastMonthly: 0, months: 24))
    }

    func testOneMonthTakesTheWholeCost() {
        XCTAssertEqual(FinanceRules.assetCostEstimate(price: 5_000, residual: 0, usefulMonths: 1),
                       AssetCostEstimate(firstMonthly: 5_000, lastMonthly: 5_000, months: 1))
    }

    func testValuesAnAssetCannotHaveGiveNoEstimate() {
        XCTAssertNil(FinanceRules.assetCostEstimate(price: 100, residual: 101, usefulMonths: 12))
        XCTAssertNil(FinanceRules.assetCostEstimate(price: 100, residual: -1, usefulMonths: 12))
        XCTAssertNil(FinanceRules.assetCostEstimate(price: 100, residual: 0, usefulMonths: 0))
        XCTAssertNil(FinanceRules.assetCostEstimate(price: 100, residual: 0, usefulMonths: 1_201))
        XCTAssertNotNil(FinanceRules.assetCostEstimate(price: 100, residual: 0, usefulMonths: 1_200))
    }
}
