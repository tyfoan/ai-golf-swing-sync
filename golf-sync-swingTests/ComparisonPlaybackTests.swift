import AVFoundation
import XCTest
@testable import golf_sync_swing

@MainActor
final class ComparisonPlaybackTests: XCTestCase {
    func testSeekOnPausedComparisonDoesNotCountButPlayingDoes() async throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "tiger-woods-driver", withExtension: "mp4"))
        let video = SwingVideo(localURL: url, duration: 5.61, fps: 60)
        // This asset starts with a 16 ms empty edit. Choose ranges wholly inside its footage.
        let swing = SwingTimeRange(startTime: 1, contactTime: 2, endTime: 4)
        let model = ComparisonViewModel(video1: video, video2: video, swing1: swing, swing2: swing)
        try await waitFor { model.totalDuration > 0 }
        model.seek(to: 1)
        try await waitFor { model.player.currentTime().seconds > 0.9 }
        XCTAssertFalse(model.hasPlayed)
        model.play()
        try await waitFor { model.hasPlayed }
        model.pause()
        XCTAssertTrue(model.hasPlayed)
        let corrected = SwingTimeRange(startTime: 1, contactTime: 3, endTime: 4)
        model.realign(first: corrected, second: swing)
        try await waitFor { model.composition != nil }
        XCTAssertEqual(model.composition?.contactTime, 2)
        XCTAssertEqual(model.syncOffset, 1, "The export must use the corrected impact offset")
        XCTAssertEqual(model.totalDuration, 4, accuracy: 0.05)
        model.pause()
    }

    func testPersonalPairStaysFreeWhileOnlyFirstPlayedVideoCanReopenWithPros() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let access = FirstComparisonAccess(defaults: defaults)
        let first = video("first.mov"), second = video("second.mov")
        let pro = video("Videos/Pros/a.mp4"), other = video("Videos/Pros/b.mp4")
        XCTAssertFalse(access.recordPlayback(first, second))
        XCTAssertFalse(access.allows(pro, other))
        XCTAssertFalse(access.recordPlayback(pro, other))
        XCTAssertTrue(access.recordPlayback(pro, first))
        XCTAssertTrue(access.allows(first, other))
        XCTAssertFalse(access.allows(second, other))
        XCTAssertTrue(access.allows(first, second))
    }

    private func video(_ name: String) -> SwingVideo {
        SwingVideo(localURL: SwingVideo.documentsDirectory.appendingPathComponent(name), duration: 3, fps: 30)
    }

    private func waitFor(file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async throws {
        let timeout = ContinuousClock.now.advanced(by: .seconds(10))
        while !condition() && ContinuousClock.now < timeout {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(condition(), file: file, line: line)
    }
}
