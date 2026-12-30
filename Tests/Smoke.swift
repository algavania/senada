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
        check(!legacy.subtitleStroke && legacy.subtitleStrokeColor == .black && legacy.subtitleStrokeWidth == 2.5 && legacy.subtitleStrokeOpacity == 0.95 && legacy.subtitleBackgroundColor == .black, "Border & backdrop color fields default safely")
        check(legacy.subtitleDisplay == DisplayCatalog.primary, "Legacy subtitleDisplay defaults to primary")
        check(legacy.subtitleMargin == 12.0 && !legacy.subtitleDrag && legacy.customPresets.isEmpty && legacy.trackOffsets.isEmpty && legacy.hiddenApps.isEmpty, "New UX fields default safely")
        let connected = DisplayCatalog.connected()
        if !connected.isEmpty {
            check(DisplayCatalog.resolve(for: DisplayCatalog.primary, in: connected).count == 1, "Primary display resolves to one screen")
            check(DisplayCatalog.resolve(for: DisplayCatalog.active, in: connected).count == 1, "Active screen resolves to one screen")
            check(DisplayCatalog.resolve(for: DisplayCatalog.all, in: connected).count == connected.count, "All displays resolves to all screens")
            check(DisplayCatalog.resolve(for: "DISCONNECTED-UUID", in: connected).first === connected[0].screen, "Disconnected display falls back to primary")
        }
        var presetCheck = Preferences()
        for preset in SubtitlePreset.allCases {
            preset.apply(to: &presetCheck)
            check(preset.matches(presetCheck) && presetCheck.activeSubtitlePreset == preset, "Preset \(preset.rawValue) applies and matches")
        }
        presetCheck.subtitleStrokeWidth = 4.0
        presetCheck.subtitleStroke = true
        check(presetCheck.activeSubtitlePreset == nil, "Modified preset becomes Custom")
        // Verify direct numeric input parsing & clamping
        check(NumericValueField.parse("32", range: 14...72, scale: 1, decimals: 0) == 32, "Parse plain integer")
        check(NumericValueField.parse("32pt", range: 14...72, scale: 1, decimals: 0) == 32, "Parse with pt suffix")
        check(NumericValueField.parse("85%", range: 0...1, scale: 100, decimals: 0) == 0.85, "Parse percent")
        check(NumericValueField.parse("-0,5 s", range: -4...4, scale: 1, decimals: 1) == -0.5, "Parse signed comma decimal with unit")
        check(NumericValueField.parse("999", range: 14...72, scale: 1, decimals: 0) == 72, "Parse clamps upper bound")
        check(NumericValueField.parse("-10", range: 14...72, scale: 1, decimals: 0) == 14, "Parse clamps lower bound")
        check(NumericValueField.parse("abc", range: 14...72, scale: 1, decimals: 0) == nil, "Parse rejects non-numeric")
        check(NumericValueField.parse("  ", range: 14...72, scale: 1, decimals: 0) == nil, "Parse rejects empty")
        // Verify custom presets, per-track offset, hidden apps, and cycleMode
        player.prefs.resetSubtitle()
        SubtitlePreset.outlined.apply(to: &player.prefs)
        player.prefs.subtitleStrokeWidth = 3.5
        player.saveCustomPreset(named: "Work Light")
        check(player.prefs.customPresets.count == 1 && player.prefs.activeCustomPreset?.name == "Work Light", "Custom preset saves and matches")
        player.prefs.resetSubtitle()
        check(player.prefs.customPresets.count == 1, "Reset subtitle keeps custom presets")
        if let saved = player.prefs.customPresets.first {
            player.deleteCustomPreset(saved)
            check(player.prefs.customPresets.isEmpty, "Custom preset deletes cleanly")
        }
        let sampleTrack = Track(title: "Sample Track", artist: "Senada", album: "", duration: 18)
        player.prefs.offset = 0.2
        check(abs(player.prefs.effectiveOffset(for: sampleTrack) - 0.2) < 0.001, "Track uses global offset when unset")
        player.prefs.trackOffsets[Preferences.trackKey(for: sampleTrack)] = -0.7
        check(abs(player.prefs.effectiveOffset(for: sampleTrack) + 0.7) < 0.001, "Track uses per-track offset override")
        player.prefs.hiddenApps = ["com.example.TestApp"]
        player.frontmostBundleID = "com.example.TestApp"
        check(player.suppressedByApp, "Hidden app suppresses lyrics outside preview")
        player.frontmostBundleID = nil
        player.prefs.hiddenApps = []
        player.prefs.mode = .subtitle
        player.cycleMode(); check(player.prefs.mode == .widget, "cycleMode subtitle -> widget")
        player.cycleMode(); check(player.prefs.mode == .off, "cycleMode widget -> off")
        player.cycleMode(); check(player.prefs.mode == .subtitle, "cycleMode off -> subtitle")
        let roundTrip = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(legacy))
        check(roundTrip == legacy, "Preferences JSON round-trip")
        if CommandLine.arguments.contains("--render") {
            player.togglePreview()
            player.prefs.mode = .widget
            snapshot(.main, "settings")
            player.prefs.mode = .subtitle
            SubtitlePreset.outlined.apply(to: &player.prefs)
            snapshot(.main, "settings-subtitle")
            SubtitlePreset.classic.apply(to: &player.prefs)
            snapshot(.appearance, "appearance-subtitle", styleTab: .subtitle)
            snapshot(.appearance, "appearance-widget", styleTab: .widget)
            snapshot(.appearance, "appearance-touch", styleTab: .touch)
            snapshot(.timing, "timing")

            // Outlined & Pill popover states
            player.prefs.mode = .subtitle
            SubtitlePreset.outlined.apply(to: &player.prefs)
            snapshot(.appearance, "appearance-subtitle-border", styleTab: .subtitle)
            SubtitlePreset.pill.apply(to: &player.prefs)
            snapshot(.appearance, "appearance-subtitle-backdrop", styleTab: .subtitle)

            func renderSubtitle(_ name: String, width: CGFloat = 900, height: CGFloat = 180, background: Color = .white) {
                let view = NSHostingView(rootView: Overlay(player: player).background(background))
                let size = NSSize(width: width, height: height)
                let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                                    backing: .buffered, defer: false)
                panel.contentView = view
                panel.setContentSize(size)
                wait(0.15)
                save(view, name)
            }

            // Subtitle preset renders
            player.prefs.size = 34
            SubtitlePreset.classic.apply(to: &player.prefs)
            renderSubtitle("preview-subtitle-default", background: Color(white: 0.25))

            SubtitlePreset.outlined.apply(to: &player.prefs)
            renderSubtitle("preview-subtitle-outlined", background: Color(white: 0.96))

            SubtitlePreset.cinema.apply(to: &player.prefs)
            renderSubtitle("preview-subtitle-cinema", background: Color(white: 0.2))

            SubtitlePreset.lembayung.apply(to: &player.prefs)
            renderSubtitle("preview-subtitle-lembayung", background: Color(red: 0.14, green: 0.12, blue: 0.20))

            SubtitlePreset.pill.apply(to: &player.prefs)
            player.prefs.subtitleBackgroundColor = RGBColor(red: 0.18, green: 0.13, blue: 0.28)
            renderSubtitle("preview-subtitle-pill", background: Color(white: 0.92))

            // Thick border test without shadow on bright background
            SubtitlePreset.outlined.apply(to: &player.prefs)
            player.prefs.size = 38
            player.prefs.subtitleStrokeWidth = 5.0
            player.prefs.subtitleStrokeColor = RGBColor(red: 0.12, green: 0.08, blue: 0.22)
            renderSubtitle("preview-subtitle-thick-border", background: .white)

            // Custom subtitle render (border + shadow + backdrop)
            player.prefs.mode = .subtitle
            player.prefs.subtitleFont = "Georgia"
            player.prefs.subtitleWeight = .bold
            player.prefs.subtitleItalic = true
            player.prefs.subtitleUppercase = false
            player.prefs.subtitleTracking = -0.4
            player.prefs.subtitleColor = RGBColor(red: 1, green: 0.92, blue: 0.55)
            player.prefs.subtitleStroke = true
            player.prefs.subtitleStrokeColor = .black
            player.prefs.subtitleStrokeWidth = 1.5
            player.prefs.subtitleStrokeOpacity = 0.9
            player.prefs.subtitleShadow = true
            player.prefs.subtitleShadowColor = RGBColor(red: 0.15, green: 0.05, blue: 0.25)
            player.prefs.subtitleShadowOpacity = 0.9
            player.prefs.subtitleShadowRadius = 8
            player.prefs.subtitleBackground = 0.45
            player.prefs.subtitleBackgroundColor = .black
            player.prefs.subtitleAlignment = .center
            player.prefs.size = 34
            renderSubtitle("preview-subtitle-custom", height: 160, background: .white)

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
