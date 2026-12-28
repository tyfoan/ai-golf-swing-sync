import PhotosUI
import SwiftData
import SwiftUI

/// The system picker grants access to the selected movie only.
struct ChooseVideoButton: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @State private var picking = false
    @State private var paywall = false
    @State private var selection: PhotosPickerItem?
    var alongside: ComparisonSwing?
    let onPick: (ComparisonRequest) -> Void

    var body: some View {
        Button(action: choose) {
            Label {
                if alongside?.video.isPro == false {
                    Text("Choose second video")
                } else {
                    Text("Choose video")
                }
            } icon: { Image(systemName: "photo.on.rectangle") }
        }
        .accessibilityIdentifier("comparison.chooseVideo")
        .task {
            guard router.selectedTab == .compare, router.chooseVideoOnArrival else { return }
            router.chooseVideoOnArrival = false
            choose()
        }
        .photosPicker(isPresented: $picking, selection: $selection, matching: .videos,
                      preferredItemEncoding: .current)
        .onChange(of: selection) { _, item in
            guard let item else { return }
            selection = nil
            onPick(.photos(item, alongside: alongside))
        }
        .fullScreenCover(isPresented: $paywall, onDismiss: resumeIfUnlocked) {
            AppPaywallView(source: .featureGate, onDismiss: { paywall = false })
        }
    }

    private func choose() {
        guard LibraryGateService.canAddSwing(in: context) else {
            Analytics.shared.track(.featureGateHit(feature: .unlimitedLibrary))
            paywall = true
            return
        }
        picking = true
    }

    private func resumeIfUnlocked() {
        if FeatureAccess.isPremiumUser { picking = true }
    }
}
