# FinAI — Multi-Session Progress Tracker

## Session 1 — AIKit Core + ClaudeProvider ✅

- [x] `AIKit/Core/AIMessage.swift` — Message model (role, content, timestamp)
- [x] `AIKit/Core/AIProvider.swift` — Protocol: send(), stream(), reset()
- [x] `AIKit/Core/AIConversation.swift` — History manager with maxMessages trim
- [x] `AIKit/Core/AIError.swift` — Provider-agnostic errors
- [x] `AIKit/Providers/ClaudeProvider.swift` — Anthropic SSE streaming actor
- [x] `AIKit/Providers/OpenAIProvider.swift` — Stub (implement later)
- [x] `AIKit/Providers/LocalProvider.swift` — Stub for Phase 4 on-device model
- [x] `AIKit/Context/AIContextProviding.swift` — Domain context protocol
- [x] `Domain/Errors/VaultError.swift` — Added `ai(AIFailure)` case

**Key learnings from Session 1:**
- `actor` keyword = thread-safe class; all methods auto-isolated to serial executor
- `AsyncThrowingStream` = push-based async sequence, perfect for SSE streaming
- `URLSession.bytes(for:).lines` = iterate SSE response line by line without buffering
- Protocol + actor pattern: `protocol AIProviding: Sendable` lets you swap providers in AppContainer without changing callsites

---

## Session 2 — FinAI Wiring ✅

- [x] `Features/WealthTab/FinAI/FinAIContext.swift`
  - Implements `AIContextProviding`
  - Builds system prompt with netWorth, allocations, SIPs, goals
  - 4 finance-specific quickAction chips

- [x] `Features/WealthTab/FinAI/FinAIViewModel.swift`
  - `@Observable @MainActor`
  - send(text:), sendQuickAction(_:), retry(), reset()
  - Cancels in-flight stream on new message

- [x] `Features/WealthTab/FinAI/FinAIView.swift`
  - Inline working chat UI (bubbles, chips, streaming, error+retry)
  - Will be refactored in Session 3 to delegate to `AIChatView`

- [x] `WealthCoordinator.swift` — `case finAI` added, factory + sheet handler wired
- [x] `DI/AppContainer.swift` — `lazy var aiProvider` reads key from Bundle (xcconfig)
- [x] `WealthRootView.swift` — sparkles toolbar button (visible only when .loaded)
- [x] `Secrets.Debug.xcconfig` — `INFOPLIST_KEY_CLAUDE_API_KEY` wired

**Key learnings from Session 2:**
- `@Observable` viewmodel + `@Bindable` in view = no boilerplate ObservableObject wrappers
- `Task { await provider.reset() }` inside `@MainActor` func is safe — actor hop handled by Swift runtime
- xcconfig `INFOPLIST_KEY_*` + `Bundle.main.object(forInfoDictionaryKey:)` = secure key injection without hardcoding
- `streamTask?.cancel()` before `Task { }` prevents two concurrent SSE streams on rapid user sends

---

## Session 3 — AI Chat UI

- [ ] `AIKit/UI/AIChatView.swift`
  - ScrollViewReader for auto-scroll
  - Streaming message renders incrementally
  - Typing indicator while waiting for first chunk
  - Keyboard avoidance

- [ ] `AIKit/UI/AIMessageBubble.swift`
  - User: trailing, accent fill
  - Assistant: leading, dark card
  - AttributedString for markdown (bold, lists)

- [ ] `AIKit/UI/AITypingIndicator.swift`
  - 3-dot staggered bounce animation

- [ ] `AIKit/UI/AISuggestionChips.swift`
  - Horizontal ScrollView chips
  - Hidden after first user message

- [ ] `AIKit/UI/AIInputBar.swift`
  - TextField + send Button
  - Disabled while streaming

---

## Session 4 — Polish + Persistence

- [ ] Persist conversation history to disk (JSONEncoder → FileManager)
- [ ] Error retry button in chat UI
- [ ] API key entry UI in Settings
- [ ] Haptic feedback on send + receive
- [ ] Copy message on long press

---

## Session 5 (Future) — Local On-Device Model

- [ ] Implement `LocalProvider` using MLX Swift or CoreML
- [ ] Model: phi-3-mini 4K instruct (quantized ~2GB)
- [ ] Toggle in Settings: Cloud AI vs Local AI
- [ ] Benchmark latency: first token, tokens/sec

---

## Architecture Quick Reference

```
AIKit/                     ← Copy to any iOS app
  Core/AIProvider.swift    ← Protocol (swap providers here)
  Core/AIMessage.swift     ← Message model
  Core/AIConversation.swift ← History
  Core/AIError.swift       ← Errors
  Providers/Claude*        ← Anthropic implementation
  Providers/OpenAI*        ← OpenAI stub
  Providers/Local*         ← On-device stub
  Context/AIContextProviding ← Domain context protocol
  UI/                      ← Reusable chat UI (Session 3)

Features/WealthTab/FinAI/  ← Finance wiring (Session 2)
  FinAIContext.swift        ← Finance system prompt
  FinAIViewModel.swift      ← ViewModel
  FinAIView.swift           ← View
```

## Swap Guide

| Goal | Change |
|------|--------|
| Use OpenAI instead of Claude | `AppContainer.aiProvider = OpenAIProvider(apiKey:)` |
| Use local model | `AppContainer.aiProvider = LocalProvider()` |
| Use in health app | Replace `FinAIContext` with `HealthAIContext` |
| Change AI model | `ClaudeProvider(apiKey:, model: "claude-opus-4-7")` |
