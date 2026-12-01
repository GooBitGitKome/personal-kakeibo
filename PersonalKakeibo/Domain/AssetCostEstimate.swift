import Foundation

/// What an owned asset adds to the effective monthly cost: the price less the expected residual value, spread
/// over the useful months. The first and the last month can differ by a yen because the shares are exact.
public struct AssetCostEstimate: Equatable, Sendable {
    public let firstMonthly: Int64
    public let lastMonthly: Int64
    public let months: Int
}

extension FinanceRules {
    /// The same spreading as `effectiveMonth` uses for an asset (`allocatedYen`), so that the figure shown
    /// when registering matches what the effective household budget will show. Nil for values an asset
    /// cannot have: a residual above the price, or a useful life outside 1...1,200 months.
    public static func assetCostEstimate(price: Int64, residual: Int64, usefulMonths: Int) -> AssetCostEstimate? {
        guard price >= 0, residual >= 0, residual <= price, (1...1_200).contains(usefulMonths),
              let first = try? allocatedYen(price - residual, months: usefulMonths, index: 0),
              let last = try? allocatedYen(price - residual, months: usefulMonths, index: usefulMonths - 1)
        else { return nil }
        return AssetCostEstimate(firstMonthly: first, lastMonthly: last, months: usefulMonths)
    }
}
