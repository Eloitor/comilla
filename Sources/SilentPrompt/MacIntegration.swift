import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

// MARK: - Global shortcut

enum ShortcutError: Error, Equatable {
    case installHandlerFailed(OSStatus)
    case registerFailed(OSStatus)
}

/// A global Cmd+P toggle that uses a Carbon hot key.
///
/// The action runs once for each key press. Holding the keys does not repeat it.
/// While the shortcut is registered, other apps do not get Cmd+P (Print).
/// Call `unregister()` to give Cmd+P back to the system.
@MainActor
final class Shortcut {
    private var registration: HotKeyRegistration?

    init() {}

    var isRegistered: Bool { registration != nil }

    var hotKeyID: EventHotKeyID? { registration?.hotKeyID }

    /// Registers Cmd+P. A second call replaces the earlier action.
    func register(_ action: @escaping @MainActor () -> Void) throws {
        unregister()
        registration = try HotKeyRegistration(
            keyCode: UInt32(kVK_ANSI_P),
            modifiers: UInt32(cmdKey),
            action: action
        )
    }

    /// Releases Cmd+P. It is safe to call this more than once.
    func unregister() {
        registration = nil
    }
}

/// Owns one Carbon hot key and its event handler. Deinit releases both.
final class HotKeyRegistration {
    nonisolated static let signature: OSType = 0x534C_5052 // "SLPR"
    private static var nextID: UInt32 = 1

    let hotKeyID: EventHotKeyID
    private let action: @MainActor () -> Void
    private var isPressed = false
    private nonisolated(unsafe) var handlerRef: EventHandlerRef?
    private nonisolated(unsafe) var hotKeyRef: EventHotKeyRef?

    init(keyCode: UInt32, modifiers: UInt32, action: @escaping @MainActor () -> Void) throws {
        hotKeyID = EventHotKeyID(signature: Self.signature, id: Self.nextID)
        Self.nextID &+= 1
        self.action = action

        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            eventTypes.count,
            &eventTypes,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
        guard installStatus == noErr else {
            throw ShortcutError.installHandlerFailed(installStatus)
        }

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            OptionBits(0),
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            // Deinit does not run when init throws, so clean up here.
            if let handlerRef { RemoveEventHandler(handlerRef) }
            handlerRef = nil
            throw ShortcutError.registerFailed(registerStatus)
        }
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }

    /// Returns `noErr` when the event belongs to this hot key.
    func handle(id: EventHotKeyID, kind: UInt32) -> OSStatus {
        guard id.signature == hotKeyID.signature, id.id == hotKeyID.id else {
            return OSStatus(eventNotHandledErr)
        }
        switch Int(kind) {
        case kEventHotKeyPressed:
            guard !isPressed else { return noErr }
            isPressed = true
            action()
        case kEventHotKeyReleased:
            isPressed = false
        default:
            return OSStatus(eventNotHandledErr)
        }
        return noErr
    }
}

/// Carbon sends hot key events on the main thread through the application event target.
private nonisolated let hotKeyEventHandler: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var id = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &id
    )
    guard status == noErr else { return OSStatus(eventNotHandledErr) }
    let kind = GetEventKind(event)
    let address = UInt(bitPattern: userData)
    return MainActor.assumeIsolated {
        guard let pointer = UnsafeRawPointer(bitPattern: address) else { return OSStatus(eventNotHandledErr) }
        let registration = Unmanaged<HotKeyRegistration>.fromOpaque(pointer).takeUnretainedValue()
        return registration.handle(id: id, kind: kind)
    }
}

// MARK: - Text insertion

/// The minimum Accessibility surface that `TextTarget` needs. Tests use a fake.
@MainActor
protocol TextElement: AnyObject {
    var processID: pid_t? { get }
    func string(_ attribute: String) -> String?
    func range(_ attribute: String) -> CFRange?
    func isSettable(_ attribute: String) -> Bool
    func set(_ attribute: String, string: String) -> Bool
    func set(_ attribute: String, range: CFRange) -> Bool
    func isSameElement(as other: any TextElement) -> Bool
}

private extension TextElement {
    var selectionRange: NSRange? {
        range(kAXSelectedTextRangeAttribute).map { NSRange(location: $0.location, length: $0.length) }
    }
}

