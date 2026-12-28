import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// The provider's file is only valid inside the transfer callback. Own a unique
/// temporary copy until the library has finished with it, including on cancellation.
nonisolated final class PickedMovie: Transferable, Sendable {
    let url: URL

    private init(copying original: URL) throws {
        let ext = original.pathExtension
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext.isEmpty ? "mov" : ext)
        try FileManager.default.copyItem(at: original, to: url)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { file in
            try PickedMovie(copying: file.file)
        }
    }
}
