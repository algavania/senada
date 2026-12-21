import Foundation

@main struct LyricsTest {
    static func main() async throws {
        let lyric = Timeline("""
        [ar:Artist]
        [00:11.50]last
        [00:01.05][00:05.05]first
        [00:07.000]
        [00:08.00]<00:08.00>two <00:08.50>words
        [00:99.20]invalid
        [offset:+50]
        """)
        precondition(lyric.lines.count == 5)
        precondition(lyric.index(at: 0.99) == nil)
        precondition(lyric.index(at: 1) == 0)
        precondition(lyric.index(at: 5) == 1)
        precondition(lyric.lines[2].text.isEmpty)
        precondition(lyric.lines[3].text == "two words")
        precondition(lyric.index(at: 60) == 4)
        precondition(lyric.index(at: 2) == 0)
        precondition(Timeline("").index(at: 2) == nil)
        precondition(Timeline("[01:23.45] a").lines[0].time == 83.45)
        let track = Track(title: "Yellow", artist: "Coldplay", album: "Parachutes", duration: 269)
        var record = Record(trackName: "Yellow", artistName: "Coldplay", duration: 269, instrumental: false)
        precondition(record.matches(track))
        record.duration = 300
        precondition(!record.matches(track))
        print("PASS LRC timestamps, multiple tags, seeks, blank lines, offsets, version matching")
        if CommandLine.arguments.contains("--network") {
            let live = try await Library().lyrics(for: track)
            precondition(Timeline(live?.syncedLyrics ?? "").lines.count > 5)
            print("PASS LRCLIB synced lyrics")
        }
    }
}