/// The text field that had keyboard focus when dictation started.
///
/// `insert(_:)` writes only into that same field and can run once for each
/// chunk of a dictation. Each write must leave the caret where the target
/// expects it, so a later chunk goes directly after the earlier one. When the
/// user moves the caret or focus, it refuses. It refuses secure fields and
/// never writes to the clipboard.
/// The caller must check Accessibility permission and handle a `false` result.
@MainActor
final class TextTarget {
    private let element: any TextElement
    private let currentFocus: () -> (any TextElement)?
    private let secureInputEnabled: () -> Bool
    private let settleDelays: [Duration]
    /// The selection that the next insertion must find.
    private var expectedSelection: NSRange?
    // Some editors expose a caret but omit the field value.
    private var lastTypedCharacter: Character?
    /// Pause further writes until the editor confirms the previous one.
    private var isStopped = false

    init(
        element: any TextElement,
        currentFocus: @escaping () -> (any TextElement)?,
        secureInputEnabled: @escaping () -> Bool,
        settleDelays: [Duration] = [.milliseconds(10), .milliseconds(20), .milliseconds(50), .milliseconds(120)]
    ) {
        self.element = element
        self.currentFocus = currentFocus
        self.secureInputEnabled = secureInputEnabled
        self.settleDelays = settleDelays
        expectedSelection = element.selectionRange
    }

