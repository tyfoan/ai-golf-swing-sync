import Foundation
import os

/// Only seeded, reproducible copies live in this directory. Keep filesystem work off the main actor, including during upgrades.
nonisolated enum ProsDirectory {
    static var url: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Videos/Pros", isDirectory: true)
    }

    static func mediaURL(for bundleFilename: String) -> URL {
        url.appendingPathComponent("\(bundleFilename).mp4")
    }

    @concurrent
    static func prepare() async {
        var directory = url
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)
    }

    @concurrent
    static func copy(from bundleURL: URL, to destURL: URL) async -> Bool {
        do {
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.copyItem(at: bundleURL, to: destURL)
            return true
        } catch {
            AppLogger.general.error("ProSwing copy failed: \(error.localizedDescription)")
            return false
        }
    }
}
