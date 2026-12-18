import ApplicationServices
import Carbon.HIToolbox
import Foundation
import Testing
@testable import SilentPrompt

// MARK: - Shortcut

/// Sends a synthetic hot key event through the real Carbon dispatch path.
/// This needs no Accessibility or Input Monitoring permission.
@discardableResult
private func sendHotKey(_ id: EventHotKeyID, kind: Int) -> OSStatus {
    var event: EventRef?
    let created = CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kind), 0, EventAttributes(kEventAttributeNone), &event)
    guard created == noErr, let event else { return created }
    defer { ReleaseEvent(event) }
    var id = id
    SetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        MemoryLayout<EventHotKeyID>.size,
        &id
    )
    return SendEventToEventTarget(event, GetApplicationEventTarget())
}

@MainActor
@Suite(.serialized)
struct ShortcutTests {
    @Test func registerAndUnregisterToggleState() throws {
        let shortcut = Shortcut()
        #expect(!shortcut.isRegistered)
        try shortcut.register {}
        #expect(shortcut.isRegistered)
        shortcut.unregister()
        shortcut.unregister()
        #expect(!shortcut.isRegistered)
    }

    @Test func pressTriggersOncePerPress() throws {
        var count = 0
        let registration = try HotKeyRegistration(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey)) { count += 1 }

        #expect(sendHotKey(registration.hotKeyID, kind: kEventHotKeyPressed) == noErr)
        #expect(count == 1)
        // A held key must not trigger again.
        sendHotKey(registration.hotKeyID, kind: kEventHotKeyPressed)
        #expect(count == 1)
        sendHotKey(registration.hotKeyID, kind: kEventHotKeyReleased)
        sendHotKey(registration.hotKeyID, kind: kEventHotKeyPressed)
        #expect(count == 2)
    }

    @Test func ignoresOtherHotKeys() throws {
        var count = 0
        let registration = try HotKeyRegistration(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey)) { count += 1 }
        let other = EventHotKeyID(signature: registration.hotKeyID.signature, id: registration.hotKeyID.id &+ 1000)
        #expect(sendHotKey(other, kind: kEventHotKeyPressed) == OSStatus(eventNotHandledErr))
        #expect(count == 0)
    }

    @Test func releasingRegistrationStopsEvents() throws {
        var count = 0
        var registration: HotKeyRegistration? = try HotKeyRegistration(
            keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey)
        ) { count += 1 }
        let id = registration!.hotKeyID
        registration = nil
        #expect(sendHotKey(id, kind: kEventHotKeyPressed) == OSStatus(eventNotHandledErr))
        #expect(count == 0)
    }

    @Test func actionCanUnregisterItself() throws {
        let shortcut = Shortcut()
        var count = 0
        try shortcut.register {
            count += 1
            shortcut.unregister()
        }
        let id = try #require(shortcut.hotKeyID)
        #expect(sendHotKey(id, kind: kEventHotKeyPressed) == noErr)
        #expect(count == 1)
        #expect(!shortcut.isRegistered)
        #expect(sendHotKey(id, kind: kEventHotKeyPressed) == OSStatus(eventNotHandledErr))
        #expect(count == 1)
    }

    @Test func registerAgainReplacesAction() throws {
        let shortcut = Shortcut()
        var calls: [String] = []
        try shortcut.register { calls.append("first") }
        let firstID = try #require(shortcut.hotKeyID)
        try shortcut.register { calls.append("second") }
        let secondID = try #require(shortcut.hotKeyID)
        sendHotKey(firstID, kind: kEventHotKeyPressed)
        sendHotKey(secondID, kind: kEventHotKeyPressed)
        #expect(calls == ["second"])
        shortcut.unregister()
    }
}

// MARK: - TextTarget with a fake element

@MainActor
private final class FakeElement: TextElement {
    var attributes: [String: String] = [:]
    var selection: CFRange?
    var settable: Set<String> = []
    /// When false, a write to AXSelectedText reports success but changes nothing.
    var appliesSelectedText = true
    var rejectsSelectedText = false
    var writes: [String] = []
    let processID: pid_t? = 42

