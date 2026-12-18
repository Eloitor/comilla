import CryptoKit
import Foundation

/// Source builds bundle their selected models. A disk image carries only a download manifest.
nonisolated struct ModelFiles {
    let contents: URL
    let support: URL

    init(contents: URL = Bundle.main.bundleURL.appending(path: "Contents"),
         support: URL = .applicationSupportDirectory) {
        self.contents = contents
        self.support = support
    }

    private var manifest: URL { contents.appending(path: "Resources/English.json") }
    var downloadsEnglish: Bool { FileManager.default.fileExists(atPath: manifest.path) }
    var folder: URL {
        downloadsEnglish ? support.appending(path: "Comilla/Models/english-v1")
                         : contents.appending(path: "Resources/Models")
    }

    var languages: [Language] {
        let found = Language.installed(in: folder)
        return downloadsEnglish ? found.filter { $0 == .english } : found
    }

    struct Asset: Decodable {
        let url: URL
        let sha: String

        func verify(_ file: URL) throws {
            let input = try FileHandle(forReadingFrom: file)
            defer { try? input.close() }
            var hash = SHA256()
            while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
                try Task.checkCancellation()
                hash.update(data: chunk)
            }
            guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == sha else {
                throw Failure.checksum
            }
        }
    }

    private struct Manifest: Decodable {
        let tokens: Asset
        let weights: Asset
    }

    enum Failure: LocalizedError {
        case checksum, unavailable, conversion

        var errorDescription: String? {
            switch self {
            case .checksum: "The download failed its integrity check. Comilla discarded the files."
            case .unavailable: "The model host is unavailable. Check your connection and try again."
            case .conversion: "Comilla could not prepare English. Check that you have 3 GB free and try again."
            }
        }
    }

    private final class Transfer: NSObject, URLSessionTaskDelegate {
        let progress: Progress

        init(_ progress: Progress) { self.progress = progress }

        func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
            progress.addChild(task.progress, withPendingUnitCount: 95)
        }
    }

    /// Download only after the user chooses the model. Publish the two files together.
    @concurrent
    func installEnglish(progress: Progress) async throws {
        guard downloadsEnglish else { throw Failure.unavailable }
        let plan = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: manifest))
        let files = FileManager.default
        let scratch = folder.deletingLastPathComponent().appending(path: UUID().uuidString)
        let ready = scratch.appending(path: "ready")
        try files.createDirectory(at: ready, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: scratch) }

        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        for (asset, ext) in [(plan.tokens, "txt"), (plan.weights, "safetensors")] {
            try Task.checkCancellation()
            guard asset.url.scheme == "https" else { throw Failure.unavailable }
            let transfer = ext == "safetensors" ? Transfer(progress) : nil
            let (temp, response) = try await session.download(from: asset.url, delegate: transfer)
            defer { try? files.removeItem(at: temp) }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.unavailable }
            try asset.verify(temp)
            try files.moveItem(at: temp, to: scratch.appending(path: "source.\(ext)"))
        }
        try Task.checkCancellation()
        let helper = Process()
        helper.executableURL = contents.appending(path: "MacOS/lipread")
        helper.arguments = ["--pack", scratch.appending(path: "source").path, ready.appending(path: "en").path]
        try helper.run()
        helper.waitUntilExit()
        try Task.checkCancellation()
        guard helper.terminationStatus == 0, Language.installed(in: ready) == [.english] else {
            throw Failure.conversion
        }
        if files.fileExists(atPath: folder.path) {
            _ = try files.replaceItemAt(folder, withItemAt: ready)
        } else {
            try files.moveItem(at: ready, to: folder)
        }
        progress.completedUnitCount = progress.totalUnitCount
    }
}
