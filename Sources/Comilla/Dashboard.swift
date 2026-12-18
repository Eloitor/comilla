import AVFoundation
import SwiftUI

struct Dashboard: View {
    @Bindable var state: Dictation
    @Environment(\.colorScheme) private var scheme

    private func binding(for shortcut: Shortcut) -> Binding<Bool> {
        Binding(get: { shortcut.isRegistered }, set: { state.setShortcut(shortcut, enabled: $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let step = state.setup {
                SetupGuide(state: state, step: step)
            } else {
                Viewfinder(state: state)
                    .frame(height: 208)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                controls
                    .padding(.horizontal, 6)
                    .padding(.vertical, 11)
                    .disabled(state.phase.active)
                actions
                Label("On this Mac only   ·   No microphone", systemImage: "lock.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(height: 34)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 7)
        .frame(width: 402, height: 493)
        .background(scheme == .dark ? Color(white: 0.145) : Color(red: 0.982, green: 0.978, blue: 0.97))
        .tint(.coral)
        .sheet(isPresented: $state.editingPhrases) { PhraseEditor(state: state) }
    }

    private var header: some View {
        Text("Comilla")
            .font(.system(size: 14, weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 38)
            .overlay(alignment: .leading) {
                if let step = state.setup, step != .camera {
                    Button {
                        state.setup = step == .repair || step == .practice ? .typing : .camera
                    } label: {
                        Image(systemName: "chevron.left").frame(width: 30, height: 30).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).padding(.leading, 50).accessibilityLabel("Back")
                }
            }
            .overlay(alignment: .trailing) {
                if let step = state.setup {
                    Button(step == .practice ? "Done" : "Skip") { state.finishSetup() }
                        .buttonStyle(.plain).keyboardShortcut(.cancelAction)
                        .padding(.horizontal, 6).frame(minHeight: 30)
                } else {
                    options
                }
            }
            .padding(.bottom, 6)
    }

    private var options: some View {
        Menu {
            Button("Setup…") { state.showSetup(.camera) }.disabled(state.phase.active)
            Button("Preview camera") { state.previewCamera() }
                .disabled(state.phase.active || state.cameraBlocked)
            Divider()
            ForEach(state.shortcuts, id: \.key) { shortcut in
                Toggle("Use \(shortcut.key.label) for dictation", isOn: binding(for: shortcut))
                    .disabled(state.phase.active)
            }
            Divider()
            Button("Camera settings…") { state.openSettings(.camera) }
            Button("Accessibility settings…") { state.openSettings(.accessibility) }
            Divider()
            Button("About Comilla") { NSApp.orderFrontStandardAboutPanel(nil) }
            Button("Quit Comilla") { NSApp.terminate(nil) }.keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 14, weight: .bold))
                .frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .tint(.secondary).menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize().accessibilityLabel("Options")
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack {
                setting("globe", "Language")
                Spacer()
                LanguagePicker(state: state)
            }
            .frame(height: 44)
            Divider().padding(.leading, 30)
            Button { state.editingPhrases = true } label: {
                HStack(spacing: 8) {
                    setting("text.quote", "Saved phrases")
                    Spacer()
                    Text(state.phrases.enabled ? "\(state.phrases.lines.count) active" : "Off")
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.trailing, 4)
                .frame(height: 43).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Save phrases for \(state.language.title)")
            Divider().padding(.leading, 30)
            HStack(spacing: 16) {
                setting("keyboard", "Shortcuts")
                Spacer()
                ForEach(state.shortcuts, id: \.key) { shortcut in
                    if shortcut.conflict {
                        Button("Retry \(shortcut.key.label)") { state.setShortcut(shortcut, enabled: true) }
                            .controlSize(.small).help("Shortcut unavailable. Check other apps.")
                    } else {
                        Toggle(shortcut.key.label, isOn: binding(for: shortcut))
                            .font(.system(size: 12, weight: .medium))
                            .toggleStyle(.switch).controlSize(.small)
                            .accessibilityLabel("Use \(shortcut.key.label) to start and stop dictation")
                            .help(shortcut.key == .control
                                ? "Turn off to restore the previous command in terminals"
                                : "Turn off to restore Print in other apps")
                    }
                }
            }
            .frame(height: 43)
        }
    }

    private func setting(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 20).font(.system(size: 15))
                .foregroundStyle(.secondary).accessibilityHidden(true)
            Text(title).font(.system(size: 13, weight: .medium))
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if state.phase == .recording || state.phase == .reading {
                Button { state.cancel() } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44)
                        .background(.quaternary, in: Circle()).contentShape(Circle())
                }
                .buttonStyle(.plain).help("Cancel and keep words already typed")
                .accessibilityLabel("Cancel dictation")
            }
            let action = primaryAction
            Button(action: action.perform) {
                HStack(spacing: 9) {
                    if state.phase == .reading {
                        ProgressView().controlSize(.small)
                    } else if let icon = action.icon {
                        Image(systemName: icon)
                    } else {
                        Circle().fill(Color.coral).frame(width: 10, height: 10)
                    }
                    Text(action.title)
                }
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 46).contentShape(Capsule())
            }
            .buttonStyle(ActionStyle(recording: state.phase == .recording))
            .disabled(state.phase == .reading)
        }
    }

