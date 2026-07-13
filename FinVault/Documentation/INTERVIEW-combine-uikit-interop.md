---
title: Combine & UIKit Interop — Breadth
companion: INTERVIEW-PREP-iOS-Architecture.md
status: active
last-updated: 2026-06-21
---

# Combine & UIKit Interop — the breadth questions

> FinVault is async/await + SwiftUI by house rule. But a 12+yr loop tests breadth: you owned UIKit apps, you'll inherit Combine code, and you'll drop to UIKit for a camera/QR scanner. Know *when* each, and the bridges between them.

## Part A — Combine (you'll inherit it, defend the boundary)

### A.1 When Combine, when async/await

| Use | Pick | Why |
|-----|------|-----|
| one-shot request/response | **async/await** | linear, throwing, cancellable — FinVault default |
| a value over time (text field, location, timer) | **Combine / `AsyncSequence`** | streams, operators, backpressure |
| multicast to many subscribers | **Combine** (`share()`, subjects) | one upstream, N sinks |
| bridging an existing `@Published` pipeline | **Combine** | don't rewrite working reactive code |

> The senior line: *"async/await for tasks with an end; Combine/AsyncSequence for streams that don't. I don't mix them in one flow without a reason."*

### A.2 The model in 6 terms

- **Publisher** emits values + a completion (`.finished`/`.failure`). **Subscriber** requests + receives. **Operator** transforms between (`map`, `filter`, `combineLatest`, `debounce`, `flatMap`).
- **Subjects** — `PassthroughSubject` (no initial), `CurrentValueSubject` (holds latest, like a stream of state).
- **Backpressure** — Combine's demand model: subscriber pulls via `Subscribers.Demand`. Most `sink`s request `.unlimited`; custom subscribers throttle. *This is the answer to "how does Combine prevent a fast producer overwhelming a slow consumer."*
- **Schedulers** — `receive(on: DispatchQueue.main)` to hop to main for UI; `subscribe(on:)` for the upstream side.
- **Cancellation** — `AnyCancellable`; store in a `Set<AnyCancellable>`; dropping it tears down the subscription (the Combine analog of Task cancellation).

### A.3 The classic search-as-you-type (debounce)

```swift
searchText.publisher
    .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)  // wait for typing to settle
    .removeDuplicates()
    .map { query in /* return a publisher */ }
    .switchToLatest()        // cancel the prior in-flight search — the key operator
    .receive(on: DispatchQueue.main)
    .sink { [weak self] results in self?.results = results }
    .store(in: &cancellables)
```

- **`switchToLatest` / `flatMap(maxPublishers:)`** — cancels the stale request when a new query arrives. Without it you race and render old results. (FinVault's NL search would do the same with `.task(id:)` in async/await.)
- **`[weak self]` in `sink`** — Combine closures are escaping + retained by the subscription; forget it and you leak the VM. The #1 Combine retain-cycle trap.

### A.4 Bridging Combine ↔ async/await

```swift
// Combine -> async
let value = try await publisher.values.first { _ in true }   // .values is an AsyncSequence
// async -> Combine
let pub = Future { promise in Task { promise(.success(await load())) } }
```

> **Gotcha:** `@Observable` (FinVault) is *not* Combine — it dropped `ObservableObject`/`@Published`/`objectWillChange`. If a screen still needs a Combine pipeline, keep it inside the VM and expose plain `@Observable` properties to the view. Don't leak `AnyPublisher` into SwiftUI.

## Part B — UIKit interop (you'll drop to it deliberately)

### B.1 When to leave SwiftUI

- **No SwiftUI equivalent / immature** — camera + `AVCaptureSession` (FinVault's QR/cheque scanner), `PDFView`, advanced text (`UITextView` with custom input), `MapKit` overlays pre-iOS17, complex `UICollectionView` compositional layouts.
- **Performance** — a very large, heterogenous, recycling list where `List`/`LazyVStack` hitches; `UICollectionView` cell reuse still wins at the extreme.
- **Legacy** — embedding into / hosting an existing UIKit app during migration.

### B.2 The four bridges

| Direction | API | Use |
|-----------|-----|-----|
| UIKit view → SwiftUI | `UIViewRepresentable` | wrap a `UIView` (e.g. camera preview, `MKMapView`) |
| UIKit VC → SwiftUI | `UIViewControllerRepresentable` | wrap a `UIViewController` (scanner, `PHPicker`, `SFSafariViewController`) |
| SwiftUI → UIKit | `UIHostingController` | embed a SwiftUI screen in a UIKit nav stack |
| State sync | the **`Coordinator`** (delegate bridge) | UIKit delegate callbacks → SwiftUI state |

```swift
struct QRScanner: UIViewControllerRepresentable {
    @Binding var code: String?
    func makeUIViewController(context: Context) -> ScannerVC {
        let vc = ScannerVC(); vc.delegate = context.coordinator; return vc
    }
    func updateUIViewController(_ vc: ScannerVC, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, ScannerVCDelegate {       // the delegate bridge
        let parent: QRScanner
        init(_ p: QRScanner) { parent = p }
        func scanner(_ vc: ScannerVC, didFind value: String) { parent.code = value }
    }
}
```

- **`makeUIView(Controller)` once, `update…` on every state change** — put creation in make, *reactions to SwiftUI state* in update. Recreating in update = bug (flicker, lost camera session).
- **`Coordinator` here ≠ navigation Coordinator** — same name, different concept: this one is the `NSObject` delegate target translating UIKit callbacks into SwiftUI `@Binding` writes.
- **Lifecycle ownership** — `AVCaptureSession.startRunning()` on a background queue in `makeUIViewController`, stop in `dismantleUIViewController`; don't leak the session.

## Rapid-fire Q&A

- **Q: async/await vs Combine — when each?** Tasks with an end → async/await. Streams without end (UI events, multicast) → Combine/AsyncSequence. Don't mix in one flow.
- **Q: Combine backpressure?** Demand-based: subscriber requests `Subscribers.Demand`; a custom subscriber can throttle a fast publisher. Most sinks request unlimited.
- **Q: Cancel a stale in-flight request in Combine?** `switchToLatest` / `flatMap(maxPublishers: .max(1))` — drops the prior publisher when a new one arrives. async/await analog: `.task(id:)`.
- **Q: #1 Combine memory bug?** Forgetting `[weak self]` in `sink`/`assign` — the subscription retains the closure retains the VM. Cycle.
- **Q: When do you drop SwiftUI for UIKit?** No/immature SwiftUI API (camera, advanced collection layouts), extreme list perf, or legacy interop. Wrap via `UIViewControllerRepresentable`, bridge state through its `Coordinator`.
- **Q: make vs update in a Representable?** Create the UIKit object in `make…` (once); apply SwiftUI state changes in `update…`. Creating in update causes flicker/lost state.
- **Q: Embed SwiftUI in a UIKit app?** `UIHostingController` — the reverse bridge, key for incremental SwiftUI migration.

**What the interviewer tests:** breadth + judgment — you don't reach for Combine or UIKit by habit, you pick them for streams / missing-API / perf with a clear bridge and no leaks.
