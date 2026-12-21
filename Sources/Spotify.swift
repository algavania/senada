import AppKit

struct Playback {
    let track: Track
    let position: Double
    let playing: Bool
    var artwork: URL?
    var sampled = ProcessInfo.processInfo.systemUptime

    var now: Double {
        position + (playing ? max(0, ProcessInfo.processInfo.systemUptime - sampled) : 0)
    }
}

enum Transport: String { case previous = "Prev", toggle = "PlPs", next = "Next" }

enum SpotifyError: Error { case denied, notRunning, noTrack, unavailable }

// Use the installed client's scripting dictionary directly. Serializing requests
// off the UI thread keeps the lyric clock responsive during Spotify timeouts.
actor Spotify {
    static let bundle = "com.spotify.client"
    private typealias Descriptor = NSAppleEventDescriptor
    private var last: (id: String, track: Track, artwork: URL?)?

    private func code(_ value: String) -> UInt32 {
        value.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private func send(_ suite: String, _ action: String, _ object: Descriptor? = nil) throws -> Descriptor? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundle).first
        else { throw SpotifyError.notRunning }
        let target = Descriptor(processIdentifier: app.processIdentifier)
        let event = Descriptor(eventClass: code(suite), eventID: code(action), targetDescriptor: target,
                               returnID: -1, transactionID: 0)
        if let object { event.setParam(object, forKeyword: keyDirectObject) }
        let reply: Descriptor
        do {
            reply = try event.sendEvent(options: [.waitForReply, .neverInteract], timeout: 2)
        } catch {
            if (error as NSError).code == -1743 { throw SpotifyError.denied }
            throw error
        }
        if let error = reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value, error != 0 {
            throw error == -1743 ? SpotifyError.denied : SpotifyError.unavailable
        }
        return reply.paramDescriptor(forKeyword: keyDirectObject)
    }

    private func property(_ key: String, of container: Descriptor = .null()) -> Descriptor {
        let spec = Descriptor.record()
        spec.setDescriptor(Descriptor(typeCode: typeProperty), forKeyword: UInt32(keyAEDesiredClass))
        spec.setDescriptor(Descriptor(enumCode: UInt32(formPropertyID)), forKeyword: UInt32(keyAEKeyForm))
        spec.setDescriptor(Descriptor(typeCode: code(key)), forKeyword: UInt32(keyAEKeyData))
        spec.setDescriptor(container, forKeyword: UInt32(keyAEContainer))
        return spec.coerce(toDescriptorType: typeObjectSpecifier)!
    }

    func control(_ action: Transport) throws {
        _ = try send("spfy", action.rawValue)
    }

    func sample() throws -> Playback {
        let state = try send("core", "getd", property("pPlS"))?.enumCodeValue
        guard state == code("kPSP") || state == code("kPSp") else { throw SpotifyError.noTrack }
        let current = property("pTrk")
        func field(_ key: String) throws -> Descriptor? {
            try send("core", "getd", property(key, of: current))
        }
        guard let id = try field("ID  ")?.stringValue, !id.isEmpty else { throw SpotifyError.noTrack }
        if last?.id != id {
            guard let title = try field("pnam")?.stringValue,
                  let artist = try field("pArt")?.stringValue,
                  let raw = try field("pDur")?.int32Value else { throw SpotifyError.noTrack }
            let seconds = raw > 10000 ? Double(raw) / 1000 : Double(raw)
            let album = try field("pAlb")?.stringValue ?? ""
            let cover = try? field("aUrl")?.stringValue
            let artwork = cover.flatMap(URL.init(string:)).flatMap { url -> URL? in
                guard url.scheme == "https", let host = url.host,
                      host.hasSuffix(".scdn.co") || host.hasSuffix(".spotifycdn.com") else { return nil }
                return url
            }
            guard try field("ID  ")?.stringValue == id else { throw SpotifyError.noTrack }
            last = (id, Track(title: title, artist: artist, album: album, duration: seconds), artwork)
        }
        guard let position = try send("core", "getd", property("pPos"))?.doubleValue,
              let track = last?.track else { throw SpotifyError.noTrack }
        return Playback(track: track, position: position, playing: state == code("kPSP"), artwork: last?.artwork)
    }
}
