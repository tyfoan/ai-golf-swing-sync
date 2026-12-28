import XCTest

@MainActor
final class FirstComparisonTests: XCTestCase {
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
