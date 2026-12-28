import AppKit
import Combine
import SwiftUI

enum Mode: String, Codable, CaseIterable {
    case off = "Off", subtitle = "Subtitle", widget = "Widget"
    var icon: String {
        switch self {
        case .off: return "eye.slash"
        case .subtitle: return "captions.bubble"
        case .widget: return "macwindow"
        }
    }
}

enum LyricWeight: String, Codable, CaseIterable {
    case light = "Light"
    case regular = "Regular"
    case medium = "Medium"
    case semibold = "Semibold"
    case bold = "Bold"
    case heavy = "Heavy"

    var swiftUI: Font.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }

    var nsWeight: NSFont.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }

    var appKitScale: Int {
        switch self {
        case .light: return 3
        case .regular: return 5
        case .medium: return 6
        case .semibold: return 8
        case .bold: return 9
        case .heavy: return 11
        }
    }
}

enum LyricAlignment: String, Codable, CaseIterable {
    case leading = "Left"
    case center = "Center"
    case trailing = "Right"

    var swiftUI: TextAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    var frame: Alignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

enum SubtitlePreset: String, CaseIterable {
    case classic = "Default"
    case outlined = "Outlined"
    case cinema = "Cinema"
    case pill = "Pill"
    case lembayung = "Lembayung"

    func apply(to prefs: inout Preferences) {
        switch self {
        case .classic:
            prefs.subtitleFont = ""
            prefs.subtitleWeight = .semibold
            prefs.subtitleItalic = false
            prefs.subtitleUppercase = false
            prefs.subtitleTracking = -0.4
            prefs.subtitleColor = .white
            prefs.subtitleBackground = 0.0
            prefs.subtitleBackgroundColor = .black
            prefs.subtitleStroke = false
            prefs.subtitleStrokeColor = .black
            prefs.subtitleStrokeWidth = 2.5
            prefs.subtitleStrokeOpacity = 0.95
            prefs.subtitleShadow = true
            prefs.subtitleShadowColor = .black
            prefs.subtitleShadowOpacity = 0.85
            prefs.subtitleShadowRadius = 6.0
        case .outlined:
            prefs.subtitleFont = ""
            prefs.subtitleWeight = .bold
            prefs.subtitleItalic = false
            prefs.subtitleUppercase = false
            prefs.subtitleTracking = 0.0
            prefs.subtitleColor = .white
            prefs.subtitleBackground = 0.0
            prefs.subtitleBackgroundColor = .black
            prefs.subtitleStroke = true
            prefs.subtitleStrokeColor = .black
            prefs.subtitleStrokeWidth = 2.5
            prefs.subtitleStrokeOpacity = 1.0
            prefs.subtitleShadow = false
            prefs.subtitleShadowColor = .black
            prefs.subtitleShadowOpacity = 0.0
            prefs.subtitleShadowRadius = 0.0
        case .cinema:
            prefs.subtitleFont = "Georgia"
            prefs.subtitleWeight = .bold
            prefs.subtitleItalic = true
            prefs.subtitleUppercase = false
            prefs.subtitleTracking = 0.0
            prefs.subtitleColor = RGBColor(red: 1.0, green: 0.91, blue: 0.52)
            prefs.subtitleBackground = 0.0
            prefs.subtitleBackgroundColor = .black
            prefs.subtitleStroke = true
            prefs.subtitleStrokeColor = RGBColor(red: 0.10, green: 0.08, blue: 0.12)
            prefs.subtitleStrokeWidth = 1.5
            prefs.subtitleStrokeOpacity = 0.9
            prefs.subtitleShadow = true
            prefs.subtitleShadowColor = .black
            prefs.subtitleShadowOpacity = 0.75
            prefs.subtitleShadowRadius = 6.0
        case .pill:
            prefs.subtitleFont = ""
            prefs.subtitleWeight = .medium
            prefs.subtitleItalic = false
            prefs.subtitleUppercase = false
            prefs.subtitleTracking = -0.2
            prefs.subtitleColor = .white
            prefs.subtitleBackground = 0.65
            prefs.subtitleBackgroundColor = RGBColor(red: 0.09, green: 0.08, blue: 0.13)
            prefs.subtitleStroke = false
            prefs.subtitleStrokeColor = .black
            prefs.subtitleStrokeWidth = 2.0
            prefs.subtitleStrokeOpacity = 0.95
            prefs.subtitleShadow = false
            prefs.subtitleShadowColor = .black
            prefs.subtitleShadowOpacity = 0.0
            prefs.subtitleShadowRadius = 0.0
        case .lembayung:
            prefs.subtitleFont = ""
            prefs.subtitleWeight = .bold
            prefs.subtitleItalic = false
            prefs.subtitleUppercase = true
            prefs.subtitleTracking = 1.2
            prefs.subtitleColor = .lavender
            prefs.subtitleBackground = 0.0
            prefs.subtitleBackgroundColor = .black
            prefs.subtitleStroke = true
            prefs.subtitleStrokeColor = RGBColor(red: 0.09, green: 0.08, blue: 0.13)
            prefs.subtitleStrokeWidth = 1.5
            prefs.subtitleStrokeOpacity = 0.95
            prefs.subtitleShadow = true
            prefs.subtitleShadowColor = .lavender
            prefs.subtitleShadowOpacity = 0.7
            prefs.subtitleShadowRadius = 10.0
        }
    }

