import Foundation

nonisolated struct Recognizer: Sendable {
    enum Failure: Error { case noMotion, noWords, noMatch, tooLong, engine }
    let contents: URL

    init(contents: URL = Bundle.main.bundleURL.appending(path: "Contents")) {
        self.contents = contents
    }

    @concurrent
    func transcribe(_ recording: Recording, language: Language, phrases: Phrases? = nil) async throws -> String {
        var segments = recording.sequences()
        guard !segments.isEmpty else { throw Failure.noMotion }
        let model = contents.appending(path: "Resources/Models/\(language.rawValue)")
        let process = Process()
        let input = Pipe(), output = Pipe()
        process.executableURL = contents.appending(path: "MacOS/lipread")
        var header = Data()
        if let phrases, phrases.enabled {
            guard phrases.language == language else { throw Failure.noMatch }
            // Treat a pause inside a phrase as part of one utterance.
            guard segments.reduce(0, { $0 + $1.count }) <= 250 * MouthFrame.side * MouthFrame.side
            else { throw Failure.tooLong }
            segments = [Data(segments.joined())]
            header = try phrases.header(vocabulary: model.appendingPathExtension("txt"))
        }
        process.arguments = header.isEmpty ? [model.path] : [model.path, "--phrases"]
        process.standardInput = input
        process.standardOutput = output
        let writer = input.fileHandleForWriting
        _ = fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1)
        try Task.checkCancellation()
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + Double(segments.count) * 20 + 15, execute: timeout)
        defer {
            timeout.cancel()
            try? writer.close()
            if process.isRunning { process.terminate() }
        }

        return try await withTaskCancellationHandler {
            var words = [String]()
            if !header.isEmpty { try writer.write(contentsOf: header) }
            for segment in segments {
                try Task.checkCancellation()
                var count = UInt32(segment.count / (MouthFrame.side * MouthFrame.side)).littleEndian
                try writer.write(contentsOf: withUnsafeBytes(of: &count) { Data($0) })
                try writer.write(contentsOf: segment)
                var line = Data()
                while line.last != 10 {
                    let bytes = output.fileHandleForReading.availableData
                    guard !bytes.isEmpty, line.count < 65536 else { throw Failure.engine }
                    line.append(bytes)
                }
                words.append(String(decoding: line, as: UTF8.self))
            }
            try writer.close()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw Failure.engine }
            if let phrases, phrases.enabled {
                guard let line = words.first, let i = Int(line.trimmingCharacters(in: .newlines)),
                      phrases.lines.indices.contains(i) else { throw Failure.noMatch }
                return phrases.lines[i]
            }
            let text = language.format(words.joined(separator: " "))
            guard !text.isEmpty else { throw Failure.noWords }
            return text
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }
}
