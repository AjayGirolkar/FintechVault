import SwiftUI

struct FinAuthRootView: View {
    private let factory: AuthViewModelFactory
    @State private var landingVM: FinAuthLandingViewModel
    @State private var loginVM: FinLoginViewModel
    @State private var signupVM: FinSignupViewModel
    @State private var showLogin = false
    @State private var showSignup = false

    @MainActor
    init(factory: AuthViewModelFactory) {
        self.factory = factory
        _landingVM = State(initialValue: factory.makeLanding())
        _loginVM = State(initialValue: factory.makeLogin())
        _signupVM = State(initialValue: factory.makeSignup())
    }

    var body: some View {
        NavigationStack {
            FinAuthLandingView(
                viewModel: landingVM,
                onLogin: { showLogin = true },
                onSignup: { showSignup = true }
            )
            .navigationDestination(isPresented: $showLogin) {
                FinLoginView(viewModel: loginVM, factory: factory)
            }
            .navigationDestination(isPresented: $showSignup) {
                FinSignupView(viewModel: signupVM, factory: factory)
            }
        }
    }
}
