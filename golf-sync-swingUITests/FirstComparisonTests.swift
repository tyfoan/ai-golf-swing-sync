import XCTest

@MainActor
final class FirstComparisonTests: XCTestCase {
    func testHistoryOffersOneTapAngleMatchAndRemembersItForReplay() {
        let app = launchHistory()
        let compare = app.buttons["Compare with a pro"].firstMatch
        compare.tap()
        let angle = app.buttons["comparison.angle.downTheLine"]
        guard angle.waitForExistence(timeout: 5) else { return XCTFail("No camera angle choice") }
        angle.tap()
        expectComparison("Rory McIlroy", in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "history.angle").count, 1)
        compare.tap()
        expectComparison("Rory McIlroy", in: app)
        app.buttons["history.angle"].firstMatch.tap()
        app.buttons["Face-On"].firstMatch.tap()
        compare.tap()
        expectComparison("Charley Hull", in: app)
    }

    func testBackFromAnglePickerReturnsToHistoryWithoutSavingAnAngle() {
        let app = launchHistory()
        let compare = app.buttons["Compare with a pro"].firstMatch
        compare.tap()
        let angle = app.buttons["comparison.angle.faceOn"]
        XCTAssertTrue(angle.waitForExistence(timeout: 5))
        let back = app.navigationBars.buttons.firstMatch
        guard back.wait(for: \.isHittable, toEqual: true, timeout: 5) else {
            return XCTFail("No navigation bar action to leave the angle picker")
        }
        back.tap()
        XCTAssertTrue(compare.wait(for: \.isHittable, toEqual: true, timeout: 5))
        XCTAssertFalse(app.buttons["history.angle"].firstMatch.exists)
        compare.tap()
        XCTAssertTrue(angle.waitForExistence(timeout: 5))
    }

    private func launchHistory() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--uitesting", "--activation-preview", "--reset-activation-preview", "-hasCompletedOnboarding", "YES",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        app.launch()
        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.buttons["Compare with a pro"].firstMatch.waitForExistence(timeout: 5))
        return app
    }

    private func expectComparison(_ golfer: String, in app: XCUIApplication) {
        let pro = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", golfer)).firstMatch
        XCTAssertTrue(pro.waitForExistence(timeout: 10))
        app.buttons["Close comparison"].firstMatch.tap()
        let compare = app.buttons["Compare with a pro"].firstMatch
        XCTAssertTrue(compare.wait(for: \.isHittable, toEqual: true, timeout: 5))
    }

    func testWelcomeOpensPhotosAndCancellationLeavesCompareUsable() {
        let app = XCUIApplication()
        app.launchArguments = [
            "--uitesting", "--activation-preview", "-hasCompletedOnboarding", "NO",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        app.launch()
        let choose = app.buttons["Choose video"]
        XCTAssertTrue(choose.waitForExistence(timeout: 10))
        choose.tap()
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.wait(for: \.isHittable, toEqual: true, timeout: 15))
        cancel.tap()
        XCTAssertTrue(app.buttons["comparison.chooseVideo"].wait(for: \.isHittable, toEqual: true, timeout: 10))
        XCTAssertTrue(app.tabBars.buttons["Compare"].isSelected)
    }
}
