import Foundation

/// Runs the camera pipeline on a private session, using the movie's presentation times.
@MainActor
final class VideoFileSwingDetector {
    struct Report {
        let clips: [SwingClip]
        let framesAnalysed: Int
        let framesWithPose: Int
    }

    private let orchestrator: DetectionOrchestrator
    private var clips: [SwingClip] = []
    private var framesWithPose = 0

    init(orchestrator: DetectionOrchestrator? = nil) {
        self.orchestrator = orchestrator ?? DetectionOrchestrator()
    }

    func detectSwings(in url: URL, everyFrame: Bool = false) async throws -> Report {
        clips = []
        framesWithPose = 0
        orchestrator.onSwingDetected = { [weak self] in self?.clips.append($0) }
        orchestrator.onPoseDetected = { [weak self] pose in
            if pose.jointCount > 0 { self?.framesWithPose += 1 }
        }
        orchestrator.start()
        defer { orchestrator.stop() }
        let count = try await Self.scan(url, using: orchestrator, everyFrame: everyFrame)
        return Report(clips: clips, framesAnalysed: count, framesWithPose: framesWithPose)
    }

    /// The detector's 15-frame window is tuned for a 30 fps camera. Don't run Vision
    /// four times as often (and over a quarter of the motion) on a 120 fps import.
    @concurrent
    private nonisolated static func scan(
        _ url: URL, using detector: DetectionOrchestrator, everyFrame: Bool
    ) async throws -> Int {
        let reader = try await VideoFileFrameReader(url: url)
        var lastBucket = -1.0
        var count = 0
        while let frame = try reader.nextFrame() {
            try Task.checkCancellation()
            guard frame.time.isFinite, frame.time >= 0 else { continue }
            let bucket = (frame.time * 30).rounded()
            guard everyFrame || bucket > lastBucket else { continue }
            lastBucket = bucket
            await detector.processFileFrame(frame)
            count += 1
        }
        return count
    }
}
