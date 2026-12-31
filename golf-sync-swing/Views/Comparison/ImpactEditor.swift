import AVFoundation
import SwiftData
import SwiftUI

/// The only decision here is contact. Start and finish need no separate gestures.
struct ImpactEditor: View {
    let video: SwingVideo
    let marker: SwingMarker?
    let onSave: (ComparisonSwing) -> Void
    let onCancel: () -> Void

    @Environment(\.modelContext) private var context
    @State private var time: TimeInterval
    @State private var preview: UIImage?
    @State private var previewTime: TimeInterval?
    @State private var saveFailed = false
    @State private var frameFailed = false
    @State private var requests: AsyncStream<TimeInterval>.Continuation?

    init(video: SwingVideo, marker: SwingMarker?, onSave: @escaping (ComparisonSwing) -> Void,
         onCancel: @escaping () -> Void) {
        self.video = video
        self.marker = marker
        self.onSave = onSave
        self.onCancel = onCancel
        _time = State(initialValue: marker?.contactTime ?? video.duration / 2)
    }

    private var frame: Double { video.fps > 0 && video.fps.isFinite ? 1 / video.fps : 1 / 30 }
    private var lastTime: Double { max(video.duration / 2, video.duration - frame) }

    var body: some View {
        VStack(spacing: 16) {
            heading
            image
            timeline
            Button(action: save) {
                Text(marker == nil ? LocalizedStringKey("Compare") : LocalizedStringKey("Save"))
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.borderedProminent)
            .disabled(previewTime != time)
            .accessibilityIdentifier("impact.confirm")
        }
        .padding()
        .tint(.fairwayGreen)
        .background(StageBackdrop())
        .preferredColorScheme(.light)
        .task { await renderFrames() }
        .alert("Couldn’t save the impact. Try again.", isPresented: $saveFailed) {
            Button("OK") {}
        }
    }

    private var heading: some View {
        VStack(spacing: 8) {
            HStack {
                Text(marker == nil ? LocalizedStringKey("Mark impact") : LocalizedStringKey("Adjust impact"))
                    .font(.title2.bold()).foregroundStyle(Color.pineGreen)
                Spacer()
                Button("Cancel", action: onCancel)
            }
            Text("Find the frame where the club hits the ball.")
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.secondary)
        }
    }

    private var image: some View {
        ZStack {
            Color.black
            if frameFailed {
                Text("Video file unavailable").foregroundStyle(.white)
            } else if let preview {
                Image(uiImage: preview).resizable().scaledToFit()
            } else {
                ProgressView().tint(.white)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var timeline: some View {
        VStack {
            Slider(value: $time, in: 0...lastTime)
                .accessibilityLabel("Contact")
            HStack(spacing: 24) {
                StageIconButton(symbol: "backward.frame.fill", label: "Previous frame") {
                    time = max(0, time - frame)
                }
                Text(Duration.seconds(time).formatted(.time(pattern: .minuteSecond(padMinuteToLength: 1, fractionalSecondsLength: 3))))
                    .monospacedDigit()
                StageIconButton(symbol: "forward.frame.fill", label: "Next frame") {
                    time = min(lastTime, time + frame)
                }
            }
        }
        .onChange(of: time) { _, value in requests?.yield(value) }
    }

    // Cancelling a Swift task per drag tick doesn't stop the decoder immediately.
    // Decode one exact frame at a time and keep only the latest pending position.
    private func renderFrames() async {
        let (times, input) = AsyncStream<TimeInterval>.makeStream(bufferingPolicy: .bufferingNewest(1))
        requests = input
        input.yield(time)
        let reader = makeGenerator()
        defer { input.finish() }
        for await requested in times {
            guard !Task.isCancelled else { break }
            await showFrame(at: requested, using: reader)
        }
    }

    private func showFrame(at requestedTime: TimeInterval, using reader: AVAssetImageGenerator) async {
        do {
            let at = CMTime(seconds: requestedTime, preferredTimescale: 60_000)
            let (image, _) = try await reader.image(at: at)
            guard !Task.isCancelled, time == requestedTime else { return }
            preview = UIImage(cgImage: image)
            frameFailed = false
            previewTime = requestedTime
        } catch {
            guard !Task.isCancelled, time == requestedTime else { return }
            frameFailed = true
            previewTime = nil
        }
    }

    private func makeGenerator() -> AVAssetImageGenerator {
        let reader = AVAssetImageGenerator(asset: AVURLAsset(url: video.localURL))
        reader.appliesPreferredTrackTransform = true
        reader.maximumSize = CGSize(width: 1280, height: 1280)
        reader.requestedTimeToleranceBefore = .zero
        reader.requestedTimeToleranceAfter = .zero
        return reader
    }

    private func save() {
        do {
            let saved = try ImpactMarkers(video: video, context: context).mark(at: time, replacing: marker)
            onSave(ComparisonSwing(video: video, marker: saved))
        } catch {
            AppDiagnostics.report(.save, error)
            saveFailed = true
        }
    }
}
