import Foundation

protocol SIPsRepositorying: Sendable {
    func fetchAll() async throws -> [SIP]
    func fetchDetail(sipID: UUID) async throws -> SIP
    func updateStatus(_ status: SIP.Status, sipID: UUID) async throws -> SIP
}
