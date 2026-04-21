import Foundation

protocol LoadProfileUseCasing: Sendable {
    func execute() async throws -> ProfileSnapshot
}

struct ProfileSnapshot: Sendable {
    let profile: UserProfile
    let addresses: [Address]
    let beneficiaries: [Beneficiary]
    let paymentPreferences: PaymentPreferences
}

struct LoadProfileUseCase: LoadProfileUseCasing {
    let profileRepository: any UserProfileRepositorying
    let addressesRepository: any AddressesRepositorying
    let beneficiariesRepository: any BeneficiariesRepositorying

    func execute() async throws -> ProfileSnapshot {
        async let profile = profileRepository.fetchProfile()
        async let addresses = addressesRepository.fetchAll()
        async let beneficiaries = beneficiariesRepository.fetchAll()
        async let paymentPrefs = profileRepository.fetchPaymentPreferences()
        return try await ProfileSnapshot(
            profile: profile,
            addresses: addresses,
            beneficiaries: beneficiaries,
            paymentPreferences: paymentPrefs
        )
    }
}
