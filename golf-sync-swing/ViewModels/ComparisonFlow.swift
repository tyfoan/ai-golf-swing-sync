import PhotosUI
import SwiftData
import SwiftUI

enum ComparisonRequest: Hashable {
    case photos(PhotosPickerItem, alongside: ComparisonSwing?)
    case saved(SwingVideo, alongside: ComparisonSwing? = nil)
    case automatic(ComparisonSwing)
    case pair(ComparisonPair)
}

/// One entry path for the Photos picker, History shortcut and manual pair selection.
@MainActor @Observable
final class ComparisonFlow {
    enum Step {
        case loading
        case scanning(SwingVideo)
        case manual(SwingVideo)
        case choosingAngle(ComparisonSwing)
        case matching(ComparisonSwing, GolferStance)
        case upgrade(PaywallSource, ComparisonPair)
        case playing(ComparisonPair)
        case unavailable(String)
    }

    private(set) var step: Step = .loading
    private var companion: ComparisonSwing?
    private let angles: VideoAngles

    init(defaults: UserDefaults = .standard) {
        angles = VideoAngles(defaults: defaults)
    }

    func start(_ request: ComparisonRequest, in context: ModelContext) async {
        guard case .loading = step else { return }
        switch request {
        case .photos(let item, let selected):
            companion = selected
            await load(item, in: context)
        case .saved(let video, let selected):
            companion = selected
            useSavedVideo(video)
        case .automatic(let swing):
            match(swing)
        case .pair(let pair):
            present(pair)
        }
    }

    private func load(_ item: PhotosPickerItem, in context: ModelContext) async {
        do {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                throw VideoImportService.Failure.invalidMovie
            }
            defer { withExtendedLifetime(movie) {} }
            let video = try await VideoImportService().importVideo(from: movie.url, into: context)
            step = .scanning(video)
        } catch VideoImportService.Failure.libraryFull {
            step = .unavailable(String(localized: "Keep every recording. Free accounts keep 3."))
        } catch {
            guard !Task.isCancelled else { return }
            if !(error is VideoImportService.Failure) { AppDiagnostics.report(.videoImport, error) }
            step = .unavailable(String(localized: "Couldn’t import this video. Try another one."))
        }
    }

    func scan(_ video: SwingVideo, in context: ModelContext) async {
        do {
            let report = try await VideoFileSwingDetector().detectSwings(in: video.localURL)
            guard !Task.isCancelled, case .scanning = step else { return }
            try ImpactMarkers(video: video, context: context).saveDetected(report.clips)
            Analytics.shared.track(.importAnalysis(video.swings.isEmpty ? .empty : .detected))
            useSavedVideo(video)
        } catch {
            guard !Task.isCancelled, case .scanning = step else { return }
            Analytics.shared.track(.importAnalysis(.failed))
            AppDiagnostics.report(.videoImport, error)
            step = .manual(video)
        }
    }

    func skipScan(_ video: SwingVideo) {
        Analytics.shared.track(.importAnalysis(.skipped))
        step = .manual(video)
    }

    private func useSavedVideo(_ video: SwingVideo) {
        guard video.fileExists, video.duration.isFinite, video.duration > 1.0 / 30 else {
            step = .unavailable(String(localized: "Video file unavailable"))
            return
        }
        if let swing = ComparisonSwing.first(in: video) {
            match(swing)
        } else {
            step = .manual(video)
        }
    }

    func match(_ swing: ComparisonSwing) {
        guard let companion else {
            step = angles[swing.video].map { .matching(swing, $0) } ?? .choosingAngle(swing)
            return
        }
        let pair = companion.video.isPro
            ? ComparisonPair(first: swing, second: companion)
            : ComparisonPair(first: companion, second: swing)
        present(pair)
    }

    func chooseAngle(_ stance: GolferStance) {
        guard case .choosingAngle(let swing) = step else { return }
        angles[swing.video] = stance
        step = .matching(swing, stance)
    }

    func findReference(in context: ModelContext) async {
        guard case .matching(let swing, let stance) = step else { return }
        let pro = try? await ProSwingSeeder.reference(for: stance, in: context)
        guard !Task.isCancelled else { return }
        guard let pro else {
            AppDiagnostics.report(.sync)
            step = .unavailable(String(localized: "Videos unavailable"))
            return
        }
        present(ComparisonPair(first: swing, second: pro))
    }

    func present(_ pair: ComparisonPair) {
        guard pair.first.video.fileExists, pair.second.video.fileExists else {
            step = .unavailable(String(localized: "Video file unavailable"))
            return
        }
        if let source = pair.upgrade {
            Analytics.shared.track(.featureGateHit(feature: .proSwingLibrary))
            step = .upgrade(source, pair)
        } else {
            step = .playing(pair)
        }
    }
}
