import SwiftUI

@main
struct Icon {
    @MainActor static func main() throws {
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let graphic = RoundedRectangle(cornerRadius: 198, style: .continuous)
                    .fill(LinearGradient(colors: [teal, ink], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(LipMark().frame(width: 638, height: 358))
                    .frame(width: 832, height: 832)
                    .shadow(color: .black.opacity(0.25), radius: 25, y: 12)
                    .frame(width: 1024, height: 1024)
                let renderer = ImageRenderer(content: graphic)
                renderer.scale = CGFloat(size * scale) / 1024
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                let suffix = scale == 1 ? "" : "@2x"
                let file = ".build/SilentPrompt.iconset/icon_\(size)x\(size)\(suffix).png"
                try png.write(to: URL(fileURLWithPath: file))
            }
        }
    }
}
