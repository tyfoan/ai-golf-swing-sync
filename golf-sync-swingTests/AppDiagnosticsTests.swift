import Foundation
import XCTest
import Sentry
import RevenueCat
@testable import golf_sync_swing

final class AppDiagnosticsTests: XCTestCase {
    func testAutomationNeverStartsMonitoring() {
        XCTAssertFalse(AppDiagnostics.permitted(arguments: ["app", "--uitesting"], environment: [:]))
        XCTAssertFalse(AppDiagnostics.permitted(arguments: ["app"], environment: ["XCTestConfigurationFilePath": "test"]))
        XCTAssertFalse(AppDiagnostics.permitted(arguments: ["app"], environment: ["XCODE_RUNNING_FOR_PREVIEWS": "1"]))
        XCTAssertTrue(AppDiagnostics.permitted(arguments: ["app"], environment: [:]))
    }

    func testExpectedFailuresAreNotReported() {
        XCTAssertNil(AppDiagnostics.failureCode(CancellationError()))
        XCTAssertNil(AppDiagnostics.failureCode(RevenueCat.ErrorCode.purchaseCancelledError))
        XCTAssertNil(AppDiagnostics.failureCode(RevenueCat.ErrorCode.paymentPendingError))
        XCTAssertNil(AppDiagnostics.failureCode(NSError(domain: "wrapper", code: 4,
            userInfo: [NSUnderlyingErrorKey: URLError(.notConnectedToInternet)])))
        XCTAssertNil(AppDiagnostics.failureCode(URLError(.cancelled)))
        XCTAssertNil(AppDiagnostics.failureCode(URLError(.notConnectedToInternet)))
        let sensitive = NSError(domain: "a-private-name", code: 43, userInfo: [NSLocalizedDescriptionKey: "sensitive"])
        XCTAssertEqual(AppDiagnostics.failureCode(sensitive), "failed")
    }

    func testOutboundEventDropsContentAndRebuildsTagsFromKnownOperations() {
        let event = Sentry.Event(level: .error)
        let secret = "sample@example.invalid/private.mov?token=fake"
        event.tags = ["operation": "purchase", "provider": secret, "code": secret, "email": secret]
        event.context = ["device": ["name": secret, "simulator": true], "private": ["text": secret]]
        event.extra = ["value": secret]
        event.user = Sentry.User(userId: secret)
        event.exceptions = [Sentry.Exception(value: secret, type: secret)]
        event.message = SentryMessage(formatted: secret)
        event.fingerprint = [secret]
        let sent = AppDiagnostics.sanitize(event)
        XCTAssertEqual(sent.tags, ["operation": "purchase", "provider": "revenueCat", "code": "failed"])
        XCTAssertNil(sent.user)
        XCTAssertNil(sent.extra)
        XCTAssertNil(sent.context?["private"])
        XCTAssertNil(sent.context?["device"]?["name"])
        XCTAssertEqual(sent.context?["device"]?["simulator"] as? Bool, true)
        XCTAssertFalse(String(describing: sent.serialize()).contains(secret))
        event.tags = ["operation": secret]
        event.level = .fatal
        XCTAssertNil(AppDiagnostics.sanitize(event).tags)
    }

    func testRepeatedFailuresAreBoundedPerOperation() {
        let limits = DiagnosticsThrottle()
        XCTAssertTrue(limits.admit("purchase", now: 0))
        XCTAssertFalse(limits.admit("purchase", now: 299))
        XCTAssertTrue(limits.admit("restore", now: 299))
        XCTAssertTrue(limits.admit("purchase", now: 300))
    }
}
