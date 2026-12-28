import SwiftUI

/// The golfer sees their own frame and can pick a view without knowing golf terminology.
struct ComparisonAnglePicker: View {
    let swing: ComparisonSwing
    let onSelect: (GolferStance) -> Void
    let onCancel: () -> Void
    @State private var frame: UIImage?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                heading
                preview
                choices
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .task(id: swing.id) { await loadFrame() }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Compare with a pro").font(.subheadline.bold())
                Spacer()
                Button("Cancel", action: onCancel).frame(minHeight: 44)
            }
            Text("Which angle matches your video?")
                .font(.title.bold())
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.pineGreen)
    }

    private var preview: some View {
        ZStack {
            Color.charcoal
            if let frame {
                Image(uiImage: frame).resizable().scaledToFit()
            } else {
                Image(systemName: "figure.golf").font(.largeTitle).foregroundStyle(.white)
            }
        }
        .frame(height: 252)
        .clipShape(.rect(cornerRadius: 20))
        .accessibilityHidden(true)
    }

    private var choices: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(GolferStance.allCases) { stance in
                Button { onSelect(stance) } label: { option(stance) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("comparison.angle." + stance.rawValue)
            }
        }
    }

    private func option(_ stance: GolferStance) -> some View {
        VStack(spacing: 12) {
            if let asset = stance.assetName {
                Image(asset).resizable().renderingMode(.template).scaledToFit()
                    .frame(height: 108).foregroundStyle(Color.onboardingGoldLight)
                    .accessibilityHidden(true)
            }
            Text(stance.label).font(.headline).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .background(Color.pineGreen, in: .rect(cornerRadius: 18))
    }

    private func loadFrame() async {
        let data = await ThumbnailService.comparisonFrame(for: swing.video.localURL, at: swing.range.contactTime)
        guard !Task.isCancelled, let data = data ?? swing.video.thumbnailData else { return }
        frame = UIImage(data: data)
    }
}
