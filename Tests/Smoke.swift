import SwiftUI
import AppKit

@main struct Smoke {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let name = "com.algavania.Senada.Test." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let player = Player(defaults: defaults)
        let desktop = Desktop(player)
        let touch = TouchLyrics(player)
        let original = NSWorkspace.shared.frontmostApplication
        var failures = 0
        func check(_ value: Bool, _ name: String) {
            print(value ? "PASS" : "FAIL", name)
            if !value { failures += 1 }
        }
        func wait(_ delay: Double = 0.5) {
            RunLoop.current.run(until: Date().addingTimeInterval(delay))
        }
        func save(_ view: NSView, _ name: String) {
            view.layoutSubtreeIfNeeded()
            let rect = view.bounds
            print(name, rect.size)
            let image = view.bitmapImageRepForCachingDisplay(in: rect)!
            view.cacheDisplay(in: rect, to: image)
            try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/" + name + ".png"))
        }
        func snapshot(_ page: SettingsView.Page, _ name: String) {
            let settings = NSHostingView(rootView: SettingsView(player: player, page: page))
            let panel = NSPanel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
            panel.contentView = settings
            panel.setContentSize(settings.fittingSize)
            wait(0.15)
            save(settings, name)
        }
        if CommandLine.arguments.contains("--render") {
            player.togglePreview()
            player.prefs.mode = .widget
            snapshot(.main, "settings")
            snapshot(.appearance, "appearance")
            snapshot(.timing, "timing")
            for width in [354, 320, 640] {
                player.prefs.width = Double(width)
                player.prefs.size = width == 354 ? 25 : 40
                let view = NSHostingView(rootView: Overlay(player: player))
                let size = NSSize(width: CGFloat(width), height: 106 + player.prefs.size * 4.32)
                let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                                    backing: .buffered, defer: false)
                panel.contentView = view
                panel.setContentSize(size)
                wait(0.15)
                save(view, "preview-\(width)")
            }
            return
        }
        player.refresh = { desktop.update(); touch.update() }
        player.togglePreview()
        wait(0.8)
        check(desktop.window.isVisible && desktop.window.ignoresMouseEvents, "Click-through subtitle")
        save(desktop.window.contentView!, "subtitle")
        print("Touch width", touch.lineWidth)
        for id in ["com.apple.finder", "com.microsoft.VSCode"] {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first {
                app.activate()
                let deadline = Date().addingTimeInterval(3)
                while !app.isActive && Date() < deadline { wait(0.1) }
                wait(0.35)
                let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
                check(front == id, "Focus on " + id)
                check(touch.visible && touch.lineWidth >= 390 && touch.lineWidth < 500, "Touch Bar over " + front)
            }
        }
        original?.activate()
        player.prefs.mode = .widget
        wait()
        check(desktop.window.isVisible && !desktop.window.ignoresMouseEvents, "Widget takes clicks")
        save(desktop.window.contentView!, "widget")
        snapshot(.main, "settings")
        let start = desktop.window.frame.origin
        let newPoint = NSPoint(x: start.x - 50, y: start.y + 60)
        desktop.window.setFrameOrigin(newPoint)
        wait()
        check(player.prefs.origin == newPoint, "Widget position persisted")
        player.prefs.mode = .off
        wait()
        check(!desktop.window.isVisible && touch.visible, "Touch Bar only")
        player.prefs.controls = false
        wait()
        print("Text-only width", touch.lineWidth)
        check(touch.lineWidth >= 535 && touch.lineWidth < 600, "Text expands without buttons")
        player.control(.toggle)
        wait()
        check(!touch.visible && !desktop.window.isVisible, "Release on pause")
        player.control(.toggle)
        wait()
        check(touch.visible, "Resume")
        player.prefs.touch = false
        wait()
        check(!touch.visible, "Touch disabled")
        touch.dismiss()
        print("Failures:", failures)
        if failures != 0 { exit(1) }
    }
}
