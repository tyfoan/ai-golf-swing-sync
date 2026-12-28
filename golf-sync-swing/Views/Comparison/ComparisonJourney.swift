import SwiftData
import SwiftUI

struct ComparisonJourney: View {
    let request: ComparisonRequest
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var flow = ComparisonFlow()

    var body: some View {
        ZStack {
            StageBackdrop()
            content
        }
        .toolbar(navigationBarVisibility, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .preferredColorScheme(.light)
        .task { await flow.start(request, in: context) }
    }

    private var navigationBarVisibility: Visibility {
        if case .choosingAngle = flow.step { return .visible }
        return .hidden
    }

    @ViewBuilder private var content: some View {
        switch flow.step {
        case .loading:
            waiting
        case .scanning(let video):
            scanning(video)
        case .manual(let video):
            ImpactEditor(video: video, marker: nil, onSave: flow.match, onCancel: { dismiss() })
        case .choosingAngle(let swing):
            ComparisonAnglePicker(swing: swing, onSelect: flow.chooseAngle)
        case .matching:
            waiting.task { await flow.findReference(in: context) }
        case .playing(let pair):
            ComparisonView(pair: pair)
        case .upgrade(let source, let pair):
            AppPaywallView(source: source) {
                if FeatureAccess.isPremiumUser { flow.present(pair) } else { dismiss() }
            }
        case .unavailable(let message):
            VStack(spacing: 24) {
                Text(message).multilineTextAlignment(.center)
                Button("Back") { dismiss() }
            }
            .padding()
        }
    }

    private var waiting: some View {
        VStack(spacing: 24) {
            ProgressView()
            Button("Cancel") { dismiss() }
        }
    }

    private func scanning(_ video: SwingVideo) -> some View {
        VStack(spacing: 24) {
            ProgressView("Finding impact…")
            Button("Mark impact") { flow.skipScan(video) }
                .buttonStyle(.borderedProminent)
            Button("Cancel") { dismiss() }
        }
        .task { await flow.scan(video, in: context) }
    }
}
