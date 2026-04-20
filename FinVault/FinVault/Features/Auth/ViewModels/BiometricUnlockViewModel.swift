//
//  BiometricUnlockViewModel.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class BiometricUnlockViewModel: ObservableObject {
    @Published private(set) var isAvailable: Bool = false
    @Published private(set) var isUnlocked: Bool = false
    @Published var errorMessage: String?

    private let authenticator: BiometricAuthenticating

    init(authenticator: BiometricAuthenticating) {
        self.authenticator = authenticator
        isAvailable = authenticator.isBiometricAvailable()
    }

    func unlock() async {
        do {
            let success = try await authenticator.authenticate(reason: "Unlock FinTrack Pro")
            isUnlocked = success
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
