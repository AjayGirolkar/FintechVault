import Foundation

struct MockBeneficiariesRepository: BeneficiariesRepositorying {
    func recentPayees(limit: Int) async throws -> [Beneficiary] {
        let all: [Beneficiary] = [
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1") ?? UUID(), displayName: "Anita", vpa: "anita@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2") ?? UUID(), displayName: "Rahul", vpa: "rahul@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3") ?? UUID(), displayName: "Meera", vpa: "meera@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4") ?? UUID(), displayName: "Vikram", vpa: "vikram@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb5") ?? UUID(), displayName: "Neha", vpa: "neha@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb6") ?? UUID(), displayName: "Arjun", vpa: "arjun@upi")
        ]
        return Array(all.prefix(limit))
    }
}

