import Foundation

protocol MandatesRepositorying: Sendable {
    func fetchAll() async throws -> [AutopayMandate]
    func fetchDetail(id: UUID) async throws -> AutopayMandate?
    func create(_ request: NewMandateRequest) async throws -> AutopayMandate
    func revoke(id: UUID) async throws
}
