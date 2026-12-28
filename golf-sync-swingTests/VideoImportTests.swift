import SwiftData
import XCTest
@testable import golf_sync_swing

@MainActor
final class VideoImportTests: XCTestCase {
    func testInvalidMovieDoesNotTakeALibrarySlotOrDeleteTheSource() async throws {
        let context = try library()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).mov")
        try Data("not a movie".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            try await VideoImportService().importVideo(from: url, into: context)
            XCTFail("Unplayable video accepted")
        } catch { }
        let stored = try context.fetch(FetchDescriptor<SwingVideo>())
        defer { stored.forEach { try? FileManager.default.removeItem(at: $0.localURL) } }
        XCTAssertTrue(stored.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testFreeLibraryCapIncludesImportedMovies() async throws {
        let context = try library()
        let url = try XCTUnwrap(Bundle.main.url(forResource: "tiger-woods-driver", withExtension: "mp4"))
        for _ in 0..<3 { context.insert(SwingVideo(localURL: url, duration: 5.61, fps: 60)) }
        try context.save()
        do {
            try await VideoImportService().importVideo(from: url, into: context)
            XCTFail("A fourth import bypassed the library gate")
        } catch { }
        let stored = try context.fetch(FetchDescriptor<SwingVideo>())
        defer { stored.filter { $0.localURL != url }.forEach { try? FileManager.default.removeItem(at: $0.localURL) } }
        XCTAssertEqual(stored.count, 3)
    }

    func testMissingDetectionCanBeMarkedThenCorrectedWithoutAddingAnotherSwing() async throws {
        let context = try library()
        let url = try XCTUnwrap(Bundle.main.url(forResource: "tiger-woods-driver", withExtension: "mp4"))
        let video = try await VideoImportService().importVideo(from: url, into: context)
        defer { try? FileManager.default.removeItem(at: video.localURL) }
        let markers = ImpactMarkers(video: video, context: context)
        try markers.saveDetected([])
        XCTAssertTrue(video.swings.isEmpty)
        let flow = ComparisonFlow()
        await flow.start(.saved(video), in: context)
        guard case .manual = flow.step else { return XCTFail("No detections must open manual marking") }
        let first = try markers.mark(at: 0.3)
        XCTAssertEqual(first.startTime, 0)
        let adjusted = try markers.mark(at: 5, replacing: first)
        XCTAssertEqual(adjusted.endTime, video.duration)
        XCTAssertEqual(adjusted.id, first.id)
        let saved = try ModelContext(context.container).fetch(FetchDescriptor<SwingMarker>())
        XCTAssertEqual(saved.map(\.contactTime), [5])
        XCTAssertFalse(adjusted.isAutoDetected)
        XCTAssertThrowsError(try markers.mark(at: Double.nan, replacing: adjusted))
        XCTAssertEqual(adjusted.contactTime, 5)
    }

    func testDetectedImpactOffersAngleChoiceForTheFirstValidMarker() async throws {
        let context = try library()
        let url = try XCTUnwrap(Bundle.main.url(forResource: "tiger-woods-driver", withExtension: "mp4"))
        let video = try await VideoImportService().importVideo(from: url, into: context)
        defer { try? FileManager.default.removeItem(at: video.localURL) }
        let clips = [
            SwingClip(startTime: 0, impactTime: 1, endTime: 6, confidence: 0.8, detectionTime: 1.2),
            SwingClip(startTime: 7, impactTime: 8, endTime: 9, confidence: 0.9, detectionTime: 8.2)
        ]
        try ImpactMarkers(video: video, context: context).saveDetected(clips)
        XCTAssertEqual(video.swings.count, 1)
        let flow = ComparisonFlow()
        await flow.start(.saved(video), in: context)
        guard case .choosingAngle(let swing) = flow.step else { return XCTFail("Expected an angle choice") }
        XCTAssertEqual(swing.range.contactTime, 1)
        XCTAssertEqual(swing.range.endTime, video.duration)
        XCTAssertTrue(swing.marker.isAutoDetected)
    }

    func testReseedingRetiresOnlyOldProCopiesAndKeepsThePersonalLibrary() async throws {
        let context = try library()
        let root = SwingVideo.documentsDirectory
        let retired = "tiger-woods-wedge.mp4"
        let personal = SwingVideo(localURL: root.appendingPathComponent("Videos/\(retired)"), duration: 5, fps: 30)
        let old = SwingVideo(localURL: root.appendingPathComponent("Videos/Pros/\(retired)"), duration: 5, fps: 30)
        context.insert(personal)
        context.insert(old)
        try context.save()

        _ = try await ProSwingSeeder.reference(for: .faceOn, in: context)
        let videos = try ModelContext(context.container).fetch(FetchDescriptor<SwingVideo>())
        XCTAssertEqual(videos.filter { !$0.isPro }.map(\.id), [personal.id])
        let references = videos.filter(\.isPro)
        XCTAssertEqual(references.count, 6)
        XCTAssertFalse(references.contains { $0.localURL.lastPathComponent == retired })
        XCTAssertTrue(references.allSatisfy { $0.fileExists && ComparisonSwing.first(in: $0) != nil })
        XCTAssertNil(Bundle.main.url(forResource: "tiger-woods-wedge", withExtension: "mp4"))
    }

    func testMissingFirstChoiceFallsBackOnlyWithinTheSelectedAngle() async throws {
        let context = try library()
        _ = try await ProSwingSeeder.reference(for: .downTheLine, in: context)
        let videos = try context.fetch(FetchDescriptor<SwingVideo>())
        let remaining = videos.filter { $0.proDisplayName != "Rory McIlroy" }
        let fallback = ProSwingCatalog.references(for: .downTheLine, in: remaining)
        XCTAssertEqual(fallback.first?.video.proDisplayName, "Bryson DeChambeau")
        let frontOnly = videos.filter { $0.proDisplayName == "Charley Hull" }
        XCTAssertFalse(frontOnly.isEmpty)
        XCTAssertTrue(ProSwingCatalog.references(for: .downTheLine, in: frontOnly).isEmpty)
    }

    private func library() throws -> ModelContext {
        let container = try ModelContainer(for: SwingVideo.self, SwingMarker.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }
}
