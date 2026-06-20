# Case Study: Intent-Driven Architecture for the iOS 27 Siri

> The most important iOS 27 shift isn't Gemini-powered Siri — it's the architecture
> underneath it. SiriKit is on a deprecation path; **App Intents are now the contract
> between your app and the assistant.** The new Siri doesn't drive your *screens*, it
> invokes your *capabilities*. If an action isn't an App Intent, it doesn't exist to
> the assistant.

This case study shows how FinVault exposes its capabilities as App Intents — and why
its existing Clean Architecture made that a small change instead of a rewrite.

## 1. The thesis

For a decade we optimized around UI flows: `Screen → ViewModel → Service → API`,
navigation graphs, coordinators. AI-native operating systems care less about screens
and more about **callable capabilities**. The architectural question flips:

- Old: *How does the user navigate to this feature?*
- New: *Can an intelligent agent discover and execute this capability?*

Implications:
- Domain capabilities become explicit, typed intents.
- Business logic must live outside the UI layer.
- App Intents become the **public API** of the app.
- Foundation Models and Siri become **consumers** of that API.

## 2. Why FinVault was already ready

FinVault is layered: **Presentation → Domain ← Data**. The Domain layer already
models capabilities as standalone, Foundation-only **use cases**
(`LoadSpendingInsightsUseCase`, `SubmitTransferUseCase`, …) and value-type filters
(`TransactionQuery`). None of that logic lives in a ViewModel.

So an App Intent doesn't re-implement anything. It's a *thin adapter* that maps typed
parameters onto a use case the UI already calls. The intent is just a second caller.

```
            ┌─────────────── Domain capability ───────────────┐
SwiftUI VM ─┤  LoadSpendingInsightsUseCase / TransactionQuery  ├─ App Intent (Siri)
Claude tool ┘                                                   └─ Foundation Models
```

## 3. The killer detail: one capability, two AI consumers

`TransactionQuery` (a pure Domain filter) already powers **Claude tool-use** in
`Features/SmartSearch` — Claude fills its fields via a JSON tool schema, we run
`query.apply(to:)`, and hand rows back. `SearchTransactionsIntent` fills the *same*
`TransactionQuery` from typed App Intent `@Parameter`s and runs the *same* filter.

Two different AI runtimes — a cloud LLM doing tool-use, and on-device Siri / App
Intents — operate the app through **one** domain contract. That is intent-driven
architecture paying off: the capability is defined once, consumed many ways.

## 4. What we built

`FinVault/Intents/`

| File | Role |
|------|------|
| `IntentSupport.swift` | Dependency bridge + `AppEnum` mirrors of Domain enums + currency formatting |
| `SearchTransactionsIntent.swift` | Maps params → `TransactionQuery`, runs the existing filter, returns a spoken summary |
| `SpendingSummaryIntent.swift` | Calls `LoadSpendingInsightsUseCase` — same use case the Insights screen uses |
| `FinVaultShortcuts.swift` | `AppShortcutsProvider` — natural-language phrases for Siri/Spotlight discovery |

Both intents set `openAppWhenRun = false`: they run **headless**. The point is
operating the app intelligently *without a screen*.

## 5. The one genuinely new problem: the dependency bridge

App Intents are instantiated by the **system**, not by SwiftUI. They can run while
the UI isn't on screen, so they can't reach the `AppContainer` held in
`FinVaultApp`'s `@State`. `IntentDependencies` is the intent layer's own composition
root — a lazy, `@MainActor` container resolving the same Domain graph. One object
graph, two entry points (UI + intents).

This is the real architectural lesson: making an app "agent-operable" is less about
new APIs and more about ensuring **every capability is reachable without the UI
object graph**. Tightly UI-coupled logic simply can't be exposed.

## 6. Domain stays clean

Domain enums (`SpendCategory`, `Transaction.Direction`) stay Foundation-only per the
architecture rule. The intent layer adds thin `AppEnum` *mirrors* with matching raw
values, so the assistant gets a typed vocabulary while Domain imports nothing from
AppIntents. The dependency arrow still points inward.

## 7. Next steps (not yet built)

- `TransactionEntity: AppEntity` + `EntityQuery` so results are rich, tappable
  entities Siri can reference ("open that one"), not just a spoken string.
- A `SubmitTransferIntent` gated behind App Attest assertion + a confirmation
  (`requestConfirmation`) — a write capability, the harder and more valuable case.
- Spotlight donation (`IndexedEntity`) so transactions are searchable system-wide.
- Foundation Models: feed these same intents to an on-device model as tools.
- Build verification: compile on the iOS 17 simulator; the App Intents framework
  back-deploys, but Siri phrase behaviour is iOS 26/27.

## 8. The answer to the post's closing question

> *"If an LLM had to use your app tomorrow, what would be the first App Intent you'd
> expose?"*

For FinVault: **`SearchTransactionsIntent`** — because the capability was already a
pure value type (`TransactionQuery`) with zero UI coupling, so exposing it cost an
adapter, not a refactor. That's the dividend of designing around capabilities instead
of screens.
