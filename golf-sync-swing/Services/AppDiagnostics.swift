import Foundation
import RevenueCat
import Sentry

/// No error descriptions, customer IDs, URLs or content cross this boundary.
nonisolated enum AppDiagnostics {
    enum Operation: String {
        case open, save
        case record
        case export, sync, videoImport = "video_import"
        case purchase, restore
        #if DEBUG
        case verify = "diagnostics.verify"
        #endif

        var provider: String {
            switch self {
            case .open, .save: "storage"
            case .record: "camera"
            case .export, .sync, .videoImport: "media"
            case .purchase, .restore: "revenueCat"
            #if DEBUG
            case .verify: "simulator"
            #endif
            }
        }
    }

    private static let throttle = DiagnosticsThrottle()

    @MainActor static func start() {
        let process = ProcessInfo.processInfo
        guard !SentrySDK.isEnabled,
              permitted(arguments: process.arguments, environment: process.environment),
              let dsn = Bundle.main.object(forInfoDictionaryKey: "SentryDSN") as? String,
              !dsn.isEmpty else { return }
        SentrySDK.start { options in
            options.dsn = dsn
            #if DEBUG || targetEnvironment(simulator)
            options.environment = "development"
            #else
            options.environment = "production"
            #endif
            options.enableCrashHandler = true
            options.enableAppHangTracking = true
            options.enableReportNonFullyBlockingAppHangs = false
            options.appHangTimeoutInterval = 5
            options.enableWatchdogTerminationTracking = true
            // Auto sessions send a persistent installation ID outside beforeSend.
            options.enableAutoSessionTracking = false
            options.sendDefaultPii = false
            options.enableMemoryIntrospection = false
            options.enableSwizzling = false
            options.enableAutoPerformanceTracing = false
            options.enableNetworkTracking = false
            options.enableCaptureFailedRequests = false
            options.enableNetworkBreadcrumbs = false
            options.enableAutoBreadcrumbTracking = false
            options.beforeBreadcrumb = { _ in nil }
            options.attachScreenshot = false
            options.attachViewHierarchy = false
            options.reportAccessibilityIdentifier = false
            options.enableLogs = false
            options.enableMetrics = false
            options.sendClientReports = false
            options.sessionReplay.sessionSampleRate = 0
            options.sessionReplay.onErrorSampleRate = 0
            options.beforeSend = { sanitize($0) }
        }
        #if DEBUG && targetEnvironment(simulator)
        if process.arguments.contains("-SENTRY_VERIFY") { report(.verify) }
        if process.arguments.contains("-SENTRY_VERIFY_CRASH") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { verificationCrash() }
        }
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @inline(never) private static func verificationCrash() { fatalError("Sentry verification") }
    #endif

    static func permitted(arguments: [String], environment: [String: String]) -> Bool {
        !environment.keys.contains(where: { $0.hasPrefix("XCTest") })
            && environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1"
            && !arguments.contains { $0.lowercased().contains("uitest") || $0.hasPrefix("UITEST_") }
    }

    static func failureCode(_ error: Error?) -> String? {
        var current = error
        // Some providers wrap cancellation or offline failures. Bound even cyclic errors.
        for _ in 0..<4 {
            guard let error = current else { break }
            let ns = error as NSError
            if error is CancellationError || (ns.domain == NSCocoaErrorDomain && ns.code == NSUserCancelledError) {
                return nil
            }
            if ns.domain == NSURLErrorDomain,
               [NSURLErrorCancelled, NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost].contains(ns.code) {
                return nil
            }
            if ns.domain == RevenueCat.ErrorCode.errorDomain,
               let code = RevenueCat.ErrorCode(rawValue: ns.code),
               [.purchaseCancelledError, .paymentPendingError, .purchaseNotAllowedError, .offlineConnectionError].contains(code) {
                return nil
            }
            current = ns.userInfo[NSUnderlyingErrorKey] as? Error
        }
        return "failed"
    }

    static func report(_ operation: Operation, _ error: Error? = nil) {
        guard SentrySDK.isEnabled, failureCode(error) != nil,
              throttle.admit(operation.rawValue, now: ProcessInfo.processInfo.systemUptime) else { return }
        let event = Sentry.Event(level: .error)
        event.tags = ["operation": operation.rawValue]
        SentrySDK.capture(event: event)
    }

    static func sanitize(_ event: Sentry.Event) -> Sentry.Event {
        let operation = event.tags?["operation"].flatMap(Operation.init(rawValue:))
        event.tags = nil
        event.user = nil
        event.request = nil
        event.extra = nil
        event.breadcrumbs = nil
        event.serverName = nil
        event.logger = nil
        event.transaction = nil
        event.error = nil
        event.message = nil
        event.fingerprint = nil
        let context = event.context
        event.context = [
            "device": context?["device"]?.filter { ["family", "model", "arch", "simulator"].contains($0.key) } ?? [:],
            "os": context?["os"]?.filter { ["name", "version"].contains($0.key) } ?? [:]
        ]
        if let operation, event.level == .error {
            event.tags = ["operation": operation.rawValue, "provider": operation.provider, "code": "failed"]
            event.message = SentryMessage(formatted: "Operation failed: \(operation.rawValue)")
            event.fingerprint = ["operation", operation.rawValue]
        }
        for item in event.exceptions ?? [] {
            let known = ["WatchdogTermination", "App Hang Fully Blocked", "Fatal App Hang Fully Blocked",
                         "EXC_BAD_ACCESS", "EXC_BAD_INSTRUCTION", "EXC_BREAKPOINT", "EXC_CRASH",
                         "SIGSEGV", "SIGABRT", "SIGTRAP", "SIGBUS", "SIGILL", "NSRangeException"]
            if !known.contains(item.type ?? "") { item.type = "NativeException" }
            item.value = item.type
            item.module = nil
            item.mechanism?.data = nil
            item.mechanism?.desc = nil
            item.mechanism?.helpLink = nil
            item.mechanism?.meta = nil
            scrub(item.stacktrace)
        }
        for thread in event.threads ?? [] {
            thread.name = nil
            scrub(thread.stacktrace)
        }
        scrub(event.stacktrace)
        for image in event.debugMeta ?? [] {
            image.codeFile = image.codeFile.map { ($0 as NSString).lastPathComponent }
        }
        return event
    }

    private static func scrub(_ trace: SentryStacktrace?) {
        trace?.registers = [:]
        for frame in trace?.frames ?? [] {
            frame.vars = nil
            frame.fileName = nil
            frame.contextLine = nil
            frame.preContext = nil
            frame.postContext = nil
            frame.package = frame.package.map { ($0 as NSString).lastPathComponent }
        }
    }
}

nonisolated final class DiagnosticsThrottle: @unchecked Sendable {
    private let lock = NSLock()
    private var last: [String: TimeInterval] = [:]

    func admit(_ operation: String, now: TimeInterval) -> Bool {
        lock.withLock {
            if let previous = last[operation], now - previous < 300 { return false }
            last[operation] = now
            return true
        }
    }
}
