import Foundation

struct ProSwingDescriptor {
    struct Clip {
        let duration: TimeInterval
        let coreStartTime: TimeInterval
        let contactTime: TimeInterval
        let coreEndTime: TimeInterval
        let contextPadding: TimeInterval
    }

    let displayName: String
    let bundleFilename: String
    let club: String
    let stance: GolferStance
    let clip: Clip

    let framesPerSecond = 60000.0 / 1001
    var duration: TimeInterval { clip.duration }
    var startTime: TimeInterval { max(0, clip.coreStartTime - clip.contextPadding) }
    var contactTime: TimeInterval { clip.contactTime }
    var endTime: TimeInterval { min(duration, clip.coreEndTime + clip.contextPadding) }
    var relativePath: String { ProSwingSeeder.proPathPrefix + bundleFilename + ".mp4" }
}

enum ProSwingCatalog {
    /// Within each angle the first usable reference is the automatic match.
    static let all: [ProSwingDescriptor] = [
        ProSwingDescriptor(displayName: "Charley Hull", bundleFilename: "charley-hull-driver",
            club: String(localized: "Driver", comment: "Golf club name"), stance: .faceOn,
            clip: .init(duration: 5.47, coreStartTime: 2.00, contactTime: 3.00, coreEndTime: 3.47, contextPadding: 2.00)),
        ProSwingDescriptor(displayName: "Minjee Lee", bundleFilename: "minjee-lee-driver",
            club: String(localized: "Driver", comment: "Golf club name"), stance: .faceOn,
            clip: .init(duration: 6.21, coreStartTime: 2.00, contactTime: 3.53, coreEndTime: 4.20, contextPadding: 2.00)),
        ProSwingDescriptor(displayName: "Tiger Woods", bundleFilename: "tiger-woods-driver",
            club: String(localized: "Driver", comment: "Golf club name"), stance: .faceOn,
            clip: .init(duration: 5.61, coreStartTime: 2.00, contactTime: 2.97, coreEndTime: 3.60, contextPadding: 2.00)),
        ProSwingDescriptor(displayName: "Rory McIlroy", bundleFilename: "rory-mcilroy-driver",
            club: String(localized: "Driver", comment: "Golf club name"), stance: .downTheLine,
            clip: .init(duration: 5.37, coreStartTime: 2.00, contactTime: 2.83, coreEndTime: 3.37, contextPadding: 2.00)),
        ProSwingDescriptor(displayName: "Bryson DeChambeau", bundleFilename: "bryson-dechambeau-driver",
            club: String(localized: "Driver", comment: "Golf club name"), stance: .downTheLine,
            clip: .init(duration: 5.67, coreStartTime: 2.00, contactTime: 3.13, coreEndTime: 3.67, contextPadding: 2.00)),
        ProSwingDescriptor(displayName: "Bubba Watson", bundleFilename: "bubba-watson-iron",
            club: String(localized: "Iron", comment: "Golf club name"), stance: .downTheLine,
            clip: .init(duration: 5.37, coreStartTime: 2.00, contactTime: 3.00, coreEndTime: 3.37, contextPadding: 2.00)),
    ]

    /// Restored and upgraded libraries may have different dates, duplicates or missing files.
    /// Use the same ordered set for the carousel and for automatic matching.
    static func references(for stance: GolferStance, in videos: [SwingVideo]) -> [ComparisonSwing] {
        all.filter { $0.stance == stance }.compactMap { entry in
            videos.lazy
                .filter { $0.localURLString == entry.relativePath && $0.fileExists }
                .compactMap { ComparisonSwing.first(in: $0) }
                .first
        }
    }
}
