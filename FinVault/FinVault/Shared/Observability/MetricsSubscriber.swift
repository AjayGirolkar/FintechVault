import Foundation
import MetricKit

/// MetricKit consumer: receives next-launch crash diagnostics + performance
/// metrics (launch time, hangs, hitches) with no third-party SDK and no data
/// leaving the device by default (ADR-0004). Register once at launch:
///
///     MXMetricManager.shared.add(MetricsSubscriber.shared)
///
/// TODO (ROADMAP P0 #3): POST `payload.jsonRepresentation()` to a backend
/// ingest endpoint and symbolicate with the dSYMs uploaded from CI.
final class MetricsSubscriber: NSObject, MXMetricManagerSubscriber {
    static let shared = MetricsSubscriber()

    private override init() { super.init() }

    func didReceive(_ payloads: [MXMetricPayload]) {
        Log.metrics.info("Received \(payloads.count, privacy: .public) metric payload(s)")
        // for p in payloads { upload(p.jsonRepresentation()) }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            let crashes = payload.crashDiagnostics?.count ?? 0
            let hangs = payload.hangDiagnostics?.count ?? 0
            if crashes > 0 || hangs > 0 {
                Log.metrics.error("Diagnostics: \(crashes, privacy: .public) crash, \(hangs, privacy: .public) hang")
            }
            // upload(payload.jsonRepresentation())
        }
    }
}
