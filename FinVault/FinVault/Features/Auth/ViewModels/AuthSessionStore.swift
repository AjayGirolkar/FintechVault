//
//  AuthSessionStore.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import Foundation

@MainActor
final class AuthSessionStore: ObservableObject {
    struct PendingSignup {
        let name: String
        let email: String
        let password: String
    }
    
    enum PendingOtpContext {
        case login(email: String, password: String, rememberMe: Bool)
        case signup(name: String, email: String, password: String)
        case reset(email: String)
    }
    
    @Published private(set) var currentUser: UserProfile?
    @Published var pendingEmailLink: String?
    @Published var pendingSignup: PendingSignup?
    @Published var pendingOtpContext: PendingOtpContext?
    
    func update(user: UserProfile?) {
        currentUser = user
    }
    
    func clearPendingOtpContext() {
        pendingOtpContext = nil
    }
}