    private var primaryAction: (title: String, icon: String?, perform: () -> Void) {
        switch state.phase {
        case .starting: return ("Cancel", "xmark", state.toggle)
        case .recording: return (state.previewOnly ? "Stop preview" : "Stop dictation", "stop.fill", state.toggle)
        case .reading: return ("Finishing…", nil, state.toggle)
        default:
            if !state.pending.isEmpty && state.hasAccess {
                return ("Insert in a field…", "text.cursor", state.insertPending)
            }
            if state.cameraAccess != .authorized && state.pending.isEmpty {
                return ("Set up camera", "video", { state.showSetup(.camera) })
            }
            if !state.hasAccess { return ("Enable direct typing", "text.cursor", { state.showSetup(.typing) }) }
            return ("Start dictation", nil, state.startFromWindow)
        }
    }
}

struct LanguagePicker: View {
    @Bindable var state: Dictation
    @State private var showHelp = false

    var body: some View {
        if state.languages.count == 1 {
            Button { showHelp = true } label: {
                Label("\(state.language.title) only", systemImage: "info.circle")
            }
            .help("How to add another language")
            .alert("Add another language", isPresented: $showHelp) {
                Button("OK") {}
            } message: {
                Text("Quit Comilla. Run Scripts/install.sh both in the source folder. If a download is unavailable, see docs/models.md.")
            }
        } else {
            Picker("Dictation language", selection: $state.language) {
                ForEach(state.languages, id: \.self) { Text($0.title).tag($0) }
            }
            .labelsHidden().pickerStyle(.segmented).controlSize(.large).fixedSize()
            .tint(.primary)
        }
    }
}

struct ActionStyle: ButtonStyle {
    let recording: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let light = scheme == .light && !recording
        configuration.label
            .foregroundStyle(light ? Color.white : .graphite)
            .background(recording ? Color.coral : light ? .graphite : Color(white: 0.97), in: Capsule())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct ComillaBackdrop: View {
    let light: Bool

    var body: some View {
        RadialGradient(colors: [.lemon.opacity(0.12), .clear], center: .init(x: 0.5, y: 0.4),
                       startRadius: 3, endRadius: 154)
            .overlay {
                Canvas { context, size in
                    for column in -24...24 {
                        for row in -6...6 {
                            let radius = hypot(Double(column) / 23, Double(row) / 6)
                            guard radius < 1 else { continue }
                            let alpha = (1 - radius) * (abs(column) < 6 ? 0.08 : 0.36)
                            let x = size.width / 2 + CGFloat(column * 8)
                            let y = size.height * 0.4 + CGFloat(row * 8)
                            let dot = CGRect(x: x, y: y, width: 1.5, height: 1.5)
                            context.fill(Path(ellipseIn: dot), with: .color((light ? Color.vermilion : .lemon).opacity(alpha)))
                        }
                    }
                }
                .accessibilityHidden(true)
            }
            .background(light ? Color.lemon : .graphite)
    }
}

private struct Viewfinder: View {
    let state: Dictation
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasResult: Bool { !state.phase.active && !state.transcript.isEmpty }
    private var light: Bool { scheme == .light && !state.phase.active && !hasResult }

