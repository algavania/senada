import SwiftUI

private struct Icon: View {
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 190, style: .continuous)
        ZStack {
            tile.fill(LinearGradient(colors: [.dusk, .ink], startPoint: .topLeading, endPoint: .bottom))
                .overlay(tile.strokeBorder(LinearGradient(colors: [.lavender.opacity(0.36), .white.opacity(0.04)],
                                                          startPoint: .top, endPoint: .bottom), lineWidth: 5))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.27), radius: 16, y: 13)
            SenadaMark().fill(LinearGradient(colors: [Color(red: 0.9, green: 0.84, blue: 1), .lavender,
                                                        Color(red: 0.63, green: 0.47, blue: 0.98)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 595, height: 595)
                .shadow(color: .black.opacity(0.35), radius: 11, y: 13)
        }.frame(width: 1024, height: 1024)
    }
}

@main struct GenerateIcon {
    @MainActor static func main() throws {
        let output = URL(fileURLWithPath: "build/Senada.iconset", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let renderer = ImageRenderer(content: Icon())
        for base in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                renderer.scale = Double(base * scale) / 1024
                let image = NSBitmapImageRep(cgImage: renderer.cgImage!)
                let suffix = scale == 2 ? "@2x" : ""
                let file = output.appendingPathComponent("icon_\(base)x\(base)\(suffix).png")
                try image.representation(using: .png, properties: [:])!.write(to: file)
            }
        }
    }
}