    func matches(_ prefs: Preferences) -> Bool {
        var expected = prefs
        apply(to: &expected)
        return prefs.subtitleFont == expected.subtitleFont &&
            prefs.subtitleWeight == expected.subtitleWeight &&
            prefs.subtitleItalic == expected.subtitleItalic &&
            prefs.subtitleUppercase == expected.subtitleUppercase &&
            abs(prefs.subtitleTracking - expected.subtitleTracking) < 0.05 &&
            prefs.subtitleColor.roughlyEquals(expected.subtitleColor) &&
            abs(prefs.subtitleBackground - expected.subtitleBackground) < 0.01 &&
            (prefs.subtitleBackground == 0 || prefs.subtitleBackgroundColor.roughlyEquals(expected.subtitleBackgroundColor)) &&
            prefs.subtitleStroke == expected.subtitleStroke &&
            (!prefs.subtitleStroke || (
                prefs.subtitleStrokeColor.roughlyEquals(expected.subtitleStrokeColor) &&
                abs(prefs.subtitleStrokeWidth - expected.subtitleStrokeWidth) < 0.05 &&
                abs(prefs.subtitleStrokeOpacity - expected.subtitleStrokeOpacity) < 0.01
            )) &&
            prefs.subtitleShadow == expected.subtitleShadow &&
            (!prefs.subtitleShadow || (
                prefs.subtitleShadowColor.roughlyEquals(expected.subtitleShadowColor) &&
                abs(prefs.subtitleShadowOpacity - expected.subtitleShadowOpacity) < 0.01 &&
                abs(prefs.subtitleShadowRadius - expected.subtitleShadowRadius) < 0.1
            ))
    }
}

struct RGBColor: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double

    static let white = RGBColor(red: 1, green: 1, blue: 1)
    static let black = RGBColor(red: 0, green: 0, blue: 0)
    static let lavender = RGBColor(red: 197.0 / 255.0, green: 173.0 / 255.0, blue: 1)

    func roughlyEquals(_ other: RGBColor, tolerance: Double = 0.01) -> Bool {
        abs(red - other.red) < tolerance &&
            abs(green - other.green) < tolerance &&
            abs(blue - other.blue) < tolerance
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    var nsColor: NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = min(1, max(0, red))
        self.green = min(1, max(0, green))
        self.blue = min(1, max(0, blue))
    }

    init(_ color: Color) {
        let converted = NSColor(color).usingColorSpace(.sRGB) ?? .white
        self.red = Double(converted.redComponent)
        self.green = Double(converted.greenComponent)
        self.blue = Double(converted.blueComponent)
    }
}

enum FontCatalog {
    static let preferred = ["Avenir Next", "Charter", "Georgia", "Helvetica Neue", "Menlo", "SF Mono"]

    static let families: [String] = {
        NSFontManager.shared.availableFontFamilies
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }()

    static let featuredFamilies: [String] = {
        let available = Set(families)
        return preferred.filter { available.contains($0) }
    }()

    static func swiftUIFont(family: String, size: CGFloat, weight: LyricWeight, italic: Bool) -> Font {
        if family.isEmpty {
            let base = Font.system(size: size, weight: weight.swiftUI)
            return italic ? base.italic() : base
        }
        return Font(nsFont(family: family, size: size, weight: weight, italic: italic))
    }