    init(value: String = "", selection: CFRange? = nil) {
        attributes[kAXRoleAttribute] = kAXTextFieldRole
        attributes[kAXValueAttribute] = value
        self.selection = selection ?? CFRange(location: value.utf16.count, length: 0)
        settable = [kAXSelectedTextAttribute, kAXValueAttribute, kAXSelectedTextRangeAttribute]
    }

    func string(_ attribute: String) -> String? {
        if attribute == kAXSelectedTextAttribute, let value = attributes[kAXValueAttribute], let selection {
            let utf16 = Array(value.utf16)
            return String(decoding: utf16[selection.location..<(selection.location + selection.length)], as: UTF16.self)
        }
        return attributes[attribute]
    }

    func range(_ attribute: String) -> CFRange? {
        attribute == kAXSelectedTextRangeAttribute ? selection : nil
    }

    func isSettable(_ attribute: String) -> Bool { settable.contains(attribute) }

    func set(_ attribute: String, string: String) -> Bool {
        guard settable.contains(attribute) else { return false }
        writes.append(attribute)
        if attribute == kAXSelectedTextAttribute {
            if rejectsSelectedText { return false }
            guard appliesSelectedText else { return true }
            let edit = TextTarget.replacing(selection!, in: attributes[kAXValueAttribute] ?? "", with: string)!
            attributes[kAXValueAttribute] = edit.value
            selection = CFRange(location: edit.caret, length: 0)
            return true
        }
        attributes[attribute] = string
        return true
    }

    func set(_ attribute: String, range: CFRange) -> Bool {
        guard attribute == kAXSelectedTextRangeAttribute else { return false }
        selection = range
        return true
    }

    func isSameElement(as other: any TextElement) -> Bool { other === self }
}

@MainActor
private func makeTarget(
    _ element: FakeElement,
    focus: (() -> (any TextElement)?)? = nil,
    secureInput: Bool = false
) -> TextTarget {
    TextTarget(
        element: element,
        currentFocus: focus ?? { element },
        secureInputEnabled: { secureInput },
        settleDelays: [0.001]
    )
}

@MainActor
struct TextTargetTests {
    @Test func capturesWebFieldThatAppearsAfterFirstRequest() async {
        let field = FakeElement()
        var requests = 0
        let target = await TextTarget.capture {
            requests += 1
            return requests == 1 ? nil : field
        }
        #expect(target?.insert("Ready") == true)
        #expect(field.attributes[kAXValueAttribute] == "Ready")
    }

    @Test func prefersSelectedTextAndReplacesSelection() {
        let field = FakeElement(value: "Hello there", selection: CFRange(location: 6, length: 5))
        #expect(makeTarget(field).insert("world"))
        #expect(field.attributes[kAXValueAttribute] == "Hello world")
        #expect(field.writes == [kAXSelectedTextAttribute])
    }

    @Test func consecutivePhrasesHaveOneSpace() {
        for selectedText in [true, false] {
            let field = FakeElement()
            if !selectedText { field.settable.remove(kAXSelectedTextAttribute) }
            #expect(makeTarget(field).insert("Come in."))
            #expect(makeTarget(field).insert("¿Qué tal?"))
            #expect(field.attributes[kAXValueAttribute] == "Come in. ¿Qué tal?")
            let spaced = FakeElement(value: "Hola ")
            if !selectedText { spaced.settable.remove(kAXSelectedTextAttribute) }
            #expect(makeTarget(spaced).insert("mundo"))
            #expect(spaced.attributes[kAXValueAttribute] == "Hola mundo")
        }
    }

    @Test func fallsBackToValueWhenSelectedTextIsNotSettable() {
        let field = FakeElement(value: "a👋b", selection: CFRange(location: 3, length: 0))
        field.settable.remove(kAXSelectedTextAttribute)
        #expect(makeTarget(field).insert("Ü"))
        #expect(field.attributes[kAXValueAttribute] == "a👋Üb")
        #expect(field.selection?.location == 4)
        #expect(field.writes == [kAXValueAttribute])
    }

    @Test func fallsBackToValueWhenSelectedTextWriteFails() {
        let field = FakeElement(value: "ab", selection: CFRange(location: 1, length: 0))
        field.rejectsSelectedText = true
        #expect(makeTarget(field).insert("-"))
        #expect(field.attributes[kAXValueAttribute] == "a-b")
    }

