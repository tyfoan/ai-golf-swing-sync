import SwiftUI

struct ProComparisonLabel: View {
    let video: SwingVideo

    var body: some View {
        let unlocked = FeatureAccess.isPremiumUser || FirstComparisonAccess().allowsPro(for: video)
        Label("Compare with a pro", systemImage: unlocked ? "square.split.2x1" : "lock.fill")
    }
}
