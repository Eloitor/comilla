import SwiftUI

let mint = Color(red: 0.53, green: 0.96, blue: 0.81)
let ink = Color(red: 0.042, green: 0.12, blue: 0.13)
let teal = Color(red: 0.02, green: 0.42, blue: 0.36)

/// A contour drawing of the lips doubles as the app icon.
struct LipMark: View {
    var body: some View {
        Canvas { context, size in
            for line in 0...16 {
                let t = Double(line) / 16
                var path = Path()
                for step in 0...120 {
                    let x = Double(step) / 60 - 1
                    let envelope = 1 - x * x
                    let top = 0.35 + 0.1 * exp(-pow((abs(x) - 0.31) * 5, 2))
                    let y = envelope * (t < 0.5 ? -(top * (1 - 2*t) + 0.067 * 2*t)
                                                : 0.067 + (2*t - 1) * 0.35)
                    let pt = CGPoint(x: (x + 1) * size.width / 2, y: (0.5 + y) * size.height)
                    if step == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                }
                context.stroke(path, with: .color(mint.opacity(0.6 + 0.4 * (1 - t))),
                               lineWidth: size.height * 0.021)
            }
        }
        .accessibilityHidden(true)
    }
}
