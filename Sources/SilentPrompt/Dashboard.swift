import SwiftUI

struct Dashboard: View {
    @Bindable var state: Dictation
    @State private var copied = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Text("Silent Prompt").font(.headline)
                HStack {
                    Spacer()
                    Menu {
                        Toggle("Use ⌘P for dictation", isOn: Binding(
                            get: { state.shortcutEnabled }, set: state.setShortcut
                        )).disabled(state.phase.active)
                        Button("Camera settings…") { state.openSettings("Camera") }
                        Button("Accessibility settings…") { state.openSettings("Accessibility") }
                        Divider()
                        Button("Quit Silent Prompt") { NSApp.terminate(nil) }.keyboardShortcut("q")
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.system(size: 17))
                    }
                    .tint(.secondary).menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel("Options")
                }
            }
            .frame(height: 22)

            Group {
                if state.phase == .review || state.phase == .inserted {
                    result
                } else {
                    Viewfinder(state: state)
                }
            }
            .frame(height: 182)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Picker("Language", selection: $state.language) {
                ForEach(Language.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .labelsHidden().pickerStyle(.segmented).controlSize(.large).disabled(state.phase.active)

            VStack(alignment: .leading, spacing: 12) {
                if state.cameraBlocked {
                    accessRow("video.slash", "Camera blocked", "Allow video to read your lips.", "Settings") {
                        state.openSettings("Camera")
                    }
                } else if !state.hasAccess {
                    accessRow("text.cursor", "Type at the cursor", "Allow Accessibility to insert text.", "Enable") {
                        state.requestInsertion()
                    }
                } else {
                    switchRow("text.cursor", "Insert at the cursor",
                              state.autoInsert ? "Writes to the original text field." : "Review and copy the text here.",
                              $state.autoInsert)
                }
                if state.shortcutConflict {
                    accessRow("keyboard", "⌘P is unavailable", "Another app uses this shortcut.", "Retry") {
                        state.setShortcut(true)
                    }
                } else {
                    switchRow("keyboard", "Use ⌘P to start and stop",
                              state.shortcutEnabled ? "Replaces Print while enabled." : "Print uses ⌘P.",
                              Binding(get: { state.shortcutEnabled }, set: state.setShortcut))
                }
            }
            .padding(.horizontal, 4)

            HStack(spacing: 8) {
                if state.phase.active && state.phase != .starting {
                    Button { state.cancel() } label: {
                        Image(systemName: "xmark").frame(width: 42, height: 42).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .background(.quaternary, in: Circle())
                    .help("Cancel and discard").accessibilityLabel("Cancel and discard")
                }
                Button {
                    if state.cameraBlocked { state.openSettings("Camera") } else { state.toggle() }
                } label: {
                    HStack(spacing: 9) {
                        if state.phase == .reading {
                            ProgressView().controlSize(.small).colorScheme(.dark)
                        } else {
                            Image(systemName: state.phase.active ? "stop.fill" : "video.fill")
                        }
                        Text(buttonTitle)
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(ActionStyle())
                .disabled(state.phase == .reading)
            }
            Label("On this Mac only  ·  No microphone", systemImage: "lock.fill")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20).padding(.bottom, 8).padding(.top, 12)
        .frame(width: 396)
        .ignoresSafeArea(.container, edges: .top)
        .tint(teal)
        .onChange(of: state.phase) { _, _ in copied = false }
        .onChange(of: state.transcript) { _, _ in copied = false }
    }

    private var buttonTitle: String {
        if state.cameraBlocked { return "Open Camera Settings" }
        switch state.phase {
        case .starting: return "Cancel"
        case .recording: return "Stop dictation"
        case .reading: return "Writing text…"
        default: return "Start dictation"
        }
    }

    private func switchRow(_ symbol: String, _ title: String, _ subtitle: String, _ enabled: Binding<Bool>) -> some View {
        settingsRow(symbol, title, subtitle) {
            Toggle(title, isOn: enabled).toggleStyle(.switch).labelsHidden()
        }
    }

    private func accessRow(_ symbol: String, _ title: String, _ subtitle: String, _ label: String,
                           action: @escaping () -> Void) -> some View {
        settingsRow(symbol, title, subtitle) { Button(label, action: action) }
    }

    private func settingsRow(_ symbol: String, _ title: String, _ subtitle: String,
                             @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).frame(width: 23).font(.system(size: 17)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            control().disabled(state.phase.active)
        }
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(state.status).fontWeight(.semibold)
                Spacer()
                Button("Clear") { state.clear() }
                Button {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(state.transcript, forType: .string)
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(state.transcript.isEmpty)
            }
            TextEditor(text: $state.transcript)
                .font(.system(size: 17)).scrollContentBackground(.hidden).padding(.horizontal, -4)
            Text("Check the words before you use them.").foregroundStyle(.secondary).font(.callout)
        }
        .padding(16).background(Color(nsColor: .textBackgroundColor))
    }
}

