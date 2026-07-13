---
status: stable
last-updated: 2026-06-22
covers: feat/smart-insights-offline
---

# Background, Resumable Downloads

> What: out-of-process file downloads that survive app suspension/termination, with pause/resume and progress. Why: closes the resumable-download interview gap and backs a future "download statement PDF" feature. Where: [`BackgroundDownloadManager.swift`](../../FinVault/Data/Networking/BackgroundDownloadManager.swift).

## Concept

`URLSession.background(withIdentifier:)` hands the transfer to a system daemon (`nsurlsessiond`). The transfer continues while the app is suspended and the OS **relaunches the app into the background** to deliver completion via the delegate. There is no async/await variant for background sessions — completion must arrive through `URLSessionDownloadDelegate`, because the closure-based API can't survive a process restart.

## Pause / resume

`task.cancel(byProducingResumeData:)` returns a `resumeData` blob; persist it (`bgdownload-<id>.resume` in Caches). Resume with `session.downloadTask(withResumeData:)`. Mechanically this issues an HTTP `Range: bytes=<offset>-` request the server validates against its `ETag`/`Last-Modified`. If the resource changed (or the server ignores `Range`), the system transparently restarts from byte 0. Failures also carry `NSURLSessionDownloadTaskResumeData` in the error `userInfo` — persist it so an interrupted transfer can resume later.

## Re-association after relaunch

Each task's `taskDescription` is set to the caller's stable `id` and **persists across relaunch**, so on a cold start the delegate can match an incoming task back to its destination. The background session must be re-created with the **same identifier** (`com.ajaygirolkar.fintechvault.bgdownload`) — the singleton guarantees this.

## App-delegate wiring (required)

```swift
func application(_ application: UIApplication,
                handleEventsForBackgroundURLSession identifier: String,
                completionHandler: @escaping () -> Void) {
    BackgroundDownloadManager.shared.attachBackgroundCompletion(identifier: identifier,
                                                                completionHandler)
}
```

The stored handler is invoked from `urlSessionDidFinishEvents(forBackgroundURLSession:)` **on the main thread** — UIKit requires this to snapshot the updated UI.

## Usage

```swift
let id = statement.id.uuidString
let dest = URL.documentsDirectory.appending(path: "statements/\(id).pdf")
for await event in BackgroundDownloadManager.shared.download(id: id, from: url, to: dest) {
    switch event {
    case .progress(let f, _, _):  progress = f ?? 0
    case .finished(let url):      open(url)
    case .paused:                 isPaused = true
    case .failed(let error):      show(error)   // VaultError
    }
}
// later: BackgroundDownloadManager.shared.pause(id: id) / .resume(id: id) / .cancel(id: id)
```

## Concurrency note

A background session is a process-global, NSObject-delegate resource, so the manager is a `final class … @unchecked Sendable` singleton with state guarded by a serial `DispatchQueue`, not an `actor`. Callers only exchange `Sendable` `DownloadEvent` values over an `AsyncStream` — the same value-type-at-the-boundary discipline used by [`SwiftDataTransactionsStore`](../../FinVault/Data/Persistence/SwiftDataTransactionsStore.swift).

## TODO (production gaps)
- UI surface: wire into a "Download statement" button (ties to [phase1-statement-import.md](../11-Features/phase1-statement-import.md)).
- Multiple concurrent downloads: cap via `HTTPMaximumConnectionsPerHost` + task `priority`.
- Verify integrity post-download (server checksum / `ETag` compare) before opening.
- Add unit tests with a stubbed `URLProtocol` for the foreground path; background path needs a device/integration test.

## Change log
- 2026-06-22 — Created. `BackgroundDownloadManager` (background session, pause/resume via resumeData, progress AsyncStream, app-relaunch re-association).
