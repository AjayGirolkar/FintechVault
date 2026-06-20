# Phase 1 — Statement Import (India, Manual + Gmail)

Status: Spec / not built. Scope: **India-only, INR.** Goal: get real transactions into
FinVault **without** bank/aggregator integration, feeding the existing offline store.

## Why this shape
- iOS **cannot read SMS** (no API). The Android auto-expense trick is dead here.
- Account Aggregator (RBI) needs an FIU licence/partner — Phase 3+, not now.
- So Phase 1 = user-supplied data: **manual entry**, **file import (PDF/CSV)**, **Gmail e-statements**.
- All parsing on-device. Output is `Transaction` values → existing `SwiftDataTransactionsStore.upsert`.

## User stories
1. As a user I add a transaction by hand in <5s (amount, merchant, date, debit/credit, category).
2. I import a bank/card **PDF e-statement** (password-protected) and see parsed txns to confirm.
3. I import a **CSV/XLS** net-banking export.
4. I connect **Gmail (read-only)**; app finds bank e-statement emails, pulls PDF attachments, parses them.
5. Re-importing the same statement does **not** create duplicates.
6. Parsed txns get an auto **category**, editable before save.

## India realities (must handle)
- **PDF e-statements are password-protected.** Password scheme varies per bank (name+DOB, PAN,
  card last 4, customer ID). Prompt user; optionally remember per-bank in Keychain.
- **CSV columns vary** by bank: `Date, Narration, Chq/Ref No, Withdrawal, Deposit, Closing Balance`
  (HDFC/ICICI/SBI/Axis/Kotak differ). Need per-bank column maps + a generic fallback.
- **Date formats vary**: `dd/MM/yyyy`, `dd-MMM-yyyy`, `dd/MM/yy`. Try a format list.
- **UPI narration** carries merchant: `UPI/<vpa>/<name>/<bank>/<ref>` → extract clean merchant.
- **Gmail senders**: e.g. `estatement@hdfcbank.net`, `creditcards@icicibank.com`, SBI/Axis/Kotak equivalents.
  Search `from:(...) has:attachment filename:pdf newer_than:Nd`.
- Currency always `"INR"`.

## Architecture (maps to existing layers)

### Domain (`Domain/`)
- `Entities/StatementImport.swift`
  - `enum ImportSource: Sendable { case manual, file(URL), gmail(messageID: String) }`
  - `struct ParsedTransaction` → maps 1:1 to `Transaction` after user confirm.
  - `struct ImportResult { let parsed: [ParsedTransaction]; let skippedDuplicates: Int; let unparsedLines: Int }`
  - `enum BankFormat: String, Sendable { case hdfc, icici, sbi, axis, kotak, generic }`
- `Repositories/StatementImportRepositorying` (protocol): `func parse(_ source: ImportSource, password: String?) async throws -> ImportResult`
- `UseCases/ImportTransactionsUseCase.swift` — parse → dedup → categorize → `upsert`. Returns counts for UI.
- Reuse existing `VaultError` for failures (wrong password, unsupported format, no statements found).

### Data (`Data/`)
- `Parsing/StatementParsing.swift` (protocol) + impls:
  - `CSVStatementParser` (Foundation only).
  - `PDFStatementParser` (PDFKit; unlock with password, extract text, regex rows).
  - `BankFormatDetector` — sniff header/sender → `BankFormat`.
  - Optional `AIStatementFallbackParser` — only when deterministic parse yields low confidence; sends
    **text rows** (not raw PDF) to existing AI layer (Claude tool-use already wired for SmartSearch).
    **Consent-gated**, off by default. Strip account numbers before send.
- `Gmail/GmailAuth.swift` — OAuth 2.0 via **`ASWebAuthenticationSession`** (no Google SDK; respects no-3rd-party rule).
  Scope: **`gmail.readonly`** only. Tokens in Keychain via existing `SecureStoreActor`.
- `Gmail/GmailStatementSource.swift` — list messages by sender query, download PDF attachments to a temp file.
- `Repositories/LiveStatementImportRepository.swift` — wires detector + parsers + gmail.

### Features (`Features/Import/`, MVVM + Coordinator)
- `ImportCoordinator`, `ImportLandingView` (3 cards: Add manually / Import file / Connect Gmail).
- `ManualEntryView` + `ManualEntryViewModel`.
- `ImportReviewView` — confirm/edit parsed rows, fix categories, toggle which to keep, then Save.
- `GmailConnectView` — OAuth flow, statement list, pick → review.
- File import via `.fileImporter` (PDF/CSV/XLS).