private struct ActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(.white)
            .background(teal.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

private struct Viewfinder: View {
    let state: Dictation

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(state.phase == .recording ? "Camera on" : "Camera off",
                      systemImage: state.phase == .recording ? "video.fill" : "video.slash")
                Spacer()
                Text(state.phase.active ? duration(state.seconds) : state.language.rawValue.uppercased())
                    .monospacedDigit()
            }
            .font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.78))
            Spacer()
            ZStack {
                if let preview = state.preview {
                    Image(decorative: preview, scale: 1)
                        .resizable().interpolation(.medium).scaledToFill().scaleEffect(x: -1)
                        .frame(width: 124, height: 74).clipShape(RoundedRectangle(cornerRadius: 14))
                } else {
                    LipMark().frame(width: 112, height: 55)
                }
                ForEach(0..<4) { i in
                    let x = i.isMultiple(of: 2) ? 1.0 : -1.0
                    let y = i < 2 ? 1.0 : -1.0
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 12))
                        p.addQuadCurve(to: CGPoint(x: 12, y: 0), control: CGPoint.zero)
                    }
                    .stroke(mint.opacity(0.7), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 12, height: 12).scaleEffect(x: x, y: y).offset(x: -62 * x, y: -35 * y)
                }
            }
            .frame(width: 140, height: 82)
            Spacer()
            Text(state.status).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            Text(hint).font(.callout).foregroundStyle(.white.opacity(0.75)).padding(.top, 3)
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RadialGradient(colors: [teal.opacity(0.48), ink], center: .center,
                                   startRadius: 6, endRadius: 205).background(ink))
    }

    private var hint: String {
        switch state.phase {
        case .recording: state.preview == nil ? "Keep one face in view." : "Mouth one short sentence at a time."
        case .starting: "Wait until you can see your lips."
        case .reading: "The camera is off."
        default: state.shortcutEnabled && state.hasAccess && state.autoInsert
            ? "Click a text field, then press ⌘P."
            : "Face the camera and mouth a short sentence."
        }
    }
}

private func duration(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}

struct Indicator: View {
    let state: Dictation

    var body: some View {
        HStack(spacing: 12) {
            if let preview = state.preview {
                Image(decorative: preview, scale: 1).resizable().scaleEffect(x: -1)
                    .frame(width: 38, height: 38).clipShape(Circle())
            } else if state.phase == .reading || state.phase == .starting {
                ProgressView().controlSize(.small).frame(width: 32)
            } else {
                LipMark().frame(width: 33, height: 17)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(state.status).fontWeight(.semibold)
                Text(state.phase.active ? "\(state.language.title)  ·  \(duration(state.seconds))"
                     : "Silent Prompt").font(.caption).foregroundStyle(mint)
            }
            Spacer()
            if state.phase == .recording {
                Button { state.toggle() } label: {
                    Image(systemName: "stop.fill").foregroundStyle(ink)
                        .frame(width: 32, height: 32).background(mint, in: Circle())
                }.help("Stop dictation").accessibilityLabel("Stop dictation")
            }
            if state.phase.active {
                Button { state.cancel() } label: {
                    Image(systemName: "xmark").frame(width: 26, height: 32).contentShape(Rectangle())
                }.help("Discard").accessibilityLabel("Discard")
            } else {
                Button("Open") { state.openWindow() }.foregroundStyle(mint).padding(.trailing, 6)
            }
        }
        .buttonStyle(.plain).padding(.horizontal, 16).frame(width: 316, height: 56)
        .foregroundStyle(.white).background(ink.opacity(0.97), in: Capsule()).colorScheme(.dark)
    }
}
