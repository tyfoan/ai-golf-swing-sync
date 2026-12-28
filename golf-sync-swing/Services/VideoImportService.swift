import AVFoundation
import SwiftData
import UIKit

/// Borrows the picker's URL. Only a verified copy belongs to the library.
struct VideoImportService {
    enum Failure: Error { case libraryFull, invalidMovie }

    @discardableResult
    func importVideo(from url: URL, into context: ModelContext) async throws -> SwingVideo {
        guard LibraryGateService.canAddSwing(in: context) else { throw Failure.libraryFull }
        let movie = try await Self.prepare(url)
        do {
            try Task.checkCancellation()
            guard LibraryGateService.canAddSwing(in: context) else { throw Failure.libraryFull }
            return try store(movie, in: context)
        } catch {
            try? FileManager.default.removeItem(at: movie.url)
            throw error
        }
    }

    private func store(_ movie: Movie, in context: ModelContext) throws -> SwingVideo {
        let video = SwingVideo(localURL: movie.url, duration: movie.duration,
                               fps: movie.fps, thumbnailData: movie.thumbnail)
        context.insert(video)
        do { try context.save() }
        catch {
            context.delete(video)
            throw error
        }
        Analytics.shared.track(.videoImported)
        return video
    }

    private nonisolated struct Movie: Sendable {
        let url: URL
        let duration: Double
        let fps: Double
        let thumbnail: Data
    }

    @concurrent
    private nonisolated static func prepare(_ url: URL) async throws -> Movie {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: url)
        guard try await asset.load(.isPlayable),
              let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.invalidMovie }
        let duration = try await asset.load(.duration).seconds
        let fps = try await Double(track.load(.nominalFrameRate))
        guard duration.isFinite, duration > 1.0 / 30 else { throw Failure.invalidMovie }
        let thumbnail = try await thumbnail(for: asset)
        try Task.checkCancellation()
        let copy = try VideoStorageService.shared.copyVideoToStorage(from: url)
        return Movie(url: copy, duration: duration, fps: fps.isFinite && fps > 0 ? fps : 30, thumbnail: thumbnail)
    }

    private nonisolated static func thumbnail(for asset: AVAsset) async throws -> Data {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 400)
        let (image, _) = try await generator.image(at: .zero)
        guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.8) else { throw Failure.invalidMovie }
        return data
    }
}