    var body: some View {
        ZStack {
            Color.graphite
            if !hasResult {
                ComillaBackdrop(light: light)
                VStack(spacing: 0) {
                    Spacer().frame(height: 37)
                    if let frame = state.preview {
                        Image(decorative: frame, scale: 1)
                            .resizable().interpolation(.medium).scaledToFill().scaleEffect(x: -1)
                            .frame(width: 142, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.18)) }
                    } else {
                        ComillaMark().frame(width: 84, height: 84)
                            .foregroundStyle(light ? Color.vermilion : .lemon)
                    }
                    Spacer().frame(height: 14)
                    if state.phase.active && (!state.transcript.isEmpty || !state.draft.isEmpty) {
                        liveText
                    } else {
                        Text(state.status).font(.system(size: 21, weight: .semibold)).tracking(-0.45)
                            .lineLimit(1).minimumScaleFactor(0.85)
                        Text(hint).font(.system(size: 13))
                            .foregroundStyle(.primary.opacity(0.78)).padding(.top, 4)
                            .multilineTextAlignment(.center).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
            } else {
                result
            }
        }
        .overlay(alignment: .top) { topLine }
        .foregroundStyle(light ? Color.graphite : .white)
        .accessibilityElement(children: .contain)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: hasResult)
    }

    private var topLine: some View {
        HStack(spacing: 6) {
            if state.phase == .recording {
                Circle().fill(Color.coral).frame(width: 7, height: 7)
                Text(state.status).lineLimit(1)
            } else if state.phase == .starting {
                Label("Starting…", systemImage: "video")
            } else if hasResult {
                Image(systemName: state.pending.isEmpty ? "checkmark.circle.fill" : "text.cursor")
                    .foregroundStyle(Color.coral)
                Text(state.status)
            } else {
                Image(systemName: "video.slash")
                Text("Camera off")
            }
            Spacer()
            if state.phase.active {
                Text(duration(state.seconds)).monospacedDigit()
            } else if hasResult {
                Button("Clear") { state.clear() }
            } else if !state.cameraBlocked {
                Button { state.previewCamera() } label: {
                    Label("Preview", systemImage: "video").labelStyle(.titleAndIcon)
                }.help("Try dictation in this window")
            }
        }
        .buttonStyle(.borderless)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle((light ? Color.graphite : .white).opacity(0.84))
        .frame(height: 24).padding(.horizontal, 16).padding(.top, 9)
        .environment(\.colorScheme, light ? .light : .dark)
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView {
                Text(state.pending.isEmpty ? state.transcript : state.pending)
                    .font(.system(size: 20, weight: .medium)).lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(state.pending.isEmpty ? "Check the text in your field." : "These words have not been typed yet.")
                .font(.callout).foregroundStyle(.white.opacity(0.68))
        }
        .padding(.horizontal, 18).padding(.top, 47).padding(.bottom, 16)
    }

    private var liveText: some View {
        let typed = state.transcript + (state.transcript.isEmpty || state.draft.isEmpty ? "" : " ")
        return Text("\(typed)\(Text(state.draft).foregroundStyle(.white.opacity(0.63)))")
            .font(.system(size: 17, weight: .medium))
            .multilineTextAlignment(.center).lineLimit(3).truncationMode(.head)
    }

    private var hint: String {
        if state.cameraAccess != .authorized { return "Allow camera access to read your lips." }
        switch state.phase {
        case .starting: return "Wait for the camera preview."
        case .reading: return "The camera is off."
        case .recording where state.preview == nil: return "Keep one face in view."
        case .recording where state.phrases.enabled: return "Pause after each saved phrase."
        case .recording: return "Mouth a short sentence at a natural pace."
        default: break
        }
        if !state.hasAccess { return "Allow Accessibility to type in other apps." }
        if state.phrases.enabled { return "Pause between each of your saved phrases." }
        if !state.activeKeys.isEmpty { return "Click a field and press \(state.shortcutHint)." }
        return "Start dictation, then click a text field."
    }
}

private func duration(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}

private struct PhraseEditor: View {
    let state: Dictation
    @State private var draft: String
    @State private var enabled: Bool
    @Environment(\.dismiss) private var dismiss

    init(state: Dictation) {
        self.state = state
        let list = state.phrases
        _draft = State(initialValue: list.lines.joined(separator: "\n"))
        _enabled = State(initialValue: list.enabled || list.lines.isEmpty)
    }

