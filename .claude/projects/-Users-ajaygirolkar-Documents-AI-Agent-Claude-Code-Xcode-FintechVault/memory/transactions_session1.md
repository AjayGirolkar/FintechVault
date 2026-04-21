---
name: Transactions Tab Session 1 Progress
description: What was completed and what remains for the Transactions Tab (Pay tab) implementation
type: project
---

## Completed in Session 1 (2026-04-21)

### Domain Layer
- **`PaymentsEntities.swift`** — UPIPrefill, PaymentIntent, PaymentReceipt, Biller (+Category enum with 13 types), BillFetchResult, MobileOperator, RechargePlan, TrainStation, TrainClass, TrainOption, TrainPassenger, Airport, FlightSearchQuery, FlightOption, FlightPassenger, TravelBooking
- **`VaultError.swift`** — Added PaymentFailure, BillFailure, RechargeFailure, TravelFailure nested enums
- **`AuditEvent.Kind`** — Added: qrScanned, upiPayment, collectRequest, billPayment, rechargePurchase, travelBooking, beneficiaryAdd
- **`Money.swift`** — Added `Comparable` conformance (`<` operator)

### Repository Protocols
- `PaymentsRepository.swift` — history, saveReceipt, resolveVPA, payViaUPI, requestMoney, payBill, recharge + PaymentsFilter
- `OperatorsRepository.swift` — allOperators, detectOperator, plans
- `TrainsRepository.swift` — stations(matching:), search(query:)
- `FlightsRepository.swift` — airports(matching:), search(query:)
- `BookingsRepository.swift` — bookTrain, bookFlight, allBookings
- **`BillersRepository.swift`** — extended with billers(in:), fetchBill(billerID:consumerNumber:)

### Use Cases
- ScanQRUseCase, PayViaUPIUseCase, RequestMoneyUseCase
- FetchBillUseCase, PayBillUseCase
- RechargeUseCase
- SearchTrainsUseCase, BookTrainUseCase
- SearchFlightsUseCase, BookFlightUseCase
- LoadTransactionHistoryUseCase

### Data Layer
- `MockPaymentsRepository.swift` — actor, 6 seeded receipts, full impl
- `MockOperatorsRepository.swift` — 4 operators (Jio/Airtel/Vi/BSNL) + 13 plans with prefix detection
- `MockTrainsRepository.swift` — 10 stations, 3 train results with class availability
- `MockFlightsRepository.swift` — 10 airports, 3 flight results
- `MockBookingsRepository.swift` — actor, PNR/booking-ref generation
- `MockBillersRepository.swift` — extended with 13 billers across categories

### DI/Wiring
- `AppContainer.swift` — 5 new lazy repos + 11 new usecase factory methods

### Presentation Layer
- `TransactionsRoute.swift` — full TransactionsRoute + TransactionsSheet enums
- `TransactionsTabCoordinator.swift` — full coordinator with all navigation methods
- `TransactionsTabViewModel.swift` — State enum, loads history + payees + savedBills
- `TransactionsRootView.swift` — Hero row (Scan/UPI/Bank/Contact), Category grid (Bills/Recharge/Travel/Request), Recent payees row, Recent transactions section
- `TransactionsTabView.swift` — NavigationStack + route-based destinationView + sheetView
- `TransactionsSubScreenStubs.swift` — Full functional stubs for ALL 21 sub-screens

**BUILD STATUS: ✅ BUILD SUCCEEDED**

---

## Remaining Work (Session 2+)

### High Priority (P0 — MVP screens to enhance from stubs to full UI)
1. **QR Scanner** — Replace stub with real AVFoundation camera preview (MetadataOutput pipeline)
   - Torch toggle button
   - Animated reticle overlay
   - Real QR code scanning → parse via ScanQRUseCase
   - Permission flow (already stubbed, enhance UX)
   
2. **Send Money UPI** (stub exists, already functional — polish only)
   - Add success screen with checkmark animation + haptic
   - Add "Attestation degraded" non-blocking banner

3. **Transaction History** — Enhance grouping, add filter sheet
   - Date range picker sheet
   - Kind filter chips
   - Account filter

4. **Transaction Detail** — Enhance with share sheet + "raise issue" mock

5. **Bills Home** — Nice grid layout with icons per category (already functional)
   
6. **Recharge Plans** — Already functional via stubs

7. **Travel** — Train + Flight flows already functional via stubs

8. **Booking Confirmation** — Enhance with share sheet (native share for PNR/booking ref)

9. **Payment Success screen** — Common success view with checkmark + haptic + auto-dismiss

### Medium Priority (UX polish)
- Hide-amounts masking across all review + history screens (tie into `UserPreferences.hideAmounts`)
- Screen recording sensitivity (`accessibilitySensitive`) on review screens
- Accessibility labels/VoiceOver improvements
- Post-payment haptics

### Low Priority
- QRScannerView: replace placeholder with actual `AVCaptureSession` + `MetadataOutput`
- "Save payee" flow after first UPI send (`beneficiaryAdd` audit event)

---

## Key Files to Know for Next Session

| What | File |
|---|---|
| All sub-screen VMs + Views | `Features/TransactionsTab/TransactionsSubScreenStubs.swift` |
| Root tab hero + categories | `Features/TransactionsTab/TransactionsRootView.swift` |
| NavigationStack router | `Features/TransactionsTab/TransactionsTabView.swift` |
| Coordinator (all push/sheet actions) | `Features/TransactionsTab/TransactionsTabCoordinator.swift` |
| Route enums | `Features/TransactionsTab/TransactionsRoute.swift` |
| All new domain types | `Domain/Entities/PaymentsEntities.swift` |
| Mock data | `Data/Repositories/MockPaymentsRepository.swift` etc. |
| DI container | `DI/AppContainer.swift` |

**Why:** To continue work, open `TransactionsSubScreenStubs.swift` and replace stubs with real views one-by-one.
