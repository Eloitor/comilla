import Foundation

nonisolated enum Language: String, CaseIterable {
    case english = "en"
    case spanish = "es"

    var title: String { self == .english ? "English" : "Español" }

    func format(_ output: String) -> String {
        var words = output.split(whereSeparator: \.isWhitespace).map { $0.lowercased() }
        guard !words.isEmpty else { return "" }
        if self == .english {
            for i in words.indices where words[i] == "i" || words[i].hasPrefix("i'") {
                words[i].replaceSubrange(words[i].startIndex...words[i].startIndex, with: "I")
            }
        }
        let text = words.joined(separator: " ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// Convert camera timestamps to the 25 fps input that both models expect.
nonisolated struct Recording {
    private var clips: [[MouthFrame]] = []
    private var previous: MouthFrame?
    private var nextTime = 0.0

    mutating func append(_ frame: MouthFrame) {
        guard frame.time.isFinite, frame.openness.isFinite,
              frame.pixels.count == MouthFrame.side * MouthFrame.side else { return }
        defer { previous = frame }
        guard let previous, frame.time > previous.time, frame.time - previous.time < 0.32 else {
            clips.append([frame])
            nextTime = frame.time + 0.04
            return
        }
        while nextTime <= frame.time + 0.0001 {
            let nearest = nextTime - previous.time < frame.time - nextTime ? previous : frame
            clips[clips.count - 1].append(nearest)
            nextTime += 0.04
        }
    }

    /// Keep a little context before and after each bout of motion. A stationary
    /// face can otherwise cause the decoder to predict words from silence.
    func sequences() -> [Data] {
        clips.flatMap { frames -> [Data] in
            guard frames.count >= 10 else { return [] }
            var ranges = [Range<Int>]()
            for i in 0...(frames.count - 6) {
                let gaps = frames[i..<(i + 6)].map(\.openness).sorted()
                guard gaps[4] - gaps[1] > 0.043 else { continue }
                var start = max(0, i - 4)
                if let last = ranges.last, last.upperBound + 5 >= start {
                    start = last.lowerBound
                    ranges.removeLast()
                }
                ranges.append(start..<min(frames.count, i + 10))
            }
            var result: [Data] = []
            for range in ranges where range.count >= 10 {
                var start = range.lowerBound
                while start < range.upperBound {
                    var end = range.upperBound
                    if end - start > 250 {
                        // Split long utterances near closed lips. Avoid a tiny final segment.
                        let region = (start + 160)..<min(start + 250, end - 25)
                        end = region.min { frames[$0].openness < frames[$1].openness } ?? end
                    }
                    var bytes = Data(capacity: (end - start) * MouthFrame.side * MouthFrame.side)
                    for frame in frames[start..<end] { bytes.append(frame.pixels) }
                    result.append(bytes)
                    start = end
                }
            }
            return result
        }
    }
}
