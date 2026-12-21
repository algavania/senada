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
        func snapshot(_ page: SettingsView.Page, _ name: String, styleTab: SettingsView.StyleTab? = nil) {
            let settings = NSHostingView(rootView: SettingsView(player: player, page: page, styleTab: styleTab))
            let panel = NSPanel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
            panel.contentView = settings
            panel.setContentSize(settings.fittingSize)
            wait(0.15)
            save(settings, name)
        }
        // Verify legacy Preferences JSON decodes safely without losing existing values
        let legacyJSON = #"{"mode":"Widget","touch":false,"controls":false,"size":32,"opacity":0.8,"background":0.5,"elevation":0.2,"offset":-0.5,"width":420}"#
        let legacy = try! JSONDecoder().decode(Preferences.self, from: Data(legacyJSON.utf8))
        check(legacy.mode == .widget && !legacy.touch && !legacy.controls, "Legacy flags preserved")
        check(legacy.size == 32 && legacy.widgetSize == 32, "Legacy size migrated to subtitle and widget")
        check(legacy.width == 420 && legacy.widgetHeight == nil, "Legacy width preserved and height auto")
        check(legacy.subtitleColor == .white && legacy.subtitleShadow && legacy.touchColor == .lavender, "New fields use defaults")
        let roundTrip = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(legacy))
        check(roundTrip == legacy, "Preferences JSON round-trip")
        if CommandLine.arguments.contains("--render") {
            player.togglePreview()
            player.prefs.mode = .widget
            snapshot(.main, "settings")
            snapshot(.appearance, "appearance-subtitle", styleTab: .subtitle)
            snapshot(.appearance, "appearance-widget", styleTab: .widget)
            snapshot(.appearance, "appearance-touch", styleTab: .touch)
            snapshot(.timing, "timing")

            // Custom subtitle render
            player.prefs.mode = .subtitle
            player.prefs.subtitleFont = "Georgia"
            player.prefs.subtitleWeight = .bold
            player.prefs.subtitleItalic = true
            player.prefs.subtitleColor = RGBColor(red: 1, green: 0.92, blue: 0.55)
            player.prefs.subtitleShadow = true
            player.prefs.subtitleShadowColor = RGBColor(red: 0.15, green: 0.05, blue: 0.25)
            player.prefs.subtitleShadowOpacity = 0.9
            player.prefs.subtitleShadowRadius = 8
            player.prefs.subtitleBackground = 0.45
            player.prefs.subtitleAlignment = .center
            player.prefs.size = 34
            do {
                let view = NSHostingView(rootView: Overlay(player: player))
                let size = NSSize(width: 900, height: 160)
                let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                                    backing: .buffered, defer: false)
                panel.contentView = view
                panel.setContentSize(size)
                wait(0.15)
                save(view, "preview-subtitle-custom")
            }

            // Custom resized widget renders
            player.prefs.resetSubtitle()
            player.prefs.mode = .widget
            for (name, width, height, font, color) in [
                ("preview-354", 354.0, nil as Double?, "", nil as RGBColor?),
                ("preview-320", 320.0, 260.0, "Avenir Next", RGBColor(red: 1, green: 0.85, blue: 0.55)),
                ("preview-640", 640.0, 320.0, "Georgia", RGBColor.lavender),
            ] {
                player.prefs.width = width
                player.prefs.widgetHeight = height
                player.prefs.widgetFont = font
                player.prefs.widgetSize = width == 354 ? 25 : 34
                player.prefs.widgetItalic = font == "Georgia"
                player.prefs.widgetColor = color
                let view = NSHostingView(rootView: Overlay(player: player))
                let size = NSSize(width: CGFloat(width), height: CGFloat(player.prefs.resolvedWidgetHeight))
                let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                                    backing: .buffered, defer: false)
                panel.contentView = view
                panel.setContentSize(size)
                wait(0.15)
                save(view, name)
            }
            if failures != 0 { exit(1) }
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
