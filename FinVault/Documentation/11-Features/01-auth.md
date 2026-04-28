---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Auth Feature

> **TL;DR** — FinVault's auth flow supports email/password sign-in and signup, forgot-password, phone OTP, email-link OTP, and Google + Apple social sign-in. All auth services (`SignInUseCasing`, `SocialAuthServicing`, etc.) are wired to **mock implementations** in `AppContainer`. Firebase and Google Sign-In SDKs are present in the project but not connected to any real service impl. `AuthViewModelFactory` creates all ViewModels from `AppContainer`, providing clean mock-to-real swap path.

## Domain types

Defined in `Features/Auth/Supporting/AuthDomain.swift`:

| Type | Role |
|---|---|
| `AuthUser` | `Sendable, Equatable, Codable` — `id: UUID, name: String, email: String` |
| `AuthTokens` | `Sendable` — `accessToken`, `refreshToken` (both plain `String`) |
| `SignInUseCasing` | `execute(email:password:) async throws -> (AuthUser, AuthTokens)` |
| `SignUpUseCasing` | `execute(name:email:password:) async throws -> (AuthUser, AuthTokens)` |
| `ResetPasswordUseCasing` | `execute(email:) async throws` |
| `SocialAuthServicing` | `signInWithGoogle()`, `signInWithApple()` both `async throws -> AuthUser` |
| `PhoneAuthServicing` | `sendCode(to:) -> String` (verificationID), `verify(verificationID:code:) -> AuthUser` |
| `EmailLinkAuthServicing` | `sendLink(to:)`, `isSignInLink(_:) -> Bool` |
| `TokenProviding` | `store(accessToken:refreshToken:)`, `clearTokens()` |
| `AuthUserStoreing` | `save(user:)`, `loadCurrentUser() -> AuthUser?`, `clearCurrentUser()` |

## Session state — `AuthSessionStore`

```swift
@Observable final class AuthSessionStore
```

- `currentUser: AuthUser?` — who is logged in right now.
- `pendingEmailLink: String?` — deep-link URL received for email-link auth.
- `pendingSignup: PendingSignup?` — email/password captured before OTP step.
- `pendingOtpContext: PendingOtpContext?` — discriminated union `{ .login, .signup, .reset }` telling `FinOtpVerifyViewModel` what to do after code entry.

`update(user:)` logs the email with `.private` label via `Logger.app`.

## ViewModel factory

`AuthViewModelFactory` (`@MainActor struct`) receives `AppContainer` + `onAuthenticated: () -> Void` and exposes six factory methods:

| Method | ViewModel produced |
|---|---|
| `makeLanding()` | `FinAuthLandingViewModel` |
| `makeLogin()` | `FinLoginViewModel` |
| `makeSignup()` | `FinSignupViewModel` |
| `makeForgotPassword()` | `FinForgotPasswordViewModel` |
| `makeOtpRequest(context:)` | `FinOtpRequestViewModel` — `pendingContext` set before return |
| `makeOtpVerify()` | `FinOtpVerifyViewModel` — knows all upstream services |

All ViewModels receive their dependencies from `AppContainer`. No ViewModel constructs its own services.

## View hierarchy

```
FinAuthRootView
├── FinAuthLandingView          ← entry point (Google / Apple / Email buttons)
│   └── FinAuthLandingViewModel
├── FinLoginView
│   └── FinLoginViewModel
├── FinSignupView
│   └── FinSignupViewModel
├── FinForgotPasswordView
│   └── FinForgotPasswordViewModel
├── FinOtpRequestView           ← send OTP (phone or email link)
│   └── FinOtpRequestViewModel
└── FinVerifyOtpView            ← enter code
    └── FinOtpVerifyViewModel
```

`BiometricUnlockView` + `BiometricUnlockViewModel` are in `Features/Auth/` but are separate from the auth flow — they gate re-entry to an already-authenticated session (see [Unlock feature](./05-other-features.md)).

## Validator — `AuthValidator`

`Features/Auth/Supporting/AuthValidator.swift` — synchronous validation helpers used by ViewModels:
- Email format check.
- Password length / complexity.
- OTP code format.

## Mock implementations (all active in production build today)

All wired via `AppContainer`:

| Mock | Real counterpart | Behavior |
|---|---|---|
| `MockSignInUseCase` | Firebase email/password | 400ms sleep → fixed `AuthUser("Ajay Girolkar")` |
| `MockSignUpUseCase` | Firebase create user | 400ms sleep → `AuthUser(name: name)` |
| `MockResetPasswordUseCase` | Firebase password reset | 300ms sleep → success |
| `MockSocialAuthService` | Firebase Google + Apple | 400ms sleep → fixed `AuthUser` |
| `MockPhoneAuthService` | Firebase phone auth | 300ms sleep → `"mock-verification-id"` |
| `MockEmailLinkAuthService` | Firebase dynamic links | `sendLink` is no-op; `isSignInLink` returns `false` |
| `MockTokenProvider` | Keychain token store | `store` and `clearTokens` are no-ops |
| `MockAuthUserStore` | Keychain/backend user store | Reads/writes `UserDefaults.standard` under key `"fintechvault.authUser"` |

## Gaps

### 1. No real auth service implementations

Firebase SDK (GoogleSignIn, FirebaseAuth) is linked but no concrete `SignInUseCasing` implementation exists. The app uses mocks in production builds — all logins succeed with a hardcoded user.

### 2. `MockAuthUserStore` uses `UserDefaults`, not Keychain

`AuthUser` is `Codable` and stored as raw JSON in `UserDefaults`. This is unencrypted and accessible to other apps on jailbroken devices. Token storage should use `KeychainService`.

### 3. `MockTokenProvider` is a no-op

`store(accessToken:refreshToken:)` does nothing. Access tokens are never persisted or passed to API calls. This means any future real API call has no auth header.

### 4. `AuthTokens` tokens are plain `String`

No expiry, no refresh-token rotation logic. The token model needs an `expiresAt: Date` and a `TokenRefresher` use case before any real backend call.

## TODO

- [ ] Implement `FirebaseSignInUseCase`, `FirebaseSignUpUseCase`, `FirebaseSocialAuthService` behind `SignInUseCasing` / `SocialAuthServicing` protocols; wire via `AppContainer` launch-arg switch.
- [ ] `MockAuthUserStore` → replace `UserDefaults` with `KeychainService` (protect with `.whenUnlockedThisDeviceOnly`).
- [ ] `MockTokenProvider` → implement with `KeychainService`; set access token in `URLSession` auth header.
- [ ] Add `expiresAt: Date` to `AuthTokens`; add `RefreshTokenUseCase`.
- [ ] Add unit tests: `FinLoginViewModel` with `MockSignInUseCase` (success + throw paths), `FinOtpVerifyViewModel` happy + wrong-code paths.

## See also

- [01-Architecture/03-dependency-injection.md](../01-Architecture/03-dependency-injection.md) — `AppContainer` wiring.
- [11-Features/05-other-features.md](./05-other-features.md) — Unlock / BiometricUnlock flow.
- [07-Security/02-biometrics.md](../07-Security/02-biometrics.md) — LAContext gating.
