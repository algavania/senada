import AppKit
import SwiftUI

private struct DragSurface: NSViewRepresentable {
    class Surface: NSView {
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
    func makeNSView(context: Context) -> NSView { Surface() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct ResizeHandle: NSViewRepresentable {
    let onStart: () -> Void
    let onEnd: (NSRect) -> Void

    class Surface: NSView {
        var onStart: (() -> Void)?
        var onEnd: ((NSRect) -> Void)?
        private var startMouse: NSPoint?
        private var startFrame: NSRect?

        override func resetCursorRects() {
            let cursor: NSCursor
            if #available(macOS 15.0, *) {
                cursor = .frameResize(position: .bottomRight, directions: .all)
            } else {
                cursor = .crosshair
            }
            addCursorRect(bounds, cursor: cursor)
        }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            startMouse = NSEvent.mouseLocation
            startFrame = window.frame
            onStart?()
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window, let startMouse, let startFrame else { return }
            let now = NSEvent.mouseLocation
            let dx = now.x - startMouse.x
            let dy = startMouse.y - now.y
            let width = min(Preferences.defaultWidgetMaxWidth, max(Preferences.defaultWidgetMinWidth, startFrame.width + dx))
            let height = min(Preferences.defaultWidgetMaxHeight, max(Preferences.defaultWidgetMinHeight, startFrame.height + dy))
            let origin = NSPoint(x: startFrame.minX, y: startFrame.maxY - height)
            window.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)).integral, display: true)
        }

        override func mouseUp(with event: NSEvent) {
            defer {
                startMouse = nil
                startFrame = nil
            }
            guard let window, startFrame != nil else { return }
            onEnd?(window.frame)
        }
    }

    func makeNSView(context: Context) -> Surface {
        let view = Surface()
        view.onStart = onStart
        view.onEnd = onEnd
        return view
    }

    func updateNSView(_ view: Surface, context: Context) {
        view.onStart = onStart
        view.onEnd = onEnd
    }
}

private struct Cover: View {
    let url: URL?
    let preview: Bool