    @Test func reportsFailureWithoutSecondWriteWhenAppIgnoresSelectedText() {
        let field = FakeElement(value: "ab")
        field.appliesSelectedText = false
        #expect(!makeTarget(field).insert("x"))
        #expect(field.attributes[kAXValueAttribute] == "ab")
        #expect(field.writes == [kAXSelectedTextAttribute])
    }

    @Test func rejectsSecureFields() {
        let byRole = FakeElement()
        byRole.attributes[kAXRoleAttribute] = kAXSecureTextFieldSubrole
        let bySubrole = FakeElement()
        bySubrole.attributes[kAXSubroleAttribute] = kAXSecureTextFieldSubrole
        for field in [byRole, bySubrole] {
            #expect(!makeTarget(field).insert("secret"))
            #expect(field.writes.isEmpty)
        }
    }

    @Test func rejectsWhenSecureInputIsOn() {
        let field = FakeElement()
        #expect(!makeTarget(field, secureInput: true).insert("x"))
        #expect(field.writes.isEmpty)
    }

    @Test func rejectsMovedCursorForBothInsertionMethods() {
        for selectedText in [true, false] {
            let field = FakeElement(value: "abcd")
            if !selectedText { field.settable.remove(kAXSelectedTextAttribute) }
            let target = makeTarget(field)
            field.selection = CFRange(location: 0, length: 1)
            #expect(!target.insert("x"))
            #expect(field.writes.isEmpty)
        }
    }

    @Test func doesNotOverwriteRichTextWhenSelectionIsReadOnly() {
        let field = FakeElement(value: "title")
        field.attributes[kAXRoleAttribute] = kAXTextAreaRole
        field.settable.remove(kAXSelectedTextAttribute)
        #expect(!makeTarget(field).insert("x"))
        #expect(field.writes.isEmpty)
    }

    @Test func rejectsChangedOrMissingFocus() {
        let field = FakeElement()
        let other = FakeElement()
        #expect(!makeTarget(field, focus: { other }).insert("x"))
        #expect(!makeTarget(field, focus: { nil }).insert("x"))
        #expect(field.writes.isEmpty && other.writes.isEmpty)
    }

    @Test func rejectsReadOnlyElementsAndEmptyText() {
        let readOnly = FakeElement(value: "label")
        readOnly.settable = []
        #expect(!makeTarget(readOnly).isUsable(readOnly))
        #expect(!makeTarget(readOnly).insert("x"))

        let field = FakeElement()
        #expect(!makeTarget(field).insert(""))
        #expect(field.writes.isEmpty)
    }

    @Test func rejectsControlCharactersForBothInsertionMethods() {
        for selectedText in [true, false] {
            let field = FakeElement()
            if !selectedText { field.settable.remove(kAXSelectedTextAttribute) }
            for text in ["send\r", "send\n", "tab\t", "escape\u{1B}"] {
                #expect(!makeTarget(field).insert(text))
            }
            #expect(field.writes.isEmpty)
        }
    }

    @Test func replacingUsesUTF16Offsets() {
        #expect(TextTarget.replacing(CFRange(location: 2, length: 0), in: "👋", with: "x")?.value == "👋x")
        #expect(TextTarget.replacing(CFRange(location: 0, length: 2), in: "👋!", with: "hi")?.value == "hi!")
        #expect(TextTarget.replacing(CFRange(location: 0, length: 2), in: "👋!", with: "hi")?.caret == 2)
        // Half of a surrogate pair and out-of-range values are refused.
        #expect(TextTarget.replacing(CFRange(location: 1, length: 0), in: "👋", with: "x") == nil)
        #expect(TextTarget.replacing(CFRange(location: 3, length: 0), in: "ab", with: "x") == nil)
        #expect(TextTarget.replacing(CFRange(location: -1, length: 0), in: "ab", with: "x") == nil)
    }
}

// MARK: - Real Accessibility against an isolated scratch app

/// Opt-in: it compiles and opens a small window for a few seconds. It reads the
/// scratch app's own focus, so it does not need to take keyboard focus.
/// Run with `SILENT_PROMPT_AX_TESTS=1 swift test`. It needs Accessibility access
/// for the test runner and changes no TCC settings.
private nonisolated let axTestsEnabled = ProcessInfo.processInfo.environment["SILENT_PROMPT_AX_TESTS"] == "1"

