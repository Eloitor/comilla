import Foundation
import Testing
@testable import Comilla

struct ModelFilesTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    @Test func onlyTheBetaBundleCanOfferSpanish() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let files = ModelFiles(contents: root, support: root.appending(path: "Support"))
        try FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
        try mockModels(in: files.folder)
        #expect(files.languages == [.english, .spanish])
        #expect(Language.spanish.title.contains("Beta"))
        try Data().write(to: root.appending(path: "Resources/English.json"))
        #expect(files.downloadsEnglish)
        #expect(files.languages.isEmpty)
        try FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
        try mockModels(in: files.folder)
        #expect(files.languages == [.english])
    }

    private func mockModels(in folder: URL) throws {
        for name in ["en.txt", "en.safetensors", "es.txt", "es.safetensors"] {
            try Data([1]).write(to: folder.appending(path: name))
        }
    }

    @Test func rejectsChangedDownloads() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let asset = ModelFiles.Asset(url: root, sha: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        try Data("abc".utf8).write(to: root)
        try asset.verify(root)
        try Data("abcd".utf8).write(to: root)
        #expect(throws: ModelFiles.Failure.checksum) { try asset.verify(root) }
    }

    @Test func requiresHTTPSBeforeAnyRequest() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let files = ModelFiles(contents: root, support: root.appending(path: "Support"))
        let asset = #"{"url":"http://example.test/no","sha":""}"#
        let plan = #"{"weights":\#(asset),"tokens":\#(asset)}"#
        try FileManager.default.createDirectory(at: root.appending(path: "Resources"), withIntermediateDirectories: true)
        try Data(plan.utf8).write(to: root.appending(path: "Resources/English.json"))
        await #expect(throws: ModelFiles.Failure.unavailable) {
            try await files.installEnglish(progress: Progress(totalUnitCount: 100))
        }
        #expect(files.languages.isEmpty)
        let parent = files.folder.deletingLastPathComponent()
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path).isEmpty)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["COMILLA_DOWNLOAD_TESTS"] == "1"))
    func installsEnglishFromPublishers() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let contents = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: ".build/dmg/Comilla.app/Contents")
        let files = ModelFiles(contents: contents, support: root)
        try #require(files.downloadsEnglish)
        let progress = Progress(totalUnitCount: 100)
        try await files.installEnglish(progress: progress)
        #expect(progress.fractionCompleted == 1)
        #expect(files.languages == [.english])
        #expect(try String(contentsOf: files.folder.appending(path: "en.txt"), encoding: .utf8).hasPrefix("<blank>\n<unk>\n"))
    }
}