    var body: some View {
        Group {
            if preview {
                sample
            } else {
                AsyncImage(url: url, scale: 2) { phase in
                    if let cover = phase.image {
                        cover.resizable().scaledToFill()
                    } else {
                        Color.dusk.overlay(SenadaMark().fill(Color.lavender).frame(width: 22, height: 22))
                    }
                }.id(url)
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .accessibilityHidden(true)
    }

    private var sample: some View {
        ZStack {
            LinearGradient(colors: [.dusk, .lavender, Color(red: 1, green: 0.81, blue: 0.65)],
                           startPoint: .top, endPoint: .bottom)
            Circle().fill(Color(red: 1, green: 0.93, blue: 0.85))
                .frame(width: 9, height: 9).offset(x: 5, y: -3)
            Canvas { context, size in
                let w = size.width, h = size.height
                for i in 0...2 {
                    let y = h * (0.56 + Double(i) * 0.13)
                    var ridge = Path()
                    ridge.move(to: CGPoint(x: 0, y: y))
                    ridge.addCurve(to: CGPoint(x: w, y: y - 3),
                                   control1: CGPoint(x: 0.4 * w, y: y + (i == 1 ? 9 : -11)),
                                   control2: CGPoint(x: 0.68 * w, y: y + (i == 1 ? -14 : 13)))
                    ridge.addLine(to: CGPoint(x: w, y: h))
                    ridge.addLine(to: CGPoint(x: 0, y: h))
                    context.fill(ridge, with: .color(.ink.opacity(0.44 + 0.19 * Double(i))))
                }
            }
        }
    }
}

private struct DesktopBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

struct Overlay: View {
    @ObservedObject var player: Player
    var onResizeStart: (() -> Void)? = nil
    var onResizeEnd: ((NSRect) -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveringWidget = false
    private var prefs: Preferences { player.prefs }
    private var shade: Double { reduceTransparency && prefs.background > 0 ? 1 : prefs.background }

    var body: some View {
        Group {
            if prefs.mode == .widget {
                widget
            } else if prefs.mode == .subtitle {
                subtitleView
            }
        }
        .opacity(prefs.opacity)
        .animation(reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.24), value: player.current)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
    }

    private var subtitleView: some View {
        let raw = player.subtitle
        let text = prefs.subtitleUppercase ? raw.uppercased() : raw
        let font = FontCatalog.swiftUIFont(
            family: prefs.subtitleFont,
            size: prefs.size,
            weight: prefs.subtitleWeight,
            italic: prefs.subtitleItalic
        )
        let shadowAlpha = prefs.subtitleShadow ? prefs.subtitleShadowOpacity : 0
        let shadowColor = prefs.subtitleShadowColor.color.opacity(shadowAlpha)
        let radius = prefs.subtitleShadow ? prefs.subtitleShadowRadius : 0
        return Text(text)
            .font(font)
            .tracking(prefs.subtitleTracking)
            .multilineTextAlignment(prefs.subtitleAlignment.swiftUI)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .foregroundStyle(prefs.subtitleColor.color)
            .shadow(color: shadowColor.opacity(min(1, shadowAlpha * 1.15)), radius: max(0, radius * 0.35), y: 1)
            .shadow(color: shadowColor, radius: radius, y: 2)
            .padding(.horizontal, prefs.subtitleBackground > 0 ? 18 : 12)
            .padding(.vertical, prefs.subtitleBackground > 0 ? 8 : 12)
            .background {
                if prefs.subtitleBackground > 0 {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.black.opacity(prefs.subtitleBackground))
                }
            }
            .frame(maxWidth: .infinity, alignment: prefs.subtitleAlignment.frame)
            .padding(.horizontal, 12)
            .id(text)
            .transition(.opacity)
    }

    private func control(_ icon: String, _ action: Transport, _ label: String) -> some View {
        Button { player.control(action) } label: {
            Image(systemName: icon)
                .font(.system(size: action == .toggle ? 15 : 12))
                .frame(width: 30, height: 32).contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    private var widget: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: 11) {
                    Cover(url: player.playback?.artwork, preview: player.preview)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.track?.title ?? "Senada").font(.system(size: 14, weight: .semibold))
                        Text(player.track?.artist ?? "").font(.system(size: 12)).foregroundStyle(Color.petal.opacity(0.74))
                    }.lineLimit(1)
                    Spacer(minLength: 6)
                }
                .overlay { DragSurface().help("Drag to move") }
                control("backward.fill", .previous, "Previous")
                control("pause.fill", .toggle, "Pause")
                control("forward.fill", .next, "Next")
            }
            Spacer(minLength: 5)
            verse
            Spacer(minLength: 5)
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                let duration = max(1, player.track?.duration ?? 1)
                let ratio = min(1, max(0, (player.playback?.now ?? 0) / duration))
                GeometryReader { geo in
                    Capsule().fill(Color.petal.opacity(0.16))
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.lavender).frame(width: geo.size.width * ratio)
                        }
                }.frame(height: 3)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(1 - shade), radius: 2, y: 1)
        .padding(.horizontal, 22).padding(.vertical, 19)
        .background {
            let mask = RoundedRectangle(cornerRadius: 24)
            ZStack {
                if !reduceTransparency && shade > 0 { DesktopBlur() }
                LinearGradient(colors: [Color.dusk, .ink], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .opacity(reduceTransparency ? 1 : 0.88)
            }
            .clipShape(mask)
            .overlay(mask.strokeBorder(Color.petal.opacity(0.14), lineWidth: 0.8))
            .opacity(shade)
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            ZStack(alignment: .bottomTrailing) {
                Path { path in
                    path.move(to: CGPoint(x: 9, y: 16))
                    path.addLine(to: CGPoint(x: 16, y: 9))
                    path.move(to: CGPoint(x: 13, y: 16))
                    path.addLine(to: CGPoint(x: 16, y: 13))
                }
                .stroke(Color.petal.opacity(hoveringWidget ? 0.55 : 0),
                        style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                .frame(width: 20, height: 20)
                .padding(.trailing, 7)
                .padding(.bottom, 7)
                .allowsHitTesting(false)

                ResizeHandle(
                    onStart: { onResizeStart?() },
                    onEnd: { frame in onResizeEnd?(frame) }
                )
                .frame(width: 22, height: 22)
                .help("Drag to resize")
            }
            .animation(.easeOut(duration: 0.15), value: hoveringWidget)
        }
        .onHover { hoveringWidget = $0 }
    }

    @ViewBuilder private var verse: some View {
        let size = prefs.widgetSize * 0.92
        let current = player.adjacent(0)
        let activeColor = prefs.widgetColor?.color ?? (shade < 0.45 ? Color.white : .lavender)
        let activeFont = FontCatalog.swiftUIFont(
            family: prefs.widgetFont,
            size: size,
            weight: prefs.widgetWeight,
            italic: prefs.widgetItalic
        )
        let lineLimit = prefs.resolvedWidgetHeight >= 260 ? 3 : 2
        if !current.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                neighbor(-1, size)
                Text(current)
                    .font(activeFont)
                    .tracking(-size * 0.02)
                    .foregroundStyle(activeColor)
                    .lineLimit(lineLimit).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(player.current)
                    .transition(.opacity.combined(with: .offset(y: 4)))
                neighbor(1, size)
            }
        } else if player.ready {
            Group {
                if player.adjacent(1).isEmpty { Image(systemName: "music.note") }
                else { Text(player.adjacent(1)) }
            }
            .font(FontCatalog.swiftUIFont(
                family: prefs.widgetFont,
                size: size * 0.8,
                weight: prefs.widgetWeight == .heavy ? .semibold : .medium,
                italic: prefs.widgetItalic
            ))
            .foregroundStyle(Color.petal.opacity(0.76)).lineLimit(2)
        } else {
            Text(player.notice).font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.petal.opacity(0.83)).lineLimit(2)
        }
    }

    private func neighbor(_ delta: Int, _ size: CGFloat) -> some View {
        let neighborWeight: LyricWeight = prefs.widgetWeight == .heavy ? .semibold : .medium
        return Text(player.adjacent(delta))
            .font(FontCatalog.swiftUIFont(
                family: prefs.widgetFont,
                size: size * 0.70,
                weight: neighborWeight,
                italic: prefs.widgetItalic
            ))
            .lineLimit(1).foregroundStyle(Color.petal.opacity(0.68))
            .frame(height: size * 0.88, alignment: .leading)
    }
}

