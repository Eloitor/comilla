import SwiftUI

/// The disk image has no third-party weights. Finish this step before registering shortcuts.
struct ModelSetup: View {
    let files: ModelFiles
    let ready: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var download: Task<Void, Never>?
    @State private var progress = Progress(totalUnitCount: 100)
    @State private var stage = ModelFiles.Stage.downloading
    @State private var percent = 0
    @State private var error: String?

    private var light: Bool { scheme == .light }

    var body: some View {
        VStack(spacing: 0) {
            Text("Comilla").font(.system(size: 14, weight: .semibold)).frame(height: 44)
            ZStack {
                ComillaBackdrop(light: light)
                ComillaMark().frame(width: 82, height: 82)
                    .foregroundStyle(light ? Color.vermilion : .lemon)
            }
            .frame(height: 154)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            Spacer()
            Text(download == nil ? "Set up English" : stage.rawValue)
                .font(.system(size: 24, weight: .semibold)).tracking(-0.55)
                .accessibilityAddTraits(.isHeader)
            Text(error ?? (download == nil
                ? "One click downloads and installs the lip-reading model. You’ll need 3 GB free. Then you can work offline."
                : "Comilla will open the next step automatically. Your camera stays off during setup."))
                .font(.system(size: 14)).foregroundStyle(.secondary).lineSpacing(2)
                .frame(maxWidth: 332).padding(.top, 8)
                .fixedSize(horizontal: false, vertical: true)
            if download == nil {
                Link("Model terms for research and private study",
                     destination: URL(string: "https://github.com/IgnacioNavarro/comilla/blob/main/docs/models.md")!)
                    .font(.system(size: 13)).padding(.top, 12)
            } else {
                HStack(spacing: 10) {
                    ProgressView(value: Double(percent), total: 100).progressViewStyle(.linear)
                        .accessibilityLabel("English model installation")
                    Text("\(percent)%").font(.callout.monospacedDigit())
                        .frame(width: 42, alignment: .trailing).accessibilityHidden(true)
                }
                .frame(maxWidth: 288).padding(.top, 16)
                .onReceive(progress.publisher(for: \.fractionCompleted).receive(on: DispatchQueue.main)) {
                    percent = min(100, max(0, Int($0 * 100)))
                }
            }
            Spacer()
            Button(action: startOrCancel) {
                Text(download == nil ? (error == nil ? "Download English · 1 GB" : "Try again") : "Cancel download")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 46).contentShape(Capsule())
            }
            .buttonStyle(ActionStyle(recording: false))
            .keyboardShortcut(download == nil ? .defaultAction : .cancelAction)
            Label("Camera off", systemImage: "video.slash")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                .frame(height: 36)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16).padding(.bottom, 7)
        .frame(width: 402, height: 493)
        .background(light ? Color(red: 0.982, green: 0.978, blue: 0.97) : Color(white: 0.145))
        .onDisappear { download?.cancel() }
    }

    private func startOrCancel() {
        if let download {
            download.cancel()
            return
        }
        error = nil
        percent = 0
        stage = .downloading
        progress = Progress(totalUnitCount: 100)
        download = Task {
            defer { download = nil }
            do {
                try await files.installEnglish(progress: progress) { stage = $0 }
                ready()
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
