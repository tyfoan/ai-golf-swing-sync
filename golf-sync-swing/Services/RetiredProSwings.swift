import Foundation

/// Version 7 retires only these bundled copies. Never infer ownership from a
/// missing descriptor or delete a path obtained from a database record.
enum RetiredProSwings {
    private static let names: Set<String> = [
        "adam-scott-driver", "brooke-henderson-iron", "dustin-johnson-fairway",
        "hyo-joo-kim-driver", "inbee-park-driver", "justin-rose-driver",
        "lexi-thompson-driver", "lydia-ko-driver", "michelle-wie-driver",
        "phil-mickelson-wedge", "rickie-fowler-driver", "tiger-woods-wedge",
        "tony-finau-iron",
    ]

    private static var retired: Set<String> {
        names.subtracting(ProSwingCatalog.all.map(\.bundleFilename))
    }

    static func records(in videos: [SwingVideo]) -> [SwingVideo] {
        let paths = Set(retired.map { ProSwingSeeder.proPathPrefix + $0 + ".mp4" })
        return videos.filter { paths.contains($0.localURLString) }
    }

    static func removeCachedCopies() async throws {
        try await removeFiles(named: retired)
    }

    @concurrent
    private nonisolated static func removeFiles(named names: Set<String>) async throws {
        for name in names {
            let url = ProsDirectory.mediaURL(for: name)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            try FileManager.default.removeItem(at: url)
        }
    }
}
