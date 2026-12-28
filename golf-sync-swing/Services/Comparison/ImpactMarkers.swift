import Foundation
import SwiftData

/// Manual edits and automatic detection share the same persisted timeline.
struct ImpactMarkers {
    let video: SwingVideo
    let context: ModelContext

    enum Failure: Error { case invalidImpact }

    func saveDetected(_ clips: [SwingClip]) throws {
        let markers = clips.compactMap(detectedMarker)
        guard !markers.isEmpty else { return }
        markers.forEach(insert)
        video.hasBeenAnalyzed = true
        video.analysisDate = Date()
        do { try context.save() }
        catch {
            markers.forEach { context.delete($0) }
            video.hasBeenAnalyzed = false
            video.analysisDate = nil
            throw error
        }
    }

    private func detectedMarker(_ clip: SwingClip) -> SwingMarker? {
        let start = max(0, clip.startTime)
        let end = min(video.duration, clip.endTime)
        guard start < clip.impactTime, clip.impactTime < end, end - start >= 1.0 / 30 else { return nil }
        let marker = SwingMarker(startTime: start, contactTime: clip.impactTime, endTime: end)
        marker.isAutoDetected = true
        marker.detectionConfidence = clip.confidence
        return marker
    }

    private func insert(_ marker: SwingMarker) {
        context.insert(marker)
        marker.video = video
    }

    /// Keep a user's trim if it still contains the new contact. Otherwise use the
    /// same lead-in and follow-through as the camera, bounded by the movie.
    func mark(at time: TimeInterval, replacing existing: SwingMarker? = nil) throws -> SwingMarker {
        guard !video.isPro, time.isFinite, time >= 0, time < video.duration else { throw Failure.invalidImpact }
        let start = max(0, time - 1.5)
        let end = min(video.duration, time + 1)
        let marker = existing ?? SwingMarker(startTime: start, contactTime: time, endTime: end)
        if existing == nil { insert(marker) }
        let old = (marker.startTime, marker.contactTime, marker.endTime, marker.isAutoDetected)
        let keepTrim = !marker.isAutoDetected && marker.startTime < time && time < marker.endTime
        marker.updateTimes(start: keepTrim ? old.0 : start, contact: time, end: keepTrim ? old.2 : end)
        marker.isAutoDetected = false
        do { try context.save() }
        catch {
            marker.updateTimes(start: old.0, contact: old.1, end: old.2)
            marker.isAutoDetected = old.3
            if existing == nil { context.delete(marker) }
            throw error
        }
        Analytics.shared.track(.impactMarked(adjusted: existing != nil))
        return marker
    }
}
