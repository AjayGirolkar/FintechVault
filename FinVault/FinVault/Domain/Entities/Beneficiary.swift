import Foundation

struct Beneficiary: Identifiable, Sendable, Equatable {
    let id: UUID
    let displayName: String
    let vpa: String?
}

