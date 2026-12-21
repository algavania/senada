import SwiftUI

extension Color {
    static let lavender = Color(.sRGB, red: 197/255, green: 173/255, blue: 1)
    static let ink = Color(.sRGB, red: 24/255, green: 21/255, blue: 34/255)
    static let petal = Color(.sRGB, red: 246/255, green: 242/255, blue: 1)
    static let dusk = Color(.sRGB, red: 49/255, green: 39/255, blue: 68/255)
}

// A single continuous stroke. Retain the two open counters at status-item size.
struct SenadaMark: Shape {
    func path(in rect: CGRect) -> Path {
        var line = Path()
        line.move(to: CGPoint(x: 89, y: 25))
        line.addCurve(to: CGPoint(x: 24, y: 47),
                      control1: CGPoint(x: 69, y: -1), control2: CGPoint(x: 24, y: 16))
        line.addCurve(to: CGPoint(x: 76, y: 53),
                      control1: CGPoint(x: 24, y: 77), control2: CGPoint(x: 76, y: 23))
        line.addCurve(to: CGPoint(x: 11, y: 75),
                      control1: CGPoint(x: 76, y: 84), control2: CGPoint(x: 31, y: 101))
        let stroke = line.strokedPath(.init(lineWidth: 15, lineCap: .round))
        return stroke.applying(CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: rect.width / 100, y: rect.height / 100)
            .rotated(by: -.pi / 20)
            .translatedBy(x: -50, y: -50))
    }

    @MainActor static func menuIcon() -> NSImage? {
        let renderer = ImageRenderer(content: SenadaMark().fill(.black).frame(width: 18, height: 18))
        renderer.scale = 3
        let icon = renderer.nsImage
        icon?.isTemplate = true
        icon?.accessibilityDescription = "Senada"
        return icon
    }
}
