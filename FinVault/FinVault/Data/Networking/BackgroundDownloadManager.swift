import Foundation
import OSLog

/// One download lifecycle event, delivered on the stream returned by `download(id:from:to:)`.
enum DownloadEvent: Sendable, Equatable {
    /// Incremental progress. `fraction` is `0...1`, or `nil` when the server sent no
    /// `Content-Length` (`NSURLSessionTransferSizeUnknown`).
    case progress(fraction: Double?, bytesWritten: Int64, total: Int64)
    /// File landed at the caller's destination URL.
    case finished(URL)
    /// User-initiated pause succeeded; resume data was persisted.
    case paused
    /// Terminal failure, mapped to the app error model.
    case failed(VaultError)
}

/// Background, **resumable** file downloader built on `URLSession.background`.
///
/// Why a singleton `NSObject` and not an `actor`: a background session is a process-global
/// resource keyed by a fixed identifier — creating two with the same id traps, and the
/// delegate must be an `NSObject`. Mutable state is therefore guarded by a private serial
/// queue and the type is `@unchecked Sendable`; callers only ever exchange `Sendable`
/// `DownloadEvent` values over an `AsyncStream`.
///
/// Resume/pause = `cancel(byProducingResumeData:)` → persisted blob → `downloadTask(withResumeData:)`.
/// Under the hood that is an HTTP `Range:` request the server validates against its `ETag`;
/// if the resource changed the system restarts from byte 0 automatically.
///
/// Survival across suspension/termination: the OS runs the transfer out-of-process and
/// relaunches the app into the background to deliver completion. The app delegate must
/// forward `application(_:handleEventsForBackgroundURLSession:completionHandler:)` to
/// `attachBackgroundCompletion(identifier:_:)`.
///
/// ROADMAP: closes the "resumable download" interview gap — see
/// `Documentation/08-Networking/04-background-downloads.md`.
final class BackgroundDownloadManager: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {

    static let shared = BackgroundDownloadManager()

    static let sessionIdentifier = "com.ajaygirolkar.fintechvault.bgdownload"

    // MARK: - State (serial-queue guarded)

    private let stateQueue = DispatchQueue(label: "\(sessionIdentifier).state")
    private var continuations: [String: AsyncStream<DownloadEvent>.Continuation] = [:]
    private var destinations: [String: URL] = [:]
    private var systemCompletion: (() -> Void)?

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        config.isDiscretionary = false           // start promptly; OS still budgets it
        config.sessionSendsLaunchEvents = true    // relaunch app to deliver completion
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private override init() { super.init() }

    // MARK: - Public API

    /// Begin (or restart) a download. `id` is the stable caller key used for pause/resume and
    /// re-association after an app relaunch. Returns a stream of `DownloadEvent`s for this `id`.
    func download(id: String, from url: URL, to destination: URL) -> AsyncStream<DownloadEvent> {
        AsyncStream { continuation in
            stateQueue.sync {
                continuations[id] = continuation
                destinations[id] = destination
            }
            let task = session.downloadTask(with: url)
            task.taskDescription = id            // persists across relaunch → re-association
            task.resume()
            Log.network.info("bg-download start id=\(id, privacy: .public)")
        }
    }

    /// Pause by producing and persisting resume data. The stream emits `.paused`.
    func pause(id: String) {
        findTask(id: id) { [weak self] task in
            guard let self, let task else { return }
            task.cancel(byProducingResumeData: { data in
                guard let data else { return }
                try? data.write(to: self.resumeDataURL(for: id), options: .atomic)
                self.emit(.paused, id: id)
                Log.network.info("bg-download paused id=\(id, privacy: .public)")
            })
        }
    }

    /// Resume from persisted resume data. No-op (logs) if no resume data exists.
    func resume(id: String) {
        let url = resumeDataURL(for: id)
        guard let data = try? Data(contentsOf: url) else {
            Log.network.error("bg-download resume: no resume data id=\(id, privacy: .public)")
            return
        }
        let task = session.downloadTask(withResumeData: data)
        task.taskDescription = id
        task.resume()
        try? FileManager.default.removeItem(at: url)
        Log.network.info("bg-download resume id=\(id, privacy: .public)")
    }

    /// Cancel without producing resume data; clears any persisted blob.
    func cancel(id: String) {
        findTask(id: id) { task in task?.cancel() }
        try? FileManager.default.removeItem(at: resumeDataURL(for: id))
        finish(id: id)
    }

    /// App-delegate bridge: store the system completion handler so `urlSessionDidFinishEvents`
    /// can call it once all background events for this session are delivered.
    func attachBackgroundCompletion(identifier: String, _ handler: @escaping () -> Void) {
        guard identifier == Self.sessionIdentifier else { return }
        stateQueue.sync { systemCompletion = handler }
        _ = session   // ensure the session is alive to receive delegate callbacks
    }

    // MARK: - URLSessionDownloadDelegate

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard let id = downloadTask.taskDescription else { return }
        let destination = stateQueue.sync { destinations[id] }
        guard let destination else { return }
        do {
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            // `location` is deleted when this method returns — move synchronously now.
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: location)
            } else {
                try FileManager.default.moveItem(at: location, to: destination)
            }
            emit(.finished(destination), id: id)
            Log.network.info("bg-download finished id=\(id, privacy: .public)")
        } catch {
            emit(.failed(.network(.unknown)), id: id)
            Log.network.error("bg-download move failed id=\(id, privacy: .public)")
        }
        finish(id: id)
    }

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard let id = downloadTask.taskDescription else { return }
        let fraction: Double? = totalBytesExpectedToWrite > 0
            ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            : nil
        emit(.progress(fraction: fraction,
                       bytesWritten: totalBytesWritten,
                       total: totalBytesExpectedToWrite),
             id: id)
    }

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didCompleteWithError error: Error?) {
        guard let id = task.taskDescription, let error = error as NSError? else { return }
        // A user-initiated pause surfaces here as cancellation — already handled in `pause`.
        if error.code == NSURLErrorCancelled { return }
        if let resumeData = error.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            try? resumeData.write(to: resumeDataURL(for: id), options: .atomic)
        }
        emit(.failed(mapped(error)), id: id)
        Log.network.error("bg-download failed id=\(id, privacy: .public) code=\(error.code, privacy: .public)")
        finish(id: id)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let handler = stateQueue.sync { systemCompletion }
        stateQueue.sync { systemCompletion = nil }
        DispatchQueue.main.async { handler?() }   // UIKit requires this on the main thread
    }

    // MARK: - Helpers

    private func emit(_ event: DownloadEvent, id: String) {
        let continuation = stateQueue.sync { continuations[id] }
        continuation?.yield(event)
    }

    private func finish(id: String) {
        let continuation = stateQueue.sync { () -> AsyncStream<DownloadEvent>.Continuation? in
            let c = continuations[id]
            continuations[id] = nil
            destinations[id] = nil
            return c
        }
        continuation?.finish()
    }

    private func findTask(id: String, _ body: @escaping (URLSessionDownloadTask?) -> Void) {
        session.getAllTasks { tasks in
            body(tasks.first { $0.taskDescription == id } as? URLSessionDownloadTask)
        }
    }

    private func resumeDataURL(for id: String) -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("bgdownload-\(id).resume")
    }

    private func mapped(_ error: NSError) -> VaultError {
        switch error.code {
        case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost: return .network(.offline)
        case NSURLErrorTimedOut:                                                return .network(.timeout)
        case NSURLErrorServerCertificateUntrusted:                             return .network(.pinningFailed)
        default:                                                                return .network(.unknown)
        }
    }
}
