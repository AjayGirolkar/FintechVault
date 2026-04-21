import Foundation

final class MockBeneficiariesRepository: BeneficiariesRepositorying {
    private var beneficiaries: [Beneficiary]

    init(beneficiaries: [Beneficiary] = MockBeneficiariesRepository.seed()) {
        self.beneficiaries = beneficiaries
    }

    static func seed() -> [Beneficiary] {
        [
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1") ?? UUID(), displayName: "Anita", vpa: "anita@upi", isFavourite: true),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2") ?? UUID(), displayName: "Rahul", vpa: "rahul@upi", isFavourite: true),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3") ?? UUID(), displayName: "Meera", vpa: "meera@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4") ?? UUID(), displayName: "Vikram", vpa: "vikram@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb5") ?? UUID(), displayName: "Neha", vpa: "neha@upi"),
            Beneficiary(id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb6") ?? UUID(), displayName: "Arjun", vpa: "arjun@upi")
        ]
    }

    func recentPayees(limit: Int) async throws -> [Beneficiary] {
        let sorted = beneficiaries.sorted { $0.isFavourite && !$1.isFavourite }
        return Array(sorted.prefix(limit))
    }

    func fetchAll() async throws -> [Beneficiary] {
        beneficiaries.sorted { $0.isFavourite && !$1.isFavourite }
    }

    func add(_ beneficiary: Beneficiary) async throws {
        beneficiaries.append(beneficiary)
    }

    func update(_ beneficiary: Beneficiary) async throws {
        guard let index = beneficiaries.firstIndex(where: { $0.id == beneficiary.id }) else { return }
        beneficiaries[index] = beneficiary
    }

    func remove(id: UUID) async throws {
        beneficiaries.removeAll { $0.id == id }
    }

    func setFavourite(id: UUID, isFavourite: Bool) async throws {
        guard let index = beneficiaries.firstIndex(where: { $0.id == id }) else { return }
        let existing = beneficiaries[index]
        beneficiaries[index] = Beneficiary(
            id: existing.id,
            displayName: existing.displayName,
            vpa: existing.vpa,
            isFavourite: isFavourite,
            bankName: existing.bankName,
            accountNumberSuffix: existing.accountNumberSuffix,
            ifsc: existing.ifsc
        )
    }
}
