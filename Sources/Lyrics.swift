import Foundation

struct Track: Hashable {
    let title: String
    let artist: String
    let album: String
    let duration: Double
}

struct Line: Equatable {
    let time: Double
    let text: String
}

struct Timeline {
    let lines: [Line]

    init(_ lrc: String) {
        var offset = 0.0
        var entries = [Line]()
        let tag = /\[(\d+):([0-5]\d(?:[.:]\d+)?)\]/
        for row in lrc.split(whereSeparator: \.isNewline) {
            if let value = row.firstMatch(of: /\[offset:([+-]?\d+)\]/) {
                offset = (Double(value.1) ?? 0) / 1000
            }
            let stamps = row.matches(of: tag)
            guard let last = stamps.last else { continue }
            let text = row[last.range.upperBound...]
                .replacing(/<\d+:\d+(?:\.\d+)?>/, with: "")
                .trimmingCharacters(in: .whitespaces)
            for stamp in stamps {
                guard let minutes = Double(stamp.1),
                      let seconds = Double(stamp.2.replacing(":", with: ".")) else { continue }
                entries.append(Line(time: minutes * 60 + seconds, text: text))
            }
        }
        lines = entries.sorted { $0.time < $1.time }
            .map { Line(time: $0.time - offset, text: $0.text) }
    }

    func index(at time: Double) -> Int? {
        var start = 0, end = lines.count
        while start < end {
            let mid = (start + end) / 2
            if lines[mid].time <= time { start = mid + 1 } else { end = mid }
        }
        return start == 0 ? nil : start - 1
    }
}

struct Record: Decodable {
    var trackName: String
    var artistName: String
    var duration: Double
    var instrumental: Bool
    var syncedLyrics: String?
    var plainLyrics: String?

    func matches(_ track: Track) -> Bool {
        abs(duration - track.duration) <= 3 &&
        trackName.localizedCaseInsensitiveCompare(track.title) == .orderedSame &&
        artistName.localizedCaseInsensitiveCompare(track.artist) == .orderedSame
    }
}

actor Library {
    private var cache: [Track: Record] = [:]

    func lyrics(for track: Track) async throws -> Record? {
        if let hit = cache[track] { return hit }
        let fields = [URLQueryItem(name: "track_name", value: track.title),
                      URLQueryItem(name: "artist_name", value: track.artist)]
        var candidates = [Record]()
        if !track.album.isEmpty {
            let exact = fields + [URLQueryItem(name: "album_name", value: track.album),
                                  URLQueryItem(name: "duration", value: String(Int(track.duration.rounded())))]
            if let data = try await fetch("get", exact) {
                candidates.append(try JSONDecoder().decode(Record.self, from: data))
            }
        }
        if candidates.first?.syncedLyrics?.isEmpty != false && candidates.first?.instrumental != true {
            try Task.checkCancellation()
            if let data = try await fetch("search", fields) {
                candidates += try JSONDecoder().decode([Record].self, from: data).filter { $0.matches(track) }
            }
        }
        let best = candidates.first { $0.syncedLyrics?.isEmpty == false } ?? candidates.first
        if cache.count >= 80, let key = cache.keys.first { cache.removeValue(forKey: key) }
        cache[track] = best
        return best
    }

    private func fetch(_ route: String, _ fields: [URLQueryItem]) async throws -> Data? {
        var url = URLComponents(string: "https://lrclib.net/api/" + route)!
        url.queryItems = fields
        url.percentEncodedQuery = url.percentEncodedQuery?.replacing("+", with: "%2B")
        var request = URLRequest(url: url.url!, timeoutInterval: 12)
        request.setValue("Senada/1.1 (https://github.com/algavania/senada)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 404: return nil
        default: throw URLError(.badServerResponse)
        }
    }
}