    /// Captures the focused editable text element. Returns nil when there is no
    /// such element, when it is secure, or when Accessibility access is missing.
    static func capture(in pid: pid_t) async -> TextTarget? {
        await capture {
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return nil }
            return AXTextElement.focused()
        }
    }

    static func capture(
        secureInputEnabled: @escaping () -> Bool = { IsSecureEventInputEnabled() },
        using focus: @escaping () -> (any TextElement)?
    ) async -> TextTarget? {
        var element = focus()
        if element == nil {
            // WebKit can build its Accessibility tree after the first request.
            do { try await Task.sleep(for: .milliseconds(50)) } catch { return nil }
            element = focus()
        }
        guard let element else { return nil }
        let target = TextTarget(element: element, currentFocus: focus, secureInputEnabled: secureInputEnabled)
        guard target.isUsable(element) else { return nil }
        return target
    }

    /// Inserts `text` at the selection of the captured field. It replaces the
    /// selected text, if any. At a caret it adds the spaces that separate words.
    /// Returns true only when the insertion happened.
    func insert(_ transcript: String) async -> Bool {
        guard !isStopped, !transcript.isEmpty,
              transcript.rangeOfCharacter(from: .controlCharacters) == nil, stillFocused()
        else { return false }
        let before = element.string(kAXValueAttribute)
        let text = Self.spaced(transcript, in: before, at: expectedSelection, after: lastTypedCharacter)
        // Do not fall back after a reported success: a late update could insert the text twice.
        if element.isSettable(kAXSelectedTextAttribute), element.set(kAXSelectedTextAttribute, string: text) {
            return await confirm(text, replacing: expectedSelection, in: before)
        }
        guard let before, stillFocused(), element.string(kAXValueAttribute) == before else { return false }
        return replaceValue(in: before, with: text)
    }

    private func stillFocused() -> Bool {
        guard !Task.isCancelled, let focused = currentFocus(), focused.isSameElement(as: element),
              isUsable(element) else { return false }
        return element.selectionRange == expectedSelection
    }

    func isUsable(_ candidate: any TextElement) -> Bool {
        guard !secureInputEnabled(), !Self.isSecure(candidate) else { return false }
        return candidate.isSettable(kAXSelectedTextAttribute) || canReplaceValue(of: candidate)
    }

    private func canReplaceValue(of field: any TextElement) -> Bool {
        // Replacing a whole rich text document can erase its formatting.
        field.string(kAXRoleAttribute) == kAXTextFieldRole && field.isSettable(kAXValueAttribute)
    }

    static func isSecure(_ element: any TextElement) -> Bool {
        let secure = kAXSecureTextFieldSubrole as String
        return element.string(kAXRoleAttribute) == secure || element.string(kAXSubroleAttribute) == secure
    }

    /// Fallback for fields that do not accept AXSelectedText.
    private func replaceValue(in value: String, with text: String) -> Bool {
        guard canReplaceValue(of: element), let selection = expectedSelection else { return false }
        let range = CFRange(location: selection.location, length: selection.length)
        guard let edit = Self.replacing(range, in: value, with: text),
              element.set(kAXValueAttribute, string: edit.value)
        else { return false }
        _ = element.set(kAXSelectedTextRangeAttribute, range: CFRange(location: edit.caret, length: 0))
        let caret = NSRange(location: edit.caret, length: 0)
        guard element.string(kAXValueAttribute) == edit.value else {
            isStopped = true
            return false
        }
        if element.selectionRange == caret {
            expectedSelection = caret
            lastTypedCharacter = text.last
        } else {
            isStopped = true
        }
        return true
    }

    /// Waits until the field shows `text` directly before a caret. Some apps,
    /// such as web editors, apply a write a moment later. Others report success
    /// and ignore the write.
    private func confirm(_ text: String, replacing selection: NSRange?, in before: String?) async -> Bool {
        isStopped = true
        let length = before.map { $0.utf16.count - (selection?.length ?? 0) + text.utf16.count }
        for delay in [.zero] + settleDelays {
            if delay > .zero {
                do { try await Task.sleep(for: delay) } catch { return false }
            }
            let value = element.string(kAXValueAttribute)
            guard let caret = element.selectionRange, caret.length == 0 else { continue }
            let confirmed: Bool
            if let value {
                confirmed = value.utf16.count == length && Self.text(value, endsAt: caret.location, with: text)
            } else {
                // The app hides its value. The caret is the only evidence.
                confirmed = before == nil && caret.location == selection.map { $0.location + text.utf16.count }
            }
            if confirmed {
                expectedSelection = caret
                lastTypedCharacter = text.last
                isStopped = false
                return true
            }
        }
        // The write is not where this target expects it. Stop further writes.
        guard let before else { return true }
        return element.string(kAXValueAttribute).map { $0 != before } ?? false
    }

    /// Adds a space before `chunk` after a word or punctuation, and a space after
    /// it before a word. It changes nothing when it replaces selected text.
    static func spaced(_ chunk: String, in value: String?, at selection: NSRange?,
                       after lastTyped: Character? = nil) -> String {
        guard let first = chunk.first, let last = chunk.last, !first.isWhitespace,
              let selection, selection.length == 0, selection.location >= 0
        else { return chunk }
        var previous = lastTyped
        var next: Character?
        if let value {
            let utf16 = value.utf16
            guard let index = utf16.index(utf16.startIndex, offsetBy: selection.location, limitedBy: utf16.endIndex),
                  let caret = index.samePosition(in: value) else { return chunk }
            previous = value[..<caret].last
            next = value[caret...].first
        }
        var text = chunk
        if let previous, previous.isLetter || previous.isNumber || ".!?,:;)]}”’»".contains(previous),
           !".!?,:;)]}”’»…".contains(first) {
            text = " " + text
        }
        if let next, next.isLetter || next.isNumber, !last.isWhitespace {
            text += " "
        }
        return text
    }

    /// True when `text` ends at the UTF-16 offset `end` of `value`. Web editors
    /// can show a typed space as a no-break space.
    static func text(_ value: String, endsAt end: Int, with text: String) -> Bool {
        let normalize = { (units: [UInt16]) in units.map { $0 == 0x00A0 ? 0x0020 : $0 } }
        let utf16 = Array(value.utf16)
        let inserted = Array(text.utf16)
        guard end >= inserted.count, end <= utf16.count else { return false }
        return normalize(Array(utf16[(end - inserted.count)..<end])) == normalize(inserted)
    }

    /// Replaces a UTF-16 range, as Accessibility reports it. Returns the new value
    /// and the caret location after the inserted text.
    static func replacing(_ range: CFRange, in value: String, with text: String) -> (value: String, caret: Int)? {
        let utf16 = value.utf16
        guard range.location >= 0, range.length >= 0, range.location <= utf16.count - range.length else {
            return nil
        }
        let start = utf16.index(utf16.startIndex, offsetBy: range.location)
        let end = utf16.index(start, offsetBy: range.length)
        // Refuse ranges that split a character, such as half of an emoji.
        guard let lower = start.samePosition(in: value), let upper = end.samePosition(in: value) else {
            return nil
        }
        var result = value
        result.replaceSubrange(lower..<upper, with: text)
        return (result, range.location + text.utf16.count)
    }
}

