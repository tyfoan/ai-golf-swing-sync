import XCTest

/// Run with scripts/test-activation. Never select media from a developer's own library.
@MainActor
final class ActivationJourneyTests: XCTestCase {
    private let app = XCUIApplication()
    // The ball leaves the tee between 3.503 s and 3.520 s in the Minjee Lee fixture.
    private let impact = 3.511
    private let frameTolerance = 0.009

    func testWelcomeToFirstPlaybackAndReplay() throws {
        try requireDisposableSimulator()
        continueAfterFailure = false
        app.launchArguments = ["--uitesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        importFromWelcome()
        let markedManually = chooseFaceOnComparison()
        expectPlayback("First comparison")
        replayFromHistory()
        checkSavedImpact(markedManually)
    }

    private func checkSavedImpact(_ markedManually: Bool) {
        tap(app.buttons["Adjust impact"])
        XCTAssertTrue(app.sliders["Contact"].waitForExistence(timeout: 10))
        if markedManually {
            XCTAssertEqual(impactTime(), impact, accuracy: frameTolerance, "History lost the selected contact frame")
            capture("Restored impact")
        } else {
            // Vision can find a swing on other runtimes. Never skip the scrubbing regression.
            scrubAndConfirmImpact()
        }
    }

    private func replayFromHistory() {
        app.terminate()
        app.launch()
        let activated = label(startingWith: "Your first video stays free.")
        XCTAssertTrue(activated.waitForExistence(timeout: 10), "First playback was not remembered after relaunch")
        capture("Activated after relaunch")
        tap(app.tabBars.buttons["History"])
        tap(app.buttons["Compare with a pro"].firstMatch)
        expectPlayback("History replay")
    }

    private func requireDisposableSimulator() throws {
        let environment = ProcessInfo.processInfo.environment
        let name = environment["SIMULATOR_DEVICE_NAME"] ?? ""
        let prefix = "GolfActivation-"
        let disposable = name.hasPrefix(prefix) && UUID(uuidString: String(name.dropFirst(prefix.count))) != nil
        try XCTSkipUnless(disposable, "Run scripts/test-activation on a fresh simulator with just the test clip.")
    }

    private func importFromWelcome() {
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        capture("Onboarding")
        tap(app.buttons["Choose video"].firstMatch)
        let clips = app.images.matching(identifier: "PXGGridLayout-Info")
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 20))
        XCTAssertEqual(clips.count, 1, "The picker must contain only the seeded fixture")
        // Photos exposes its image frame but reports isHittable=false for the image itself.
        let frame = clips.firstMatch.frame
        XCTAssertFalse(frame.isEmpty)
        capture("Photos")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }

    private func chooseFaceOnComparison() -> Bool {
        let confirm = app.buttons["impact.confirm"]
        let angle = app.buttons["comparison.angle.faceOn"]
        let deadline = ContinuousClock.now.advanced(by: .seconds(90))
        while !angle.exists && !confirm.exists && ContinuousClock.now < deadline {
            _ = angle.waitForExistence(timeout: 1)
        }
        let manual = confirm.exists
        if manual { scrubAndConfirmImpact() }
        XCTAssertTrue(angle.waitForExistence(timeout: 10), "Import never reached angle selection")
        capture("Camera angle")
        tap(angle)
        return manual
    }

    private func scrubAndConfirmImpact() {
        let slider = app.sliders["Contact"]
        let confirm = app.buttons["impact.confirm"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        let initial = slider.normalizedSliderPosition
        // XCT only approximates a position. Require an actual drag and a decodable result.
        slider.adjust(toNormalizedSliderPosition: abs(initial - 0.57) < 0.03 ? 0.48 : 0.57)
        XCTAssertNotEqual(slider.normalizedSliderPosition, initial)
        XCTAssertTrue(confirm.wait(for: \.isEnabled, toEqual: true, timeout: 10), "Cannot compare after scrubbing")
        stepToContactFrame()
        XCTAssertTrue(confirm.wait(for: \.isEnabled, toEqual: true, timeout: 10), "Could not preview the contact frame")
        capture("Manual impact")
        tap(confirm)
    }

    private func stepToContactFrame() {
        var offset = impactTime() - impact
        while abs(offset) > frameTolerance {
            app.buttons[offset < 0 ? "Next frame" : "Previous frame"].tap()
            let next = impactTime() - impact
            guard abs(next) < abs(offset) else { return XCTFail("Frame step did not move toward contact") }
            offset = next
        }
    }

    private func impactTime() -> Double {
        let clock = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "0:0[0-9][.][0-9]{3}")).firstMatch
        guard let seconds = Double(clock.label.dropFirst(2)) else {
            XCTFail("Missing impact time")
            return .nan
        }
        return seconds
    }

    private func expectPlayback(_ step: String) {
        XCTAssertTrue(label(startingWith: "You").waitForExistence(timeout: 10))
        XCTAssertTrue(label(startingWith: "Charley Hull").waitForExistence(timeout: 10))
        let timeline = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+:[0-9]{2}[.][0-9]{2}$"))
        XCTAssertTrue(timeline.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(timeline.count, 2)
        let elapsed = timeline.element(boundBy: 0)
        let start = elapsed.label
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", start), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 10), .completed, "Playback stalled at \(start)")
        XCTAssertTrue(app.buttons["Pause"].exists)
        capture("\(step) \(start) → \(elapsed.label).png")
    }

    private func label(startingWith prefix: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.wait(for: \.isHittable, toEqual: true, timeout: 12))
        element.tap()
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }
}
