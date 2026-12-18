import AppKit
import AVFoundation
import Observation

@Observable
final class Dictation {
    enum Phase: Equatable {
        case idle, starting, recording, reading, inserted, review, problem(String)

        var active: Bool { self == .starting || self == .recording || self == .reading }
    }

    var language: Language {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "language")
            phrases = Phrases(language)
        }
    }
    private(set) var phrases: Phrases
    var editingPhrases = false

    init() {
        let selected = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .english
        language = selected
        phrases = Phrases(selected)
    }

    func save(_ list: Phrases) {
        list.save()
        phrases = list
    }

    var autoInsert = !UserDefaults.standard.bool(forKey: "reviewOnly") {
        didSet { UserDefaults.standard.set(!autoInsert, forKey: "reviewOnly") }
    }

    private(set) var phase = Phase.idle {
        didSet { if phase != oldValue { changed() } }
    }
    private(set) var preview: CGImage?
    private(set) var seconds = 0
    private(set) var hasAccess = AXIsProcessTrusted()
    private(set) var cameraBlocked = false
    private(set) var shortcutEnabled = false
    private(set) var shortcutConflict = false
    var transcript = ""
    var changed: () -> Void = {}
    var openWindow: () -> Void = {}

    @ObservationIgnored private let shortcut = Shortcut()
    @ObservationIgnored private let camera = Camera()
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var recording = Recording()
    @ObservationIgnored private var target: TextTarget?
    @ObservationIgnored private var lastPreview = -Double.infinity
    @ObservationIgnored private var lastFrame = ContinuousClock.now
    @ObservationIgnored private var lastFace = ContinuousClock.now

    var mode: String { phrases.enabled ? "\(language.title)  ·  Phrases" : language.title }

    var status: String {
        switch phase {
        case .idle: "Ready to dictate"
        case .starting: "Starting camera…"
        case .recording: preview == nil ? "Face the camera" : "Reading lips"
        case .reading: "Writing text…"
        case .inserted: "Text inserted"
        case .review: "Text ready to copy"
        case .problem(let message): message
        }
    }

    func refreshAccess() {
        hasAccess = AXIsProcessTrusted()
        let access = AVCaptureDevice.authorizationStatus(for: .video)
        cameraBlocked = access == .denied || access == .restricted
    }

    func setShortcut(_ enabled: Bool) {
        shortcutConflict = false
        if enabled {
            do {
                try shortcut.register { [weak self] in self?.toggle() }
            } catch {
                shortcutConflict = true
            }
        } else {
            shortcut.unregister()
        }
        shortcutEnabled = shortcut.isRegistered
        UserDefaults.standard.set(!enabled, forKey: "shortcutOff")
    }

    func toggle() {
        guard !editingPhrases else { return }
        switch phase {
        case .starting: cancel()
        case .recording: stop()
        case .reading: break
        default: start()
        }
    }

    private func start() {
        refreshAccess()
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        target = nil
        recording = Recording()
        lastPreview = -.infinity
        seconds = 0
        transcript = ""
        phase = .starting
        work = Task { [self] in
            if autoInsert, hasAccess, let pid, pid != ProcessInfo.processInfo.processIdentifier {
                let field = await TextTarget.capture(in: pid)
                guard !Task.isCancelled else { return }
                target = field
            }
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard !Task.isCancelled else { return }
            refreshAccess()
            guard allowed else {
                cancel(with: .problem("Allow camera access"))
                return
            }
            do {
                try await camera.start { [weak self] frame in self?.receive(frame) }
                guard !Task.isCancelled else { return }
                phase = .recording
                watchCamera()
            } catch {
                if !Task.isCancelled { cancel(with: .problem("Camera unavailable")) }
            }
        }
    }

    private func watchCamera() {
        lastFace = .now
        lastFrame = .now
        let start = ContinuousClock.now
        timer = Task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                seconds = Int(start.duration(to: .now).components.seconds)
                if lastFrame.duration(to: .now) > .seconds(4) {
                    cancel(with: .problem("Camera disconnected"))
                    return
                }
                if lastFace.duration(to: .now) > .seconds(12) {
                    cancel(with: .problem("Face not visible"))
                    return
                }
                if seconds >= 120 { stop(); return }
            }
        }
    }

    private func receive(_ frame: MouthFrame?) {
        guard phase == .recording || phase == .starting else { return }
        lastFrame = .now
        guard let frame else {
            if lastFace.duration(to: .now) > .milliseconds(200) { preview = nil }
            return
        }
        lastFace = .now
        recording.append(frame)
        guard frame.time - lastPreview >= 0.08,
              let source = CGDataProvider(data: frame.pixels as CFData) else { return }
        lastPreview = frame.time
        preview = CGImage(
            width: MouthFrame.side, height: MouthFrame.side, bitsPerComponent: 8, bitsPerPixel: 8,
            bytesPerRow: MouthFrame.side, space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: [], provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }

    private func stop() {
        guard phase == .recording else { return }
        timer?.cancel()
        preview = nil
        phase = .reading
        let sample = recording
        recording = Recording()
        work = Task {
            await camera.stop()
            guard !Task.isCancelled else { return }
            do {
                let text = try await Recognizer().transcribe(sample, language: language, phrases: phrases)
                try Task.checkCancellation()
                transcript = text
                let inserted = AXIsProcessTrusted() && target?.insert(text) == true
                target = nil
                phase = inserted ? .inserted : .review
            } catch {
                guard !Task.isCancelled else { return }
                target = nil
                switch error {
                case Recognizer.Failure.noMotion: phase = .problem("No lip movement")
                case Recognizer.Failure.noWords: phase = .problem("No words recognized")
                case Recognizer.Failure.noMatch: phase = .problem("No clear phrase match")
                case Recognizer.Failure.tooLong: phase = .problem("Try a shorter phrase")
                default: phase = .problem("Couldn’t read this clip")
                }
            }
        }
    }

    func cancel(with reason: Phase = .idle) {
        work?.cancel()
        timer?.cancel()
        recording = Recording()
        preview = nil
        target = nil
        phase = reason
        Task { await camera.stop() }
    }

    func clear() {
        transcript = ""
        phase = .idle
    }

    func requestInsertion() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openSettings("Accessibility")
    }

    func openSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