@MainActor final class Desktop: NSObject, NSWindowDelegate {
    private let player: Player
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private var moving = false
    private var resizing = false
    private var placing = false
    private var previous: Preferences?
    var window: NSPanel { panel }

    init(_ player: Player) {
        self.player = player
        super.init()
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        let overlay = Overlay(
            player: player,
            onResizeStart: { [weak self] in self?.resizing = true },
            onResizeEnd: { [weak self] frame in
                guard let self else { return }
                self.resizing = false
                self.persistWidgetFrame(frame)
            }
        )
        panel.contentView = NSHostingView(rootView: overlay)
        panel.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(reposition),
                                              name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func update() {
        let p = player.prefs
        guard player.active && p.mode != .off else {
            if panel.isVisible { panel.orderOut(nil) }
            previous = nil
            return
        }
        if previous?.mode != p.mode ||
            previous?.size != p.size ||
            previous?.width != p.width ||
            previous?.widgetSize != p.widgetSize ||
            previous?.widgetHeight != p.widgetHeight ||
            previous?.elevation != p.elevation ||
            previous?.origin != p.origin ||
            previous?.subtitleShadowRadius != p.subtitleShadowRadius ||
            previous?.subtitleBackground != p.subtitleBackground {
            reposition()
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    @objc private func reposition() {
        guard !moving, !resizing, let screen = NSScreen.screens.first else { return }
        let p = player.prefs
        previous = p
        placing = true
        defer { placing = false }
        let isWidget = p.mode == .widget
        panel.ignoresMouseEvents = !isWidget
        if isWidget {
            panel.styleMask.insert(.resizable)
            panel.minSize = NSSize(width: Preferences.defaultWidgetMinWidth, height: Preferences.defaultWidgetMinHeight)
            panel.maxSize = NSSize(width: Preferences.defaultWidgetMaxWidth, height: Preferences.defaultWidgetMaxHeight)
        } else {
            panel.styleMask.remove(.resizable)
            panel.minSize = .zero
            panel.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        }
        var area = screen.visibleFrame
        let frame: NSRect
        if isWidget {
            let size = NSSize(width: p.width, height: p.resolvedWidgetHeight)
            var origin = p.origin ?? NSPoint(x: area.maxX - size.width - 24, y: area.minY + 28)
            let rect = NSRect(origin: origin, size: size)
            if let target = NSScreen.screens.max(by: { $0.frame.intersection(rect).area < $1.frame.intersection(rect).area }) {
                if target.frame.intersects(rect) { area = target.visibleFrame }
            }
            origin.x = max(area.minX, min(area.maxX - size.width, origin.x))
            origin.y = max(area.minY, min(area.maxY - size.height, origin.y))
            frame = NSRect(origin: origin, size: size)
        } else {
            let extraShadow = max(0.0, p.subtitleShadowRadius * 2.0)
            let extraPill = p.subtitleBackground > 0 ? 12.0 : 0.0
            let height: CGFloat = CGFloat(p.size * 3.0 + 22.0 + extraShadow + extraPill)
            let width = min(1160.0, area.width * 0.9)
            frame = NSRect(x: area.midX - width / 2.0, y: area.minY + (area.height - height) * CGFloat(p.elevation),
                           width: width, height: height)
        }
        panel.setFrame(frame.integral, display: true)
    }

    private func persistWidgetFrame(_ frame: NSRect) {
        guard player.prefs.mode == .widget else { return }
        let width = min(Preferences.defaultWidgetMaxWidth, max(Preferences.defaultWidgetMinWidth, frame.width))
        let height = min(Preferences.defaultWidgetMaxHeight, max(Preferences.defaultWidgetMinHeight, frame.height))
        var next = player.prefs
        next.width = width
        next.widgetHeight = height
        next.origin = frame.origin
        if next != player.prefs {
            previous = next
            player.prefs = next
        }
    }

    func windowWillMove(_ notification: Notification) { moving = !placing && !resizing }
    func windowDidMove(_ notification: Notification) {
        guard !placing && !resizing && player.prefs.mode == .widget else { return }
        moving = false
        if player.prefs.origin != panel.frame.origin { player.prefs.origin = panel.frame.origin }
    }
    func windowWillStartLiveResize(_ notification: Notification) { resizing = !placing }
    func windowDidEndLiveResize(_ notification: Notification) {
        guard !placing && player.prefs.mode == .widget else { return }
        resizing = false
        persistWidgetFrame(panel.frame)
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}
