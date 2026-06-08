# FinVault — Roadmap

> ⚠️ **ARCHIVED / STALE — do not treat as current state.** This describes an earlier
> pre-Supabase iteration (APIClient/Endpoint stack, "Live Repositories", a Razorpay payment
> integration) that no longer reflects the app. Current architecture and scope:
> [README.md](README.md) + [REQUIREMENTS.md](REQUIREMENTS.md); backend plan:
> [BACKEND_TODO.md](BACKEND_TODO.md); UI work: [UI_TODO.md](UI_TODO.md). Kept for history only.

## Completed

### Auth
- [x] Login flow (auth folder, new UI)

### Payment
- [x] Multi-method payment views
- [x] Razorpay integration

### Data Layer
- [x] Networking: `APIClient` + typed `Endpoint` protocol + `APIError`
- [x] `JSONMockLoader` — offline mock system using JSON fixtures
- [x] 7 typed Endpoint files (Accounts, Cards, Notifications, Payments, Portfolio, Profile, Transactions)
- [x] 15 Live Repository implementations (all domains covered)
- [x] 44 JSON fixture files — full mock data for all domains
- [x] Domain Entities: Codable conformance + API field alignment (11 entities updated)
- [x] `AppContainer` DI wired with all Live repos

---

## In Progress

- [ ] Document Data Layer (see Progress.md for task breakdown)

---

## Next Up

### Testing
- [ ] Unit tests for Live repositories (mock vs live parity)
- [ ] Mock repository tests using fixture JSON

### Real API Integration
- [ ] Swap `JSONMockLoader` for real `URLSession` calls in `APIClient`
- [ ] Environment config (dev/staging/prod base URLs)

### Error Handling
- [ ] Map `APIError` cases → user-facing error messages
- [ ] Global error banner / retry UI

### Features (pending)
- [ ] Portfolio screen — holdings breakdown, net worth chart
- [ ] Goals screen — create/edit/track goals
- [ ] SIP management screen
- [ ] Notifications center
- [ ] Statements download
- [ ] Support tickets screen