### Dedup (critical — imports have no server id)
Generate a **deterministic id** so re-imports collapse:
`id = UUIDv5(namespace, "\(accountID)|\(date)|\(minorUnits)|\(normalizedMerchant)|\(direction)")`.
Existing `upsert` already overwrites by `id` → dedup is free once ids are stable.

### Categorization
1. Rule-based merchant→category dictionary (Swiggy→Food, IRCTC→Travel, UPI VPA hints).
2. AI fallback for unknowns (batched, consent-gated). Cache merchant→category locally to avoid re-asking.

## Security / privacy
- Gmail: **read-only** scope, token in Keychain. Production needs Google OAuth **restricted-scope verification**
  (sensitive scope, security review) before public release — start now, it takes weeks.
- PDF passwords: never logged; optional per-bank store in Keychain (user opt-in).
- Parsing on-device. AI fallback off by default, redacts account numbers, explicit consent.
- No raw statement/PDF persisted after parse (delete temp file).

## Milestones (chunked for token budget)
| # | Chunk | Files | Done-when |
|---|-------|-------|-----------|
| 1 | ✅ Domain types + UseCase + dedup id | `StatementImport.swift`, `StatementImportRepository.swift`, `ImportTransactionsUseCase.swift`, `UUIDv5.swift` | ✅ unit test: parse→upsert dedups |
| 2 | Manual entry flow | `Features/Import/Manual*` | add txn appears in list |
| 3 | CSV parser + file import + review screen | `CSVStatementParser`, `ImportReview*` | HDFC+ICICI CSV fixtures parse |
| 4 | PDF parser (PDFKit + password) | `PDFStatementParser` | password PDF fixture parses |
| 5 | Categorization (rules first) | `MerchantCategorizer` | top-20 merchants mapped |
| 6 | Gmail OAuth + fetch | `GmailAuth`, `GmailStatementSource` | sandbox: list+download attachment |
| 7 | AI fallback (consent-gated) | `AIStatementFallbackParser` | low-confidence rows recovered |

Do **one chunk per session**. Chunks 1–5 ship a useful app with zero Gmail dependency.

### Build log
- **Chunk 1 — done.** Shipped `ImportSource`/`BankFormat`/`ParsedTransaction`/`ImportResult`/`ImportSummary`
  (`Domain/Entities/StatementImport.swift`), `StatementImportRepositorying` + `ImportTransactionStoring`
  ports (`Domain/Repositories/StatementImportRepository.swift`), `ImportTransactionsUseCase`, and an
  RFC-4122 v5 UUID helper (`Domain/Utilities/UUIDv5.swift`). Dedup id = `UUIDv5(ns, "accountID|UTC-day|paise|normMerchant|direction")`.
  Reuses `Money.minorUnits` (MoneyMinor.swift) + `MerchantCategorizer` (Chunk 5 rules already exist).
  `SwiftDataTransactionsStore` conforms to `ImportTransactionStoring` (existingIDs + saveImported).
  Tests (Swift Testing) green: `ImportTransactionsUseCaseTests` (re-import skips all, store unchanged;
  in-batch dupe collapse; field-sensitive dedup id) + `UUIDv5Tests` (RFC vector `www.example.com`).
- **Next: Chunk 2 — Manual entry flow** (`Features/Import/Manual*`, MVVM+Coordinator). VM builds a
  `ParsedTransaction` (source `.manual`) → `ImportTransactionsUseCase.execute(.manual)`. Needs a tiny
  `manual` repo path returning `ImportResult(parsed:[one], 0, 0)`, or call the store port directly.

## Out of scope (Phase 1)
Live bank API / Account Aggregator, SMS, auto-sync, investments/MF, multi-currency, OCR of scanned/image PDFs.

## Testing (Swift Testing)
- Parser fixtures: redacted sample CSV/PDF per bank under `FinVaultTests/Fixtures/Statements/`.
- Dedup test: import same file twice → second import `skippedDuplicates == count`, store unchanged.
- Date/amount edge cases: `dd-MMM-yyyy`, negative/withdrawal columns, UPI narration merchant extraction.

## Key risks
- Bank PDF layouts change → keep parsers per-format + generic fallback + AI safety net.
- Google verification lead time → begin Gmail app registration early.
- Password UX friction → clear per-bank hints on the password prompt.
