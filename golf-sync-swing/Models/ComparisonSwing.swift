import Foundation

/// Keeps the marker identity through playback so a correction edits the selected
/// swing, not another swing from the same recording with a similar impact time.
struct ComparisonSwing: Hashable, Identifiable {
    let video: SwingVideo
    let marker: SwingMarker

    var id: UUID { marker.id }
    var range: SwingTimeRange {
        SwingTimeRange(startTime: marker.startTime, contactTime: marker.contactTime, endTime: marker.endTime)
    }

    static func first(in video: SwingVideo) -> Self? {
        video.swings
            .filter { $0.isValid && $0.duration >= 1.0 / 30 && $0.contactTime < video.duration }
            .min { $0.contactTime < $1.contactTime }
            .map { Self(video: video, marker: $0) }
    }
}

struct ComparisonPair: Hashable {
    let first: ComparisonSwing
    let second: ComparisonSwing

    var isPersonalPair: Bool { !first.video.isPro && !second.video.isPro }

    var upgrade: PaywallSource? {
        guard !FeatureAccess.isPremiumUser, !FirstComparisonAccess().allows(first.video, second.video) else {
            return nil
        }
        return first.video.isPro && second.video.isPro ? .featureGate : .additionalVideo
    }
}