    static func nsFont(family: String, size: CGFloat, weight: LyricWeight, italic: Bool) -> NSFont {
        let manager = NSFontManager.shared
        if !family.isEmpty {
            let traits: NSFontTraitMask = italic ? .italicFontMask : []
            if let font = manager.font(withFamily: family, traits: traits, weight: weight.appKitScale, size: size) {
                return font
            }
            if let fallback = NSFont(name: family, size: size) {
                return italic ? manager.convert(fallback, toHaveTrait: .italicFontMask) : fallback
            }
        }
        let sys = NSFont.systemFont(ofSize: size, weight: weight.nsWeight)
        return italic ? manager.convert(sys, toHaveTrait: .italicFontMask) : sys
    }
}

struct Preferences: Codable, Equatable {
    static let defaultWidgetMinWidth = 280.0
    static let defaultWidgetMaxWidth = 960.0
    static let defaultWidgetMinHeight = 150.0
    static let defaultWidgetMaxHeight = 640.0

    var mode: Mode = .subtitle
    var touch = true
    var controls = true
    var size = 25.0
    var opacity = 1.0
    var background = 0.90
    var elevation = 0.09
    var offset = 0.0
    var width = 354.0
    var origin: CGPoint?

    // Subtitle customization
    var subtitleFont = ""
    var subtitleWeight: LyricWeight = .semibold
    var subtitleItalic = false
    var subtitleColor: RGBColor = .white
    var subtitleShadow = true
    var subtitleShadowColor: RGBColor = .black
    var subtitleShadowOpacity = 0.85
    var subtitleShadowRadius = 6.0
    var subtitleTracking = -0.4
    var subtitleAlignment: LyricAlignment = .center
    var subtitleUppercase = false
    var subtitleBackground = 0.0
    var subtitleBackgroundColor: RGBColor = .black
    var subtitleStroke = false
    var subtitleStrokeColor: RGBColor = .black
    var subtitleStrokeWidth = 2.5
    var subtitleStrokeOpacity = 0.95

    // Widget customization
    var widgetFont = ""
    var widgetSize = 25.0
    var widgetWeight: LyricWeight = .semibold
    var widgetItalic = false
    var widgetColor: RGBColor? = nil
    var widgetHeight: Double? = nil

    // Touch Bar customization
    var touchFont = ""
    var touchSize = 16.0
    var touchColor: RGBColor = .lavender

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? .subtitle
        touch = try c.decodeIfPresent(Bool.self, forKey: .touch) ?? true
        controls = try c.decodeIfPresent(Bool.self, forKey: .controls) ?? true
        size = try c.decodeIfPresent(Double.self, forKey: .size) ?? 25.0
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        background = try c.decodeIfPresent(Double.self, forKey: .background) ?? 0.90
        elevation = try c.decodeIfPresent(Double.self, forKey: .elevation) ?? 0.09
        offset = try c.decodeIfPresent(Double.self, forKey: .offset) ?? 0.0
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 354.0
        origin = try c.decodeIfPresent(CGPoint.self, forKey: .origin)

        subtitleFont = try c.decodeIfPresent(String.self, forKey: .subtitleFont) ?? ""
        subtitleWeight = try c.decodeIfPresent(LyricWeight.self, forKey: .subtitleWeight) ?? .semibold
        subtitleItalic = try c.decodeIfPresent(Bool.self, forKey: .subtitleItalic) ?? false
        subtitleColor = try c.decodeIfPresent(RGBColor.self, forKey: .subtitleColor) ?? .white
        subtitleShadow = try c.decodeIfPresent(Bool.self, forKey: .subtitleShadow) ?? true
        subtitleShadowColor = try c.decodeIfPresent(RGBColor.self, forKey: .subtitleShadowColor) ?? .black
        subtitleShadowOpacity = try c.decodeIfPresent(Double.self, forKey: .subtitleShadowOpacity) ?? 0.85
        subtitleShadowRadius = try c.decodeIfPresent(Double.self, forKey: .subtitleShadowRadius) ?? 6.0
        subtitleTracking = try c.decodeIfPresent(Double.self, forKey: .subtitleTracking) ?? -0.4
        subtitleAlignment = try c.decodeIfPresent(LyricAlignment.self, forKey: .subtitleAlignment) ?? .center
        subtitleUppercase = try c.decodeIfPresent(Bool.self, forKey: .subtitleUppercase) ?? false
        subtitleBackground = try c.decodeIfPresent(Double.self, forKey: .subtitleBackground) ?? 0.0
        subtitleBackgroundColor = try c.decodeIfPresent(RGBColor.self, forKey: .subtitleBackgroundColor) ?? .black
        subtitleStroke = try c.decodeIfPresent(Bool.self, forKey: .subtitleStroke) ?? false
        subtitleStrokeColor = try c.decodeIfPresent(RGBColor.self, forKey: .subtitleStrokeColor) ?? .black
        subtitleStrokeWidth = try c.decodeIfPresent(Double.self, forKey: .subtitleStrokeWidth) ?? 2.5
        subtitleStrokeOpacity = try c.decodeIfPresent(Double.self, forKey: .subtitleStrokeOpacity) ?? 0.95

