import SwiftUI

extension Color {
    static let coral = Color(red: 1, green: 0.41, blue: 0.31)
    static let vermilion = Color(red: 0.92, green: 0.14, blue: 0.04)
    static let lemon = Color(red: 1, green: 0.91, blue: 0.52)
    static let graphite = Color(red: 0.09, green: 0.086, blue: 0.085)
}

/// A single-color version of the quotation marks stays legible in the menu bar.
struct ComillaMark: View {
    private static let image = NSImage(named: "ComillaMark") ??
        NSImage(systemSymbolName: "quote.closing", accessibilityDescription: nil) ?? NSImage()

    static let menuIcon: NSImage = {
        let icon = image.copy() as? NSImage ?? NSImage()
        icon.isTemplate = true
        icon.size = NSSize(width: 19, height: 19)
        icon.accessibilityDescription = "Comilla"
        return icon
    }()

    var body: some View {
        Image(nsImage: Self.image)
            .renderingMode(.template)
            .resizable().scaledToFit()
            .accessibilityHidden(true)
    }
}
