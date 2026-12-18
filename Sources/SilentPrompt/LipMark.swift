import SwiftUI

extension Color {
    static let coral = Color(red: 1, green: 0.41, blue: 0.31)
    static let graphite = Color(red: 0.09, green: 0.086, blue: 0.085)
}

/// The app icon, menu bar and viewfinder all use the same vector.
struct LipMark: View {
    private static let image = NSImage(named: "LipMark") ??
        NSImage(systemSymbolName: "waveform", accessibilityDescription: nil) ?? NSImage()

    static let menuIcon: NSImage = {
        let icon = image.copy() as? NSImage ?? NSImage()
        icon.isTemplate = true
        icon.size = NSSize(width: 22, height: 22)
        icon.accessibilityDescription = "Silent Prompt"
        return icon
    }()

    var body: some View {
        Color.clear.aspectRatio(1.6, contentMode: .fit)
            .overlay {
                // Remove the margin that surrounds the mark in the square icon.
                Image(nsImage: Self.image).renderingMode(.template).resizable()
                    .scaledToFill().scaleEffect(1.36)
                    .foregroundStyle(LinearGradient(
                        colors: [Color(red: 1, green: 0.70, blue: 0.55), .coral,
                                 Color(red: 1, green: 0.25, blue: 0.17)],
                        startPoint: .top, endPoint: .bottom
                    ))
            }
            .accessibilityHidden(true)
    }
}