        widgetFont = try c.decodeIfPresent(String.self, forKey: .widgetFont) ?? ""
        widgetSize = try c.decodeIfPresent(Double.self, forKey: .widgetSize) ?? size
        widgetWeight = try c.decodeIfPresent(LyricWeight.self, forKey: .widgetWeight) ?? .semibold
        widgetItalic = try c.decodeIfPresent(Bool.self, forKey: .widgetItalic) ?? false
        widgetColor = try c.decodeIfPresent(RGBColor.self, forKey: .widgetColor)
        widgetHeight = try c.decodeIfPresent(Double.self, forKey: .widgetHeight)

        touchFont = try c.decodeIfPresent(String.self, forKey: .touchFont) ?? ""
        touchSize = try c.decodeIfPresent(Double.self, forKey: .touchSize) ?? 16.0
        touchColor = try c.decodeIfPresent(RGBColor.self, forKey: .touchColor) ?? .lavender
    }

    static func defaultWidgetHeight(for fontSize: Double) -> Double {
        106 + fontSize * 4.32
    }

    var resolvedWidgetHeight: Double {
        min(Self.defaultWidgetMaxHeight, max(Self.defaultWidgetMinHeight, widgetHeight ?? Self.defaultWidgetHeight(for: widgetSize)))
    }

    var activeSubtitlePreset: SubtitlePreset? {
        SubtitlePreset.allCases.first { $0.matches(self) }
    }

    mutating func resetSubtitle() {
        size = 25.0
        opacity = 1.0
        elevation = 0.09
        subtitleFont = ""
        subtitleWeight = .semibold
        subtitleItalic = false
        subtitleColor = .white
        subtitleShadow = true
        subtitleShadowColor = .black
        subtitleShadowOpacity = 0.85
        subtitleShadowRadius = 6.0
        subtitleTracking = -0.4
        subtitleAlignment = .center
        subtitleUppercase = false
        subtitleBackground = 0.0
        subtitleBackgroundColor = .black
        subtitleStroke = false
        subtitleStrokeColor = .black
        subtitleStrokeWidth = 2.5
        subtitleStrokeOpacity = 0.95
    }

    mutating func resetWidget() {
        opacity = 1.0
        background = 0.90
        width = 354.0
        widgetHeight = nil
        widgetFont = ""
        widgetSize = 25.0
        widgetWeight = .semibold
        widgetItalic = false
        widgetColor = nil
    }

    mutating func resetTouch() {
        touchFont = ""
        touchSize = 16.0
        touchColor = .lavender
        controls = true
    }
}

@MainActor final class Player: ObservableObject {
    let defaults: UserDefaults
    @Published var prefs: Preferences {
        didSet {
            defaults.set(try? JSONEncoder().encode(prefs), forKey: "preferences")
            tick()
        }
    }
    @Published private(set) var playback: Playback?
    @Published private(set) var notice = "Connecting to Spotify…"
    @Published private(set) var denied = false
    @Published private(set) var preview = false
    @Published private(set) var current: Int?
    @Published private(set) var timeline = Timeline("")
    @Published private(set) var plain: String?
    @Published private(set) var ready = false
    @Published private(set) var canRetry = false
    @Published var barStatus = "Waiting for playback"
    @Published var hidden = false { didSet { refresh?() } }
    var refresh: (() -> Void)?
    var track: Track? { playback?.track }
    var isPlaying: Bool { playback?.playing == true }
    var active: Bool { isPlaying && !hidden }
    var text: String {
        if let current, !timeline.lines[current].text.isEmpty { return timeline.lines[current].text }
        return track.map { "\($0.title)  ·  \($0.artist)" } ?? notice
    }
    var subtitle: String { text }
    var status: String {
        if preview { return "Preview • Sample lyrics" }
        if !isPlaying && track != nil { return "Paused • Displays hidden" }
        return notice
    }
    func adjacent(_ delta: Int) -> String {
        let i = (current ?? -1) + delta
        guard timeline.lines.indices.contains(i) else { return "" }
        return timeline.lines[i].text
    }

