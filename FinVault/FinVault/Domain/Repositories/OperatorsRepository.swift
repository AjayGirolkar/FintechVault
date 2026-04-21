import Foundation

protocol OperatorsRepositorying: Sendable {
    func allOperators() async throws -> [MobileOperator]
    func detectOperator(for phone: String) async throws -> MobileOperator?
    func plans(for operatorID: UUID) async throws -> [RechargePlan]
}
