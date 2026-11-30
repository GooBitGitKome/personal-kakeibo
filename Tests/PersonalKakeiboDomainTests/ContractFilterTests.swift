import XCTest
@testable import PersonalKakeiboDomain

final class ContractFilterTests: XCTestCase {
    private func contract(_ kind: ContractKind) -> FinanceContract {
        FinanceContract(name: kind.rawValue, kind: kind, categoryId: UUID(), expectedAmount: 1_000,
                        startDate: Date(), firstDueDate: Date())
    }

    func testEveryKindBelongsToExactlyOneSpecificFilter() {
        let specific = ContractFilter.allCases.filter { $0 != .all }
        for kind in ContractKind.allCases {
            XCTAssertEqual(specific.filter { $0.includes(kind) }.count, 1, kind.rawValue)
            XCTAssertTrue(ContractFilter.all.includes(kind), kind.rawValue)
        }
    }

    func testGroupsMatchTheContractList() {
        XCTAssertTrue(ContractFilter.installmentAndLoan.includes(.installment))
        XCTAssertTrue(ContractFilter.installmentAndLoan.includes(.loan))
        XCTAssertTrue(ContractFilter.insuranceAndOther.includes(.insurance))
        XCTAssertTrue(ContractFilter.insuranceAndOther.includes(.fixedCost))
        XCTAssertFalse(ContractFilter.subscription.includes(.fixedCost))
    }

    func testApplyKeepsOnlyTheSelectedKindsInOrder() {
        let all = ContractKind.allCases.map(contract)
        XCTAssertEqual(ContractFilter.all.apply(to: all), all)
        XCTAssertEqual(ContractFilter.installmentAndLoan.apply(to: all).map(\.kind), [.installment, .loan])
        XCTAssertEqual(ContractFilter.subscription.apply(to: all).map(\.kind), [.subscription])
        XCTAssertTrue(ContractFilter.subscription.apply(to: []).isEmpty)
    }
}
