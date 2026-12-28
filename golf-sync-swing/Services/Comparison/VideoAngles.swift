import Foundation

/// A camera angle belongs to one recording, never to the account or next import.
/// A missing or unknown value prompts for a choice instead of guessing.
struct VideoAngles {
    var defaults: UserDefaults = .standard

    static func key(for video: SwingVideo) -> String {
        "comparison.angle.\(video.id.uuidString)"
    }

    subscript(video: SwingVideo) -> GolferStance? {
        get { defaults.string(forKey: Self.key(for: video)).flatMap(GolferStance.init(rawValue:)) }
        nonmutating set { defaults.set(newValue?.rawValue, forKey: Self.key(for: video)) }
    }
}
