//
//  FinAuthRootView.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinAuthRootView: View {
    private let factory: AuthViewModelFactory
    @State private var showLogin = false
    @State private var showSignup = false

    init(factory: AuthViewModelFactory) {
        self.factory = factory
    }

    var body: some View {
        NavigationStack {
            FinAuthLandingView(
                viewModel: factory.makeLanding(),
                onLogin: { showLogin = true },
                onSignup: { showSignup = true }
            )
            .navigationDestination(isPresented: $showLogin) {
                FinLoginView(viewModel: factory.makeLogin())
            }
            .navigationDestination(isPresented: $showSignup) {
                FinSignupView(viewModel: factory.makeSignup())
            }
        }
    }
}
