# FinVault

A reference iOS app demonstrating regulated-app patterns for fintech:
biometric auth, secure storage, device attestation, certificate-pinned
networking, and audit-grade architecture.

> Portfolio-grade demo. No real money, no real PII, no real backend — but
> every security-sensitive code path is genuinely wired.

## Requirements

- **iOS** 17+
- **Swift** 5.9+
- **Xcode** 15+
- Apple frameworks only (no third-party runtime dependencies)

## Getting started

```bash
open FinVault.xcodeproj
```

Select the `FinVault` scheme and run on an iOS 17+ simulator or device.

## Architecture

SwiftUI-first, MVVM + Coordinator, protocol-injected, fully testable.
Security-sensitive layers use real Apple APIs: `LocalAuthentication`,
Keychain, App Attest, CryptoKit, and a pinned `URLSession`.

## Project structure

```
FinVault/
├── FinVault.xcodeproj
├── FinVault/            # App target
├── FinVaultTests/       # Unit tests
└── FinVaultUITests/     # UI tests
```

## Testing

```bash
xcodebuild test \
  -project FinVault.xcodeproj \
  -scheme FinVault \
  -destination 'platform=iOS Simulator,name=iPhone 15'
```

## License

TBD.
