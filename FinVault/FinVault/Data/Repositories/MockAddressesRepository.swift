import Foundation

final class MockAddressesRepository: AddressesRepositorying {
    private var addresses: [Address]

    init(addresses: [Address] = MockAddressesRepository.seed()) {
        self.addresses = addresses
    }

    static func seed() -> [Address] {
        [
            Address(
                id: UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccc01") ?? UUID(),
                label: "Home",
                line1: "12A, MG Road",
                line2: "Indiranagar",
                city: "Bengaluru",
                state: "Karnataka",
                pincode: "560038",
                isPrimary: true
            ),
            Address(
                id: UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccc02") ?? UUID(),
                label: "Office",
                line1: "Brigade Tech Park, Tower C",
                line2: nil,
                city: "Bengaluru",
                state: "Karnataka",
                pincode: "560001",
                isPrimary: false
            )
        ]
    }

    func fetchAll() async throws -> [Address] {
        addresses.sorted { $0.isPrimary && !$1.isPrimary }
    }

    func upsert(_ address: Address) async throws {
        if let index = addresses.firstIndex(where: { $0.id == address.id }) {
            addresses[index] = address
        } else {
            addresses.append(address)
        }
    }

    func delete(id: UUID) async throws {
        addresses.removeAll { $0.id == id }
    }

    func setPrimary(id: UUID) async throws {
        for index in addresses.indices {
            addresses[index] = Address(
                id: addresses[index].id,
                label: addresses[index].label,
                line1: addresses[index].line1,
                line2: addresses[index].line2,
                city: addresses[index].city,
                state: addresses[index].state,
                pincode: addresses[index].pincode,
                isPrimary: addresses[index].id == id
            )
        }
    }
}
