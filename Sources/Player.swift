import AppKit
import Combine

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

struct Preferences: Codable {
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
