//
//  AuthValidator.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

enum AuthValidationError: LocalizedError {
    case invalidEmail
    case invalidPhone
    case weakPassword
    case emptyName

    var errorDescription: String? {
        switch self {
        case .invalidEmail: return "Please enter a valid email address."
        case .invalidPhone: return "Please enter a valid phone number with country code."
        case .weakPassword: return "Password must be at least 8 characters."
        case .emptyName: return "Name is required."
        }
    }
}

enum AuthValidator {
    static func validateEmail(_ email: String) throws {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("@"), trimmed.contains(".") else {
            throw AuthValidationError.invalidEmail
        }
    }

    static func validatePassword(_ password: String) throws {
        guard password.count >= 8 else {
            throw AuthValidationError.weakPassword
        }
    }

    static func validateName(_ name: String) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AuthValidationError.emptyName
        }
    }
}
