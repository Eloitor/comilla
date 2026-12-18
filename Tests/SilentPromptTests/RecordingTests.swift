import Foundation
import Testing
@testable import SilentPrompt

struct RecordingTests {
    private func sample(_ i: Int, fps: Double = 25, still: Bool = false) -> MouthFrame {
        let moving = !still && i % 6 < 3
        return MouthFrame(time: Double(i) / fps, pixels: Data(repeating: moving ? 255 : 0, count: 7744),
                          openness: moving ? 0.3 : 0.05)
    }

    @Test func noSpeech() {
        var recording = Recording()
        #expect(recording.sequences().isEmpty)
        for i in 0..<90 { recording.append(sample(i, still: i != 20)) }
        #expect(recording.sequences().isEmpty)
    }

    @Test func rateConversion() {
        var recording = Recording()
        for i in 0..<60 { recording.append(sample(i, fps: 30)) }
        #expect(recording.sequences().map(\.count) == [50 * 7744])
    }

    @Test func gapDoesNotStretchMissingFrames() {
        var recording = Recording()
        for i in 0..<40 { recording.append(sample(i)) }
        for i in 100..<140 { recording.append(sample(i)) }
        #expect(recording.sequences().map(\.count) == [40 * 7744, 40 * 7744])
    }

    @Test func quietEdgesAndLongSilence() {
        var recording = Recording()
        for i in 0..<300 {
            let talk = (50..<100).contains(i) || (200..<250).contains(i)
            recording.append(sample(i, still: !talk))
        }
        let sizes = recording.sequences().map { $0.count / 7744 }
        #expect(sizes.count == 2)
        #expect(sizes.allSatisfy { (50...70).contains($0) })
    }

    @Test func longClipSplitsWithoutDroppingFrames() {
        var recording = Recording()
        for i in 0..<640 { recording.append(sample(i)) }
        let sizes = recording.sequences().map { $0.count / 7744 }
        #expect(sizes.reduce(0, +) == 640)
        #expect(sizes.allSatisfy { (25...250).contains($0) })
    }

    @Test func words() {
        #expect(Language.english.format("   WHEN I SAID\n I'M HERE  ") == "When I said I'm here")
        #expect(Language.spanish.format("  mañana en españa\n") == "Mañana en españa")
        #expect(Language.spanish.format("  ") == "")
    }

    @Test func noMotionNeedsNoModel() async {
        await #expect(throws: Recognizer.Failure.noMotion) {
            _ = try await Recognizer().transcribe(Recording(), language: .english)
        }
    }
}
