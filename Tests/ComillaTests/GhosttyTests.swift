import AppKit
import Testing
@testable import Comilla

// Opt in with COMILLA_GHOSTTY_TESTS=1 swift test --filter ghosttyIntegration.
// A fresh Ghostty process runs a raw byte reader instead of an interactive shell.
// Full-screen apps can turn on the Kitty keyboard protocol. Flags 0 leave it off.
// Never send text to an existing Ghostty process or request Accessibility access.
@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["COMILLA_GHOSTTY_TESTS"] == "1"),
      .serialized, arguments: [0, 1, 7])
func ghosttyIntegration(keyboardFlags: Int) async throws {
    try #require(AXIsProcessTrusted() && CGPreflightPostEventAccess())
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    let output = directory.appendingPathComponent("received")
    let reader = """
    import os, sys, tty
    tty.setraw(0)
    os.write(1, b'\\x1b[>' + sys.argv[2].encode() + b'u')
    with open(sys.argv[1], 'xb', buffering=0) as out:
        while True:
            data = os.read(0, 256)
            if not data: break
            out.write(data)
    """
    let script = directory.appendingPathComponent("reader.py")
    try reader.write(to: script, atomically: true, encoding: .utf8)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/Applications/Ghostty.app/Contents/MacOS/ghostty")
    process.arguments = ["--config-default-files=false", "--window-save-state=never",
                         "-e", "/usr/bin/python3", script.path, output.path, String(keyboardFlags)]
    process.standardError = FileHandle.nullDevice
    try process.run()
    defer { if process.isRunning { process.terminate() } }
    let pid = process.processIdentifier
    for _ in 0..<100 {
        if FileManager.default.fileExists(atPath: output.path) { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    try #require(process.isRunning && FileManager.default.fileExists(atPath: output.path))
    let app = try #require(NSRunningApplication(processIdentifier: pid))
    app.activate()
    for _ in 0..<50 {
        if app.isActive && AXTextElement.focused(in: AXUIElementCreateApplication(pid)) != nil { break }
        try await Task.sleep(for: .milliseconds(50))
    }
    let field = try #require(AXTextElement.focused(in: AXUIElementCreateApplication(pid)))
    #expect(field.isTerminalInput)
    let target = try #require(await TextTarget.capture(in: pid))
    try #require(process.isRunning)
    try #require(await target.insert("Buenos"))
    try #require(await target.insert("días"))
    #expect(!(await target.insert("\r")))
    try await Task.sleep(for: .milliseconds(500))
    // Flag 2 also reports each key release. Compare only the typed text.
    let received = String(decoding: try Data(contentsOf: output), as: UTF8.self)
    #expect(received.replacing(/\x1b\[[0-9;:]*:3u/, with: "") == "Buenos días")
}
