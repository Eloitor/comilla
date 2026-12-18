import AVFoundation
import Foundation
import Testing
@testable import Comilla

@MainActor
struct SetupTests {
    @Test func pickerRequiresBothFilesAndSelectsTheInstalledLanguage() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("token".utf8).write(to: folder.appending(path: "es.txt"))
        try Data().write(to: folder.appending(path: "es.safetensors"))
        #expect(Language.installed(in: folder).isEmpty)
        try Data([1]).write(to: folder.appending(path: "es.safetensors"))
        let state = Dictation(languages: Language.installed(in: folder))
        #expect(state.languages == [.spanish])
        #expect(state.language == .spanish && state.phrases.language == .spanish)
        try Data([1]).write(to: folder.appending(path: "en.safetensors"))
        #expect(Language.installed(in: folder) == [.spanish])
        try Data("hello".utf8).write(to: folder.appending(path: "en.txt"))
        #expect(Language.installed(in: folder) == [.english, .spanish])
    }

    @Test(arguments: [AVAuthorizationStatus.notDetermined, .denied, .restricted])
    func cameraComesFirst(status: AVAuthorizationStatus) {
        #expect(SetupStep.first(camera: status, typing: false) == .camera)
        #expect(SetupStep.first(camera: status, typing: true) == .camera)
    }

    @Test func upgradeOnlyShowsAMissingPermission() {
        #expect(SetupStep.first(camera: .authorized, typing: false) == .typing)
        #expect(SetupStep.first(camera: .authorized, typing: true) == nil)
    }

    @Test func permissionChangesDoNotStartRecording() {
        let state = Dictation()
        state.updateAccess(camera: .notDetermined, typing: false)
        state.setup = .camera
        state.updateAccess(camera: .denied, typing: false)
        #expect(state.cameraBlocked && state.setup == .camera)
        state.updateAccess(camera: .authorized, typing: false)
        #expect(!state.cameraBlocked && state.setup == .typing)
        state.setup = .repair
        state.updateAccess(camera: .authorized, typing: false)
        #expect(state.setup == .repair)
        state.updateAccess(camera: .authorized, typing: true)
        #expect(state.setup == .practice)
        #expect(state.phase == .idle)
        state.updateAccess(camera: .authorized, typing: false)
        #expect(state.setup == .typing)
        state.updateAccess(camera: .denied, typing: true)
        #expect(state.setup == .camera)
        #expect(state.phase == .idle)
    }

    @Test func cameraGrantSkipsTypingWhenAlreadyAllowed() {
        let state = Dictation()
        state.updateAccess(camera: .notDetermined, typing: true)
        state.setup = .camera
        state.updateAccess(camera: .authorized, typing: true)
        #expect(state.setup == .practice)
        state.updateAccess(camera: .restricted, typing: true)
        #expect(state.setup == .camera)
    }

    @Test func skipPersistsButSetupCanReopen() throws {
        let suite = "ComillaTest.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = Dictation()
        state.setup = .camera
        state.finishSetup(defaults: defaults)
        #expect(defaults.bool(forKey: "completedSetup"))
        let next = Dictation()
        next.prepareSetup(defaults: defaults)
        #expect(next.setup == nil)
        var opened = false
        next.openWindow = { opened = true }
        next.showSetup(.camera)
        #expect(opened && next.setup == .camera)
        #expect(next.phase == .idle)
    }

    @Test func shortcutWorksWhileSetupIsOpen() {
        let state = Dictation()
        state.setup = .typing
        var opened = false
        state.openWindow = { opened = true }
        state.toggle()
        #expect(state.setup == nil && state.phase == .starting)
        state.showSetup(.camera)
        #expect(!opened && state.setup == nil)
        state.cancel()
    }
}
