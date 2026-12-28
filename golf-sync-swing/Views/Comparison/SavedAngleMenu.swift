import SwiftUI

/// Correct an earlier choice without importing the same movie again.
struct SavedAngleMenu: View {
    @AppStorage private var angle: GolferStance?

    init(video: SwingVideo) {
        _angle = AppStorage(VideoAngles.key(for: video))
    }

    var body: some View {
        if angle != nil {
            Picker("Camera Placement", selection: $angle) {
                ForEach(GolferStance.allCases) { stance in
                    Text(stance.label).tag(stance)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .accessibilityIdentifier("history.angle")
        }
    }
}