    var body: some View {
        let list = Phrases(state.language, text: draft, enabled: enabled)
        let problem = list.problem
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Saved phrases").font(.title2.bold())
                Spacer()
                Text(state.language.title).foregroundStyle(.secondary)
            }
            Text("Enter one phrase per line. Keep each one under ten seconds. Pause between phrases when you dictate.")
                .fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $draft).font(.body).scrollContentBackground(.hidden)
                .padding(8).frame(height: 148)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).stroke(.quaternary) }
                .overlay(alignment: .topLeading) {
                    if draft.isEmpty {
                        Text(state.language == .english ? "I’ll be right back.\nCan I call you later?" :
                            "Vuelvo enseguida.\n¿Te puedo llamar luego?")
                            .foregroundStyle(.tertiary).padding(.horizontal, 13).padding(.top, 8)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .accessibilityLabel("Phrases")
            HStack(alignment: .firstTextBaseline) {
                Text(problem ?? "Saved on this Mac only.")
                    .foregroundStyle(problem == nil ? Color.secondary : .orange)
                Spacer()
                Text("\(list.lines.count) / 50").monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.callout)
            HStack {
                Text("Match only these phrases")
                Spacer()
                Toggle("Match only these phrases", isOn: $enabled)
                    .labelsHidden().toggleStyle(.switch).disabled(list.lines.isEmpty)
            }
            Text("Turn this off to dictate other words.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Clear") { draft = "" }.disabled(draft.isEmpty)
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { state.save(list); dismiss() }
                    .keyboardShortcut(.defaultAction).disabled(problem != nil)
            }
        }
        .padding(22).frame(width: 368).tint(.coral)
    }
}

struct Indicator: View {
    static let size = NSSize(width: 350, height: 90)
    let state: Dictation

    var body: some View {
        HStack(spacing: 11) {
            Group {
                if let preview = state.preview {
                    Image(decorative: preview, scale: 1).resizable().scaleEffect(x: -1).clipShape(Circle())
                } else if state.phase == .starting || state.phase == .reading {
                    ProgressView().controlSize(.small)
                } else {
                    ComillaMark().foregroundStyle(Color.lemon).padding(3)
                }
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.9)
                Text(detail).font(.system(size: 11, weight: .medium)).monospacedDigit()
                    .lineLimit(1).truncationMode(.head).foregroundStyle(.white.opacity(0.76))
            }
            Spacer(minLength: 0)
            if state.phase == .recording {
                Text(duration(state.seconds)).font(.system(size: 12, weight: .medium))
                    .monospacedDigit().foregroundStyle(.white.opacity(0.80))
                Button { state.toggle() } label: {
                    Image(systemName: "stop.fill").foregroundStyle(Color.graphite)
                        .frame(width: 34, height: 34).background(Color.coral, in: Circle())
                }
                .help("Stop dictation").accessibilityLabel("Stop dictation")
            } else if state.phase == .waiting {
                Button("Start") { state.toggle() }.foregroundStyle(Color.coral)
            } else if !state.phase.active {
                if !state.pending.isEmpty {
                    Button(state.hasAccess ? "Insert" : "Enable") { state.insertPending() }
                        .foregroundStyle(Color.coral)
                } else if state.cameraBlocked {
                    Button("Settings") { state.showSetup(.camera) }.foregroundStyle(Color.coral)
                } else {
                    Button("Open") { state.openWindow() }.foregroundStyle(Color.coral)
                }
            }
            if state.phase.active || state.phase == .waiting {
                Button { state.cancel() } label: {
                    Image(systemName: "xmark").frame(width: 22, height: 30).contentShape(Rectangle())
                }
                .help("Cancel and keep words already typed").accessibilityLabel("Cancel")
            }
        }
        .padding(.leading, 12).padding(.trailing, 16)
        .frame(width: Self.size.width - 32, height: 58)
        .background(Color.graphite.opacity(0.97), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.14)) }
        .shadow(color: .black.opacity(0.27), radius: 7, y: 3)
        .frame(width: Self.size.width, height: Self.size.height)
        .buttonStyle(.plain).foregroundStyle(.white).colorScheme(.dark)
    }

    private var title: String {
        if state.phase == .recording, state.preview != nil, let destination = state.destination {
            return destination
        }
        return state.status
    }

    private var detail: String {
        switch state.phase {
        case .waiting: return "Click a field, then start"
        case .inserted: return state.destination ?? state.language.title
        case .recording where state.destination == nil && !state.previewOnly:
            return state.hasAccess ? "Stop, then choose a field" : "Typing needs Accessibility"
        case .recording where !state.draft.isEmpty: return state.draft
        case .recording where state.preview == nil: return "Keep one face in view"
        case .review: return state.hasAccess ? "Click a field, then insert" : "Enable direct typing"
        default: break
        }
        if state.phrases.enabled { return "Saved phrases" }
        if state.words > 0 { return state.wordCount }
        return state.language.title
    }
}