    private let spotify = Spotify()
    private let library = Library()
    private var lookup: Task<Void, Never>?
    private var polling: Task<Void, Never>?
    private var clock: Timer?
    private var generation = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        prefs = (defaults.data(forKey: "preferences").flatMap {
            try? JSONDecoder().decode(Preferences.self, from: $0)
        }) ?? Preferences()
    }

    func start() {
        let timer = Timer(timeInterval: 0.10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.isPlaying == true { self?.tick() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        poll()
    }

    func poll() {
        polling?.cancel()
        polling = Task {
            while !Task.isCancelled && !preview {
                do {
                    let value = try await spotify.sample()
                    guard !Task.isCancelled else { return }
                    let changed = track != value.track
                    playback = value
                    denied = false
                    if changed { load(value.track) }
                    tick()
                } catch {
                    guard !Task.isCancelled else { return }
                    clear()
                    switch error {
                    case SpotifyError.denied:
                        denied = true
                        notice = "Allow Spotify in Privacy & Security → Automation"
                    case SpotifyError.notRunning: notice = "Open Spotify to get started"
                    case SpotifyError.noTrack: notice = "Play a song in Spotify"
                    default: notice = "Waiting for Spotify…"
                    }
                    refresh?()
                }
                try? await Task.sleep(for: .seconds(isPlaying ? 1 : (denied ? 5 : 1.5)))
            }
        }
    }

    private func clear() {
        generation += 1
        lookup?.cancel()
        playback = nil
        current = nil
        timeline = Timeline("")
        plain = nil
        ready = false
        canRetry = false
        denied = false
    }

    func retry() {
        if let track, !preview { load(track) } else if !preview { poll() }
    }

    private func load(_ track: Track) {
        lookup?.cancel()
        generation += 1
        let token = generation
        timeline = Timeline("")
        current = nil
        plain = nil
        ready = false
        canRetry = false
        notice = "Finding lyrics…"
        lookup = Task {
            do {
                let record = try await library.lyrics(for: track)
                guard !Task.isCancelled, token == generation else { return }
                timeline = Timeline(record?.syncedLyrics ?? "")
                ready = timeline.lines.contains { !$0.text.isEmpty }
                plain = ready ? nil : record?.plainLyrics
                if ready { notice = "Synced with Spotify" }
                else if record?.instrumental == true { notice = "Instrumental" }
                else if plain != nil { notice = "Lyrics available without timing" }
                else {
                    notice = "No synced lyrics found"
                    canRetry = true
                }
            } catch {
                guard !Task.isCancelled, token == generation else { return }
                notice = "Lyrics unavailable"
                canRetry = true
            }
            tick()
        }
    }

    func tick() {
        guard let playback else { refresh?(); return }
        let time = playback.now
        if preview && time >= playback.track.duration {
            self.playback = Playback(track: playback.track, position: 0, playing: true)
        }
        let index = timeline.index(at: (preview ? time.truncatingRemainder(dividingBy: playback.track.duration) : time) + prefs.offset)
        if index != current { current = index }
        refresh?()
    }

    func togglePreview() {
        polling?.cancel()
        clear()
        preview.toggle()
        hidden = false
        if preview {
            notice = "Preview"
            let sample = Track(title: "Selepas Hujan", artist: "Senada", album: "", duration: 18)
            playback = Playback(track: sample, position: 4, playing: true)
            timeline = Timeline("""
            [00:00.00]Gerimis reda di kaca
            [00:03.50]Kita pulang lewat senja
            [00:07.00]Menitipkan sisa cerita
            [00:10.50]Di kursi belakang kota
            [00:14.00]Sebelum lampu padam
            """)
            ready = true
        } else {
            notice = "Connecting to Spotify…"
            poll()
        }
        tick()
    }

    func control(_ action: Transport) {
        if preview, let value = playback {
            var position = value.now
            if action != .toggle {
                let next = (current ?? 0) + (action == .next ? 1 : -1)
                position = timeline.lines.indices.contains(next) ? timeline.lines[next].time : 0
            }
            playback = Playback(track: value.track, position: position, playing: action == .toggle ? !value.playing : true)
            tick()
            return
        }
        Task {
            try? await spotify.control(action)
            if !preview { poll() }
        }
    }
}
