# Senada

A native macOS menu bar app for displaying synced Spotify Desktop lyrics while you work in other apps.

## Screenshots

The popover automatically follows **macOS System Settings → Appearance** (no manual theme switch inside the app).

| Popover (System Light) | Popover (System Dark) |
| :---: | :---: |
| ![Senada menu bar popover in macOS Light mode](docs/popover-light.png) | ![Senada menu bar popover in macOS Dark mode](docs/popover-dark.png) |

![Senada floating Widget mode](docs/widget.png)

![Senada desktop Subtitle mode](docs/subtitle.png)

## Features

- **Subtitle mode**: Transparent, click-through lyrics overlay with built-in and custom saved presets (`Default`, `Outlined`, `Cinema`, `Pill`, `Lembayung`), font family, weight/style, italic, uppercase, alignment, size (`14–72 pt`), letter spacing, opacity, optional backdrop pill with color, crisp outer text border (toggle, color, width `0.5–8 pt`, opacity), drop shadow (toggle, color, opacity, blur), horizontal margin (`0–240 pt`), optional drag-on-screen positioning, vertical position, and **multi-monitor support** (`Primary display`, `Active screen`, `All displays`, or a specific monitor).
- **Widget mode**: Floating, resizable lyrics panel with album artwork, playback controls, customizable font family, weight/style, italic, independent text size (`14–48 pt`), text color (or automatic contrast), opacity, background opacity, width (`280–960 pt`), height (`150–640 pt` or auto), and drag-to-move positioning.
- **Cross-app Touch Bar lyrics**: Keep synced lyrics on your Touch Bar even when Desktop display is set to **Off** and as you switch apps (requires a Mac with a Touch Bar). Customize font family, text size (`11–22 pt`), text color, and playback buttons.
- **Native menu bar popover**: Adapts to system Light and Dark appearance with native macOS controls, direct numeric input beside every slider, collapsible Subtitle sections with a live mini-preview (`Background` dark/light swatch switch), and a quick **Preset** switcher on the main popover.
- **Global shortcuts & auto-hide**: Press `Control + Option + L` to hide or show lyrics, and `Control + Option + M` to cycle Desktop mode (`Subtitle → Widget → Off`). Pausing Spotify automatically hides the overlay and releases the Touch Bar, and **Hide in apps** lets you auto-hide lyrics for specific foreground apps.
- **Lyric timing offset**: Adjust global sync offset (`-4.0 s` to `+4.0 s`) or set a per-song timing override when a track runs early or late.
- **Local preview mode**: Test appearance and timing with the built-in sample track (*Sample Track*) without changing Spotify playback.

## Requirements

- macOS 14.0 or later (built and tested on Apple Silicon, macOS 26.0.1)
- Spotify Desktop
- Xcode (to build from source)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (optional — only needed if you modify `project.yml` or add/remove source files)

## Usage

1. Launch **Spotify Desktop** and **Senada**.
2. Grant Automation permission when macOS prompts so Senada can read playback state and control Spotify. You can change this later in **System Settings → Privacy & Security → Automation → Senada → Spotify**.
3. Click the **S** icon in the menu bar:
   - Choose **Off**, **Subtitle**, or **Widget** under **Desktop** (or press `⌃⌥M` to cycle modes). When **Subtitle** is active, use the quick **Preset** switcher right below.
   - Toggle **Touch Bar** independently (it works even when Desktop is **Off**).
   - Open **Appearance** to switch between **Subtitle**, **Widget**, and **Touch Bar** tabs and customize presets (including saving custom presets), fonts, styles, colors, border, shadows, opacity, backdrop color, horizontal margin, display monitor, and dimensions (with direct numeric input beside every slider and a per-tab **Reset** button).
   - Open **Lyric timing** to shift sync offset globally (**All songs**) or override it for the current track (**This song**).
   - Click **Hide lyrics** (`⌃⌥L`) to toggle all lyric displays.
   - Open the gear menu for **Preview lyrics**, **Touch Bar playback buttons**, **Cycle desktop mode** (`⌃⌥M`), **Hide in apps**, playback controls, and **Quit Senada** (`⌘Q`).
4. In **Widget** mode, drag the track title or cover art to reposition the panel, and drag the edges or bottom-right corner handle to resize it. In **Subtitle** mode, enable **Drag on screen** under **Placement** to adjust vertical height by dragging directly.

## Download

Prebuilt Apple Silicon (`arm64`) releases are available on [GitHub Releases](https://github.com/algavania/senada/releases/latest).

1. Download `Senada-1.2.0-arm64.dmg` (recommended) and open it, then drag **Senada** into **Applications**.
   - Alternatively, download `Senada-1.2.0-arm64.zip`, unzip it, and move `Senada.app` to `/Applications` or `~/Applications`.
2. Because release builds are **ad-hoc signed** (`-`), macOS Gatekeeper may block the first launch. Open it via **System Settings → Privacy & Security → Open Anyway** (or run `xattr -dr com.apple.quarantine /Applications/Senada.app`).

## Build from source

Open `Senada.xcodeproj` in Xcode, or build the Release app bundle (`arm64`) from the project root:

```sh
./build.sh
open build/Build/Products/Release/Senada.app
```

Notes:
- The Xcode project is included. Run `xcodegen generate` after changing `project.yml` or adding/removing source files.
- If you fork or sign the app yourself, update `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` and regenerate the Xcode project.
- Close any older running instance before launching a newly built version.
- Builds produced by `./build.sh` are **ad-hoc signed** (`-`). If you share or download an ad-hoc build outside your own Mac, macOS Gatekeeper may block it until approved in **System Settings → Privacy & Security → Open Anyway**, and macOS may prompt for Spotify Automation permission again after rebuilding.

### Regenerating the app icon

The app icon, menu bar mark, and widget placeholder artwork share the vector shape defined in `Sources/Lembayung.swift`. After modifying it, regenerate `Sources/Senada.icns` before building:

```sh
./Tools/icon.sh
```

## Verification

```sh
./Tests/test.sh            # Offline LRC parsing and line-matching tests
./Tests/test.sh --network  # Verifies LRCLIB lookup against one sample track
./Tests/smoke.sh --render  # Renders settings and widget snapshots into build/ without taking over the Touch Bar
./Tests/smoke.sh           # Full smoke test using local preview (switches focus to Finder/VS Code if open)
```

Close any running instance of Senada before running `./Tests/smoke.sh` on a Touch Bar Mac.

## Privacy & limitations

- **Apple Events**: Senada reads the current track metadata and playback position from Spotify Desktop via Apple Events and sends play/pause, previous, and next commands.
- **Album artwork**: Widget mode fetches cover art over HTTPS from Spotify CDN URLs. If unavailable, Senada shows the **S** monogram.
- **Lyrics lookup**: Track title, artist, album, and duration are sent to [LRCLIB](https://lrclib.net/docs). No account, Spotify API token, or microphone access is required. Results are cached in memory; user preferences are stored in `UserDefaults`.
- **Sync availability**: Line-by-line sync depends on LRCLIB data. When only unsynced lyrics are available, use the **Read** link in the popover status row to view them.
- **Touch Bar private API**: Cross-app Touch Bar display relies on private AppKit APIs (`Sources/Bridge.m`) with runtime selector checks. macOS may reclaim the Touch Bar or change these APIs in future updates; toggle **Touch Bar** off and on if needed. Desktop modes continue to work if the API is unavailable.

## License

MIT — see [LICENSE](LICENSE).