private let scratchAppSource = """
import AppKit
let secure = CommandLine.arguments.dropFirst().first == "secure"
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 320, height: 80),
                      styleMask: [.titled], backing: .buffered, defer: false)
let field = secure ? NSSecureTextField(frame: NSRect(x: 20, y: 25, width: 280, height: 24))
                   : NSTextField(frame: NSRect(x: 20, y: 25, width: 280, height: 24))
field.stringValue = "Hello there"
window.contentView?.addSubview(field)
// A second plain field in the same window. Cocoa shares one field editor
// between them, so this checks that a focus move is still detected.
let other = NSTextField(frame: NSRect(x: 20, y: 50, width: 280, height: 24))
other.stringValue = "Other"
window.contentView?.addSubview(other)
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(field)
field.currentEditor()?.selectedRange = NSRange(location: 6, length: 5)
app.run()
"""

@MainActor
@Suite(.serialized, .enabled(if: axTestsEnabled && AXIsProcessTrusted()))
struct TextTargetAccessibilityTests {
    private static func buildScratchApp() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("silent-prompt-ax-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let source = dir.appendingPathComponent("main.swift")
        let binary = dir.appendingPathComponent("ScratchField")
        try scratchAppSource.write(to: source, atomically: true, encoding: .utf8)
        let swiftc = Process()
        swiftc.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        swiftc.arguments = ["swiftc", source.path, "-o", binary.path]
        try swiftc.run()
        swiftc.waitUntilExit()
        try #require(swiftc.terminationStatus == 0)
        return binary
    }

    /// Launches the scratch app and returns a focus source for its own focused element.
    private static func launch(_ binary: URL, _ arguments: [String]) async throws -> (Process, () -> (any TextElement)?) {
        let process = Process()
        process.executableURL = binary
        process.arguments = arguments
        try process.run()
        let app = AXUIElementCreateApplication(process.processIdentifier)
        let focus: () -> (any TextElement)? = { AXTextElement.focused(in: app) }
        for _ in 0..<50 where focus()?.string(kAXRoleAttribute) == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        return (process, focus)
    }

    private static func child(of process: Process, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        let app = AXUIElementCreateApplication(process.processIdentifier)
        guard AXUIElementCopyAttributeValue(app, attribute as CFString, &value) == .success else { return nil }
        return (value as! AXUIElement)
    }

    private static func children(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else { return nil }
        return value as? [AXUIElement]
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    @Test func insertsIntoFocusedFieldAndRejectsSecureField() async throws {
        let binary = try Self.buildScratchApp()
        defer { try? FileManager.default.removeItem(at: binary.deletingLastPathComponent()) }

        let (plain, focus) = try await Self.launch(binary, [])
        defer { plain.terminate() }
        let target = try #require(await TextTarget.capture(using: focus))
        #expect(target.insert("world"))
        let value = focus()?.string(kAXValueAttribute)
        #expect(value == "Hello world", "got \(String(describing: value))")
        let append = try #require(await TextTarget.capture(using: focus))
        #expect(append.insert("¿Qué tal?"))
        #expect(focus()?.string(kAXValueAttribute) == "Hello world ¿Qué tal?")

        // Move focus to the sibling field. The captured target must refuse.
        let window = try #require(Self.child(of: plain, kAXFocusedWindowAttribute))
        let children = try #require(Self.children(of: window))
        let sibling = try #require(children.first { Self.string($0, kAXValueAttribute) == "Other" })
        #expect(AXUIElementSetAttributeValue(sibling, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success)
        #expect(focus()?.string(kAXValueAttribute) == "Other")
        #expect(!target.insert("again"))
        #expect(Self.string(sibling, kAXValueAttribute) == "Other")

        plain.terminate()
        plain.waitUntilExit()
        // The original app is gone, so an insert must fail.
        #expect(!target.insert("again"))

        let (secure, secureFocus) = try await Self.launch(binary, ["secure"])
        defer { secure.terminate() }
        #expect(secureFocus()?.string(kAXSubroleAttribute) == kAXSecureTextFieldSubrole)
        #expect(await TextTarget.capture(using: secureFocus) == nil)
    }
}
