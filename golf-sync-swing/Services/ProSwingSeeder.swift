//
//  ProSwingSeeder.swift
//  golf-sync-swing
//
//  On first launch — and any time the catalog version bumps — copies the
//  bundled pro reference clips into Documents/Videos/Pros and creates matching
//  SwingVideo + SwingMarker records so they flow through the standard
//  comparison pipeline.
//

import Foundation
import SwiftData
import os

/// Serialize across awaits so overlapping launches cannot insert the same pro twice.
/// Only the seeding context handles persistence; file work runs off the main actor.
enum ProSwingSeeder {
    static let proPathPrefix = "Videos/Pros/"

    private static let seedVersionKey = "proSwingSeedVersion"
    private static let currentSeedVersion = 7
    private static var inFlightSeed: Task<Void, Never>?

    /// Cheap to call from the main actor: schedules the pass and returns immediately.
    static func seedIfNeeded(container: ModelContainer) {
        guard inFlightSeed == nil else { return }
        inFlightSeed = Task(priority: .utility) {
            await performSeedPass(container: container)
            inFlightSeed = nil
        }
    }

    /// History can open a comparison while the Compare tab's first seed is still
    /// copying files. Await that same pass rather than racing the SwiftUI query.
    static func reference(for stance: GolferStance, in context: ModelContext) async throws -> ComparisonSwing? {
        seedIfNeeded(container: context.container)
        await inFlightSeed?.value
        try Task.checkCancellation()
        return ProSwingCatalog.references(for: stance, in: try proRecords(in: context)).first
    }

    private static func proRecords(in context: ModelContext) throws -> [SwingVideo] {
        let prefix = proPathPrefix
        return try context.fetch(FetchDescriptor<SwingVideo>(
            predicate: #Predicate { $0.localURLString.starts(with: prefix) }
        ))
    }

    private static func performSeedPass(container: ModelContainer) async {
        await ProsDirectory.prepare()
        let context = ModelContext(container)
        let stored = UserDefaults.standard.integer(forKey: seedVersionKey)
        do {
            try await seed(in: context, upgrading: stored < currentSeedVersion)
            UserDefaults.standard.set(currentSeedVersion, forKey: seedVersionKey)
        } catch {
            AppLogger.general.error("ProSwingSeeder failed: \(error.localizedDescription)")
        }
    }

    private static func seed(in context: ModelContext, upgrading: Bool) async throws {
        let existing = try proRecords(in: context)
        let retired = RetiredProSwings.records(in: existing)
        guard upgrading || !retired.isEmpty || !allProsSeeded(existing) else { return }

        for descriptor in ProSwingCatalog.all {
            let video = existing.first { $0.localURLString == descriptor.relativePath }
            await seedOne(descriptor, existing: video, context: context, refreshThumbnail: upgrading)
        }
        retired.forEach { context.delete($0) }
        try context.save()
        try await RetiredProSwings.removeCachedCopies()
    }

    // A restore can bring back SwiftData records without the files excluded from iCloud.
    private static func allProsSeeded(_ videos: [SwingVideo]) -> Bool {
        ProSwingCatalog.all.allSatisfy { entry in
            videos.contains { $0.localURLString == entry.relativePath && $0.fileExists && ComparisonSwing.first(in: $0) != nil }
        }
    }

    private static func seedOne(_ descriptor: ProSwingDescriptor, existing: SwingVideo?,
                                context: ModelContext, refreshThumbnail: Bool) async {
        let url = ProsDirectory.mediaURL(for: descriptor.bundleFilename)
        let restoring = existing == nil || !FileManager.default.fileExists(atPath: url.path)
        if restoring {
            guard await copy(descriptor, to: url) else { return }
        }
        // Keep the original video and marker IDs when iCloud restored only the records.
        let video = existing ?? SwingVideo(localURL: url, duration: descriptor.duration, fps: descriptor.framesPerSecond)
        if restoring || refreshThumbnail || video.thumbnailData == nil {
            video.thumbnailData = await ThumbnailService.comparisonFrame(for: url, at: descriptor.contactTime)
        }
        update(video, with: descriptor)
        if existing == nil { context.insert(video) }
    }

    private static func copy(_ descriptor: ProSwingDescriptor, to url: URL) async -> Bool {
        guard let source = Bundle.main.url(forResource: descriptor.bundleFilename, withExtension: "mp4") else {
            AppLogger.general.error("ProSwing missing in bundle: \(descriptor.bundleFilename).mp4")
            return false
        }
        return await ProsDirectory.copy(from: source, to: url)
    }

    private static func update(_ video: SwingVideo, with descriptor: ProSwingDescriptor) {
        video.duration = descriptor.duration
        video.fps = descriptor.framesPerSecond
        video.hasBeenAnalyzed = true
        video.analysisDate = Date()

        if let marker = video.swings.first {
            update(marker, with: descriptor)
        } else {
            let marker = SwingMarker(
                startTime: descriptor.startTime,
                contactTime: descriptor.contactTime,
                endTime: descriptor.endTime
            )
            update(marker, with: descriptor)
            marker.video = video
            video.swings.append(marker)
        }
    }

    private static func update(_ marker: SwingMarker, with descriptor: ProSwingDescriptor) {
        marker.updateTimes(
            start: descriptor.startTime,
            contact: descriptor.contactTime,
            end: descriptor.endTime
        )
        marker.isAutoDetected = true
        marker.detectionConfidence = 1.0
    }
}