/// `TextElement` backed by a real `AXUIElement`.
final class AXTextElement: TextElement {
    let element: AXUIElement

    init(_ element: AXUIElement) {
        self.element = element
        AXUIElementSetMessagingTimeout(element, 1.0)
    }

    /// The focused element of the frontmost app.
    static func focused() -> AXTextElement? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 1.0)
        // The system-wide query can fail with kAXErrorCannotComplete. Then ask
        // the frontmost app directly.
        if let app = copyElement(systemWide, kAXFocusedApplicationAttribute) {
            return focused(in: app)
        }
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        return focused(in: AXUIElementCreateApplication(pid))
    }

    /// The focused element inside one app.
    static func focused(in app: AXUIElement) -> AXTextElement? {
        AXUIElementSetMessagingTimeout(app, 1.0)
        if let focused = copyElement(app, kAXFocusedUIElementAttribute) {
            return AXTextElement(focused)
        }
        // Electron apps expose their tree only after an assistive app asks for it.
        guard AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue) == .success,
              let focused = copyElement(app, kAXFocusedUIElementAttribute)
        else { return nil }
        return AXTextElement(focused)
    }

    var processID: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }

    func string(_ attribute: String) -> String? {
        copyValue(attribute) as? String
    }

    func range(_ attribute: String) -> CFRange? {
        guard let value = copyValue(attribute),
              CFGetTypeID(value) == AXValueGetTypeID()
        else { return nil }
        let axValue = value as! AXValue
        var range = CFRange()
        guard AXValueGetType(axValue) == .cfRange, AXValueGetValue(axValue, .cfRange, &range) else { return nil }
        return range
    }

    func isSettable(_ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success
            && settable.boolValue
    }

    func set(_ attribute: String, string: String) -> Bool {
        if attribute == kAXSelectedTextAttribute, isWebEditor {
            return insertWebText(string)
        }
        return AXUIElementSetAttributeValue(element, attribute as CFString, string as CFString) == .success
    }

    private var isWebEditor: Bool {
        var attributes: CFArray?
        guard AXUIElementCopyAttributeNames(element, &attributes) == .success,
              let names = attributes as? [String] else { return false }
        // WebKit and Chromium, which includes Electron, expose DOM attributes.
        return names.contains("AXDOMIdentifier") || names.contains("AXDOMClassList")
    }

    // WebKit can acknowledge AXSelectedText and leave the field unchanged.
    // Deliver Unicode directly to the original app, without a physical key or modifiers.
    private func insertWebText(_ text: String) -> Bool {
        guard let pid = processID, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              CGPreflightPostEventAccess(), selectionRange != nil
        else { return false }
        // Some apps read only the first 20 UTF-16 units of one event. Split
        // between characters so no event holds half of a character.
        var pieces: [[UniChar]] = [[]]
        for character in text {
            let units = Array(String(character).utf16)
            if !pieces[pieces.count - 1].isEmpty, pieces[pieces.count - 1].count + units.count > 20 {
                pieces.append([])
            }
            pieces[pieces.count - 1] += units
        }
        // Create every event first, so a failure cannot leave a partial write.
        var events: [CGEvent] = []
        for characters in pieces {
            for keyDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0xffff, keyDown: keyDown)
                else { return false }
                event.flags = []
                event.keyboardSetUnicodeString(stringLength: characters.count, unicodeString: characters)
                events.append(event)
            }
        }
        for event in events { event.postToPid(pid) }
        return true
    }

    func set(_ attribute: String, range: CFRange) -> Bool {
        var range = range
        guard let value = AXValueCreate(.cfRange, &range) else { return false }
        return AXUIElementSetAttributeValue(element, attribute as CFString, value) == .success
    }

    func isSameElement(as other: any TextElement) -> Bool {
        guard let other = other as? AXTextElement else { return false }
        return processID == other.processID && CFEqual(element, other.element)
    }

    private func copyValue(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private static func copyElement(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }
}
