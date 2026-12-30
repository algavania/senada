import AppKit
import SwiftUI
import Carbon.HIToolbox

@MainActor final class Senada: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settings = NSPopover()
    private var hotKey: EventHotKeyRef?
    private var modeHotKey: EventHotKeyRef?
    private let player = Player()
    private let diagnostics = CommandLine.arguments.contains("--diagnostics")
    private var lastState = ""
    private lazy var touch = TouchLyrics(player)
    private lazy var desktop = Desktop(player)

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            button.image = SenadaMark.menuIcon() ?? NSImage(systemSymbolName: "waveform", accessibilityDescription: "Senada")
            button.toolTip = "Senada • Spotify lyrics"
            button.action = #selector(toggle)
            button.target = self
        }
        settings.behavior = .transient
        settings.animates = false
        let host = NSHostingController(rootView: SettingsView(player: player))
        host.sizingOptions = [.preferredContentSize]
        settings.contentViewController = host
        player.refresh = { [weak self] in
            self?.desktop.update()
            self?.touch.update()
            guard let self, self.diagnostics else { return }
            let state = [self.player.status, self.player.barStatus, self.player.track == nil ? "No track" : "Track available"].joined(separator: " | ")
            if state != self.lastState {
                self.lastState = state
                print(state)
                fflush(stdout)
            }
        }
        registerShortcut()
        player.start()
        if !player.defaults.bool(forKey: "launched") {
            player.defaults.set(true, forKey: "launched")
            toggle()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !settings.isShown { toggle() }
        return true
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if settings.isShown { settings.performClose(nil) }
        else {
            NSApp.activate()
            settings.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            settings.contentViewController?.view.window?.makeKey()
        }
    }

    private func registerShortcut() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(player).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var pressed = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &pressed
            )
            guard status == noErr else { return status }
            MainActor.assumeIsolated {
                let player = Unmanaged<Player>.fromOpaque(data).takeUnretainedValue()
                if pressed.id == 2 {
                    player.cycleMode()
                } else {
                    player.hidden.toggle()
                }
            }
            return noErr
        }, 1, &spec, context, nil)
        let toggleID = EventHotKeyID(signature: 0x534E4441, id: 1) // "SNDA"
        RegisterEventHotKey(UInt32(kVK_ANSI_L), UInt32(controlKey | optionKey), toggleID, GetApplicationEventTarget(), 0, &hotKey)
        let modeID = EventHotKeyID(signature: 0x534E4441, id: 2)
        RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | optionKey), modeID, GetApplicationEventTarget(), 0, &modeHotKey)
    }

    func applicationWillTerminate(_ notification: Notification) {
        touch.dismiss()
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let modeHotKey { UnregisterEventHotKey(modeHotKey) }
    }
}

@main struct Entry {
    @MainActor static func main() {
        let application = NSApplication.shared
        let delegate = Senada()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
