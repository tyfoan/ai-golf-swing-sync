import SwiftUI

struct ImpactCorrectionBar: View {
    let pair: ComparisonPair
    let swapped: Bool
    let onEdit: (ComparisonSwing) -> Void

    var body: some View {
        HStack {
            ForEach(editableSwings) { swing in
                Button {
                    onEdit(swing)
                } label: {
                    correctionLabel(for: swing)
                }
                .buttonStyle(.bordered)
                .tint(.fairwayGreen)
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    private var editableSwings: [ComparisonSwing] {
        let own = [pair.first, pair.second].filter { !$0.video.isPro }
        return swapped ? Array(own.reversed()) : own
    }

    @ViewBuilder
    private func correctionLabel(for swing: ComparisonSwing) -> some View {
        if pair.isPersonalPair {
            Label(swing.id == pair.first.id ? LocalizedStringKey("Before") : LocalizedStringKey("After"),
                  systemImage: "pencil")
        } else {
            Label("Adjust impact", systemImage: "pencil")
        }
    }
}
