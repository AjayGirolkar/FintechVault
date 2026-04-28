---
status: stable
last-updated: 2026-04-28
covers: 848a2ce
---

# Payment — Razorpay Integration

> **TL;DR** — FinVault's payment feature supports 6 methods (Card, UPI, Net Banking, Wallet, Bank Transfer, Bill Payment) via Razorpay SDK. `PaymentViewModel` drives the state machine; `RazorpayManager.shared` owns the SDK singleton. Key is read from `Info.plist` → `RAZORPAY_KEY_ID` (sourced from `Secrets.xcconfig`). In dev mode (key absent or backend offline), server-side signature verification is skipped — a P0 gap. Customer email/phone are hardcoded; saved cards are hardcoded in-memory.

## Payment methods

```
PaymentMethodType (enum)
├── card
├── upi
├── netBanking
├── wallet
├── bankTransfer
└── billPayment
```

Each method has its own View in `Features/Payment/Views/`:

| View | Method |
|---|---|
| `CardPaymentView` | Credit / debit card entry or saved-card picker |
| `UPIPaymentView` | UPI ID entry or UPI app picker |
| `NetBankingPaymentView` | Bank picker (10 major Indian banks) |
| `WalletPaymentView` | Wallet picker (Paytm, PhonePe, Amazon Pay, Mobikwik, Freecharge) |
| `BankTransferPaymentView` | Account number, IFSC, beneficiary name |
| `BillerPickerView` / `FinPaymentView` | Bill category → biller → customer ID |

All views are composed inside `PaymentTabView` which hosts a `PaymentViewModel`.

## `PaymentViewModel` state machine

`@Observable @MainActor final class PaymentViewModel`

Key state:

| Property | Role |
|---|---|
| `selectedPaymentMethod` | Active method tab |
| `isProcessing` | Shows loading indicator during `processPayment()` |
| `paymentStatus` | `.processing` / `.succeeded` / `.failed` |
| `showSuccessScreen` | Triggers `PaymentSuccessView1` |
| `currentReceipt: PaymentReceipt?` | Receipt handed to success screen |

`processPayment()` flow:
1. `paymentService.createOrder(amount:currency:receipt:)` → `PaymentOrder`
2. `paymentService.processPayment(order:paymentMethod:paymentDetails:)` → `PaymentResult`
3. If `result.isSuccess` and signature present and backend enabled → `paymentService.verifyPayment(...)`.
4. If backend disabled (dev mode) → trust Razorpay callback directly, skip server verify.
5. Build `PaymentReceipt` → set `showSuccessScreen = true`.

## `RazorpayManager` — SDK singleton

```swift
@MainActor class RazorpayManager: NSObject
static let shared = RazorpayManager()
```

- Initializes `RazorpayCheckout` with `RAZORPAY_KEY_ID` from `Info.plist`.
- Exposes `processPayment(order:paymentDetails:completion:)`.
- Key guard: `!keyId.isEmpty && !keyId.contains("YOUR_KEY_HERE")`.
- Delegate callbacks: `onPaymentSuccess(_:andData:)` → passes `RazorpayPaymentResult` to completion; `onPaymentError(_:description:andData:)` → passes `RazorpayError`.
- `order_id` is omitted from Razorpay options when it starts with `"order_test_"` (dev fake order).

## `PaymentConfiguration`

| Property | Value / Source |
|---|---|
| `Razorpay.keyId` | `Bundle.main.object(forInfoDictionaryKey: "RAZORPAY_KEY_ID") ?? ""` |
| `Razorpay.isEnabled` | `!keyId.isEmpty && !keyId.contains("YOUR_KEY_HERE")` |
| `Backend.baseURL` | `ProcessInfo.processInfo.environment["BACKEND_URL"]` → defaults to `http://localhost:3000` (debug) |
| `Backend.isEnabled` | `!baseURL.contains("your-api.com") && !baseURL.contains("localhost")` |
| `isTestMode` | `true` if Razorpay or Backend not enabled (DEBUG only) |
| `defaultCurrency` | `"INR"` |
| `minimumAmount` | `1.0` |
| `maximumAmount` | `100000.0` |

## `PaymentGatewayProtocol`

```swift
protocol PaymentGatewayProtocol {
    func createOrder(amount:currency:receipt:) async throws -> PaymentOrder
    func processPayment(order:paymentMethod:paymentDetails:) async throws -> PaymentResult
    func verifyPayment(orderId:paymentId:signature:) async throws -> Bool
}
```

`RazorpayService` is the concrete impl. `PaymentViewModel.init` defaults `paymentService: PaymentGatewayProtocol = RazorpayService()` — injects mock is possible but not done in tests today.

## Gaps

### 1. Server-side signature verification skipped in dev mode (P0)

When `PaymentConfiguration.Backend.isEnabled` is `false` (localhost or placeholder URL), `processPayment()` accepts payment success from Razorpay callback without verifying the HMAC signature server-side. This is intentional for dev but the condition must be unreachable in production builds.

**Fix:** In Release builds, make `Backend.isEnabled = true` unconditional (fail-closed). Add an assertion or build-time check.

### 2. Customer email/phone hardcoded (P1)

`preparePaymentDetails()` always sets:
```swift
details.customerEmail = "ajaygirolkar@gmail.com"
details.customerPhone = "+919876543210"
```
These must be pulled from a real `UserProfile` entity before production.

### 3. Saved cards are hardcoded in-memory (P1)

`loadSavedCards()` returns two fixture cards (HDFC `4242`, ICICI `5678`). No Keychain / server persistence.

### 4. `payment` Logger not in shared extension (P2)

Both `RazorpayManager` and `PaymentViewModel` create `Logger(subsystem: "com.ajaygirolkar.fintechvault", category: "payment")` inline. See [10-Observability/01-oslog-subsystems.md](../10-Observability/01-oslog-subsystems.md).

### 5. Razorpay key guard is weak (P1)

`"YOUR_KEY_HERE"` string guard is fragile. A misconfigured but non-empty key (e.g., a typo) would pass the guard and initialize with a bad key, causing all payments to fail at runtime with no early warning.

## TODO

- [ ] Make server-side signature verification mandatory in Release builds; remove dev-mode bypass.
- [ ] Pull `customerEmail` and `customerPhone` from `UserProfileRepositorying.fetchCurrentProfile()`.
- [ ] Implement saved-card persistence via Keychain (token-only storage — do not store full PAN).
- [ ] Add `static let payment` to `Logger+Subsystems.swift`.
- [ ] Add `PaymentViewModelTests` injecting a `MockPaymentGateway` for success, failure, and verification-fail paths.
- [ ] Validate `RAZORPAY_KEY_ID` format on startup; log warning if malformed.

## See also

- [05-Domain-Layer/03-use-cases.md](../05-Domain-Layer/03-use-cases.md) — `PayViaUPIUseCase`, `PayBillUseCase`.
- [07-Security/03-app-attest.md](../07-Security/03-app-attest.md) — Attest assertion gating for payment use cases.
- [10-Observability/01-oslog-subsystems.md](../10-Observability/01-oslog-subsystems.md) — Payment logger gap.
