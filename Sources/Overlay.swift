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

struct SubtitleStyle: Equatable {
    let text: String
    let fontFamily: String
    let fontSize: CGFloat
    let weight: LyricWeight
    let italic: Bool
    let tracking: CGFloat
    let alignment: LyricAlignment
    let textColor: RGBColor
    let strokeEnabled: Bool
    let strokeColor: RGBColor
    let strokeWidth: CGFloat
    let strokeOpacity: Double
    let shadowEnabled: Bool
    let shadowColor: RGBColor
    let shadowOpacity: Double
    let shadowRadius: CGFloat

    var hasStroke: Bool { strokeEnabled && strokeWidth > 0 && strokeOpacity > 0 }
    var hasShadow: Bool { shadowEnabled && shadowOpacity > 0 }
    var strokePad: CGFloat { hasStroke ? ceil(strokeWidth) + 1 : 0 }
    var shadowPad: CGFloat { hasShadow ? ceil(shadowRadius * 2.2 + 4) : 0 }
}

private struct SubtitleLayout {
    struct Line {
        let ctLine: CTLine
        let typographicWidth: CGFloat
        let drawLeftOverhang: CGFloat
        let drawRightOverhang: CGFloat
        let ascent: CGFloat
        let descent: CGFloat
        let lineHeight: CGFloat
    }

    let lines: [Line]
    let tightSize: CGSize
    let strokePad: CGFloat
    let shadowPad: CGFloat

    var canvasSize: CGSize {
        CGSize(
            width: ceil(tightSize.width + 2 * (strokePad + shadowPad)),
            height: ceil(tightSize.height + 2 * (strokePad + shadowPad))
        )
    }

    static func compute(for style: SubtitleStyle, maxWidth: CGFloat) -> SubtitleLayout {
        let strokePad = style.strokePad
        let shadowPad = style.shadowPad
        let trimmed = style.text
        guard !trimmed.isEmpty else {
            return SubtitleLayout(lines: [], tightSize: .zero, strokePad: strokePad, shadowPad: shadowPad)
        }

        let available = max(40, maxWidth - 2 * strokePad)
        let minScale: CGFloat = 0.6
        var chosenLines = buildLines(text: trimmed, style: style, size: style.fontSize, maxWidth: available)
        if chosenLines.count > 2 {
            // Find the largest scale factor in [0.6, 1.0] that fits within 2 lines.
            var found = false
            var scale: CGFloat = 0.96
            while scale >= minScale - 0.001 {
                let candidate = buildLines(text: trimmed, style: style, size: style.fontSize * max(minScale, scale), maxWidth: available)
                if candidate.count <= 2 {
                    chosenLines = candidate
                    found = true
                    break
                }
                scale -= 0.04
            }
            if !found {
                let minSize = style.fontSize * minScale
                chosenLines = buildLines(text: trimmed, style: style, size: minSize, maxWidth: available, truncateAtLineLimit: 2)
            }
        }

        let maxLineWidth = chosenLines.map { $0.typographicWidth + $0.drawLeftOverhang + $0.drawRightOverhang }.max() ?? 0
        let totalHeight = chosenLines.reduce(CGFloat(0)) { $0 + $1.lineHeight }
        let strokeGap: CGFloat = style.hasStroke ? style.strokeWidth * 0.6 : 0
        let lineSpacing: CGFloat = chosenLines.count > 1 ? round(style.fontSize * 0.12 + strokeGap) : 0
        let tightHeight = totalHeight + lineSpacing * CGFloat(max(0, chosenLines.count - 1))
        return SubtitleLayout(
            lines: chosenLines,
            tightSize: CGSize(width: ceil(maxLineWidth), height: ceil(tightHeight)),
            strokePad: strokePad,
            shadowPad: shadowPad
        )
    }

    private static func buildLines(
        text: String,
        style: SubtitleStyle,
        size: CGFloat,
        maxWidth: CGFloat,
        truncateAtLineLimit limit: Int? = nil
    ) -> [Line] {
        let font = FontCatalog.nsFont(family: style.fontFamily, size: size, weight: style.weight, italic: style.italic)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .kern: style.tracking,
            NSAttributedString.Key(rawValue: kCTForegroundColorFromContextAttributeName as String): true
        ]
        let attrString = NSAttributedString(string: text, attributes: attrs)
        let typesetter = CTTypesetterCreateWithAttributedString(attrString)
        let nsText = text as NSString
        let totalLength = nsText.length
        var start = 0
        var result: [Line] = []

        while start < totalLength {
            if let limit, result.count == limit - 1 {
                let remaining = CFRange(location: start, length: totalLength - start)
                let rawLine = CTTypesetterCreateLine(typesetter, remaining)
                let width = CGFloat(CTLineGetTypographicBounds(rawLine, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(rawLine))
                let line: CTLine
                if width > maxWidth {
                    let token = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attrs))
                    line = CTLineCreateTruncatedLine(rawLine, Double(maxWidth), .end, token) ?? rawLine
                } else {
                    line = rawLine
                }
                result.append(makeLine(line, fallbackFont: font))
                break
            }

            let count = CTTypesetterSuggestLineBreak(typesetter, start, Double(maxWidth))
            let safeCount = max(1, count)
            let range = CFRange(location: start, length: min(safeCount, totalLength - start))
            let ctLine = CTTypesetterCreateLine(typesetter, range)
            result.append(makeLine(ctLine, fallbackFont: font))
            start += range.length
            while start < totalLength {
                let ch = nsText.character(at: start)
                if ch == 0x20 || ch == 0x0A || ch == 0x0D { start += 1 } else { break }
            }
        }
        return result
    }

    private static func makeLine(_ ctLine: CTLine, fallbackFont: NSFont) -> Line {
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let rawWidth = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading))
        let trailingSpace = CGFloat(CTLineGetTrailingWhitespaceWidth(ctLine))
        let typographicWidth = max(0, rawWidth - trailingSpace)
        let imageBounds = CTLineGetImageBounds(ctLine, nil)
        let leftOverhang = max(0, -imageBounds.minX)
        let rightOverhang = max(0, imageBounds.maxX - typographicWidth)
        let finalAscent = max(ascent, abs(fallbackFont.ascender))
        let finalDescent = max(descent, abs(fallbackFont.descender))
        let lineHeight = ceil(finalAscent + finalDescent + max(0, leading))
        return Line(
            ctLine: ctLine,
            typographicWidth: typographicWidth,
            drawLeftOverhang: leftOverhang,
            drawRightOverhang: rightOverhang,
            ascent: finalAscent,
            descent: finalDescent,
            lineHeight: lineHeight
        )
    }
}

private enum SubtitlePainter {
    static func draw(style: SubtitleStyle, in context: CGContext, bounds: CGRect) {
        context.setAllowsAntialiasing(true)
        context.setShouldAntialias(true)
        context.setAllowsFontSmoothing(true)
        context.setShouldSmoothFonts(true)

        let layout = SubtitleLayout.compute(
            for: style,
            maxWidth: max(40, bounds.width - 2 * style.shadowPad)
        )
        guard !layout.lines.isEmpty else { return }

        let drawContent = {
            let inset = layout.strokePad + layout.shadowPad
            let contentWidth = max(0, bounds.width - 2 * inset)
            let strokeGap: CGFloat = style.hasStroke ? style.strokeWidth * 0.6 : 0
            let lineSpacing: CGFloat = layout.lines.count > 1 ? round(style.fontSize * 0.12 + strokeGap) : 0
            let totalTextHeight = layout.tightSize.height
            var baselineY = bounds.height - inset - max(0, (bounds.height - 2 * inset - totalTextHeight) / 2)

            let fillColor = style.textColor.nsColor.cgColor
            let strokeColor = style.strokeColor.nsColor.withAlphaComponent(style.strokeOpacity).cgColor

            for (index, line) in layout.lines.enumerated() {
                baselineY -= line.ascent
                let visualWidth = line.typographicWidth + line.drawLeftOverhang + line.drawRightOverhang
                let startX: CGFloat
                switch style.alignment {
                case .leading:
                    startX = inset + line.drawLeftOverhang
                case .center:
                    startX = inset + (contentWidth - visualWidth) / 2 + line.drawLeftOverhang
                case .trailing:
                    startX = inset + contentWidth - visualWidth + line.drawLeftOverhang
                }
                let origin = CGPoint(x: startX, y: baselineY)

                context.textMatrix = .identity
                if style.hasStroke {
                    context.saveGState()
                    context.setTextDrawingMode(.stroke)
                    context.setLineWidth(style.strokeWidth * 2)
                    context.setLineJoin(.round)
                    context.setLineCap(.round)
                    context.setStrokeColor(strokeColor)
                    context.textPosition = origin
                    CTLineDraw(line.ctLine, context)
                    context.restoreGState()
                }

                context.saveGState()
                context.setTextDrawingMode(.fill)
                context.setFillColor(fillColor)
                context.textPosition = origin
                CTLineDraw(line.ctLine, context)
                context.restoreGState()

                baselineY -= line.descent
                if index < layout.lines.count - 1 {
                    baselineY -= (line.lineHeight - line.ascent - line.descent) + lineSpacing
                }
            }
        }

        if style.hasShadow {
            let primaryAlpha = min(1, style.shadowOpacity * 1.15)
            let secondaryColor = style.shadowColor.nsColor.withAlphaComponent(style.shadowOpacity).cgColor
            let primaryColor = style.shadowColor.nsColor.withAlphaComponent(primaryAlpha).cgColor

            context.saveGState()
            context.setShadow(offset: CGSize(width: 0, height: -2), blur: style.shadowRadius, color: secondaryColor)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            drawContent()
            context.endTransparencyLayer()
            context.restoreGState()

            if style.shadowRadius > 0 {
                context.saveGState()
                context.setShadow(offset: CGSize(width: 0, height: -1), blur: max(0, style.shadowRadius * 0.35), color: primaryColor)
                context.beginTransparencyLayer(auxiliaryInfo: nil)
                drawContent()
                context.endTransparencyLayer()
                context.restoreGState()
            }
        } else {
            drawContent()
        }
    }
}

private struct SubtitleCanvasLayout: Layout {
    let style: SubtitleStyle

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let proposedWidth = proposal.width ?? 1100
        let maxTextWidth = max(40, proposedWidth - 2 * style.shadowPad)
        return SubtitleLayout.compute(for: style, maxWidth: maxTextWidth).canvasSize
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

struct SubtitleTextView: View {
    let style: SubtitleStyle

    var body: some View {
        SubtitleCanvasLayout(style: style) {
            Canvas(opaque: false, colorMode: .nonLinear, rendersAsynchronously: false) { context, size in
                context.withCGContext { cg in
                    cg.saveGState()
                    cg.translateBy(x: 0, y: size.height)
                    cg.scaleBy(x: 1, y: -1)
                    SubtitlePainter.draw(style: style, in: cg, bounds: CGRect(origin: .zero, size: size))
                    cg.restoreGState()
                }
            }
        }
    }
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
        let style = SubtitleStyle(
            text: text,
            fontFamily: prefs.subtitleFont,
            fontSize: prefs.size,
            weight: prefs.subtitleWeight,
            italic: prefs.subtitleItalic,
            tracking: prefs.subtitleTracking,
            alignment: prefs.subtitleAlignment,
            textColor: prefs.subtitleColor,
            strokeEnabled: prefs.subtitleStroke,
            strokeColor: prefs.subtitleStrokeColor,
            strokeWidth: prefs.subtitleStrokeWidth,
            strokeOpacity: prefs.subtitleStrokeOpacity,
            shadowEnabled: prefs.subtitleShadow,
            shadowColor: prefs.subtitleShadowColor,
            shadowOpacity: prefs.subtitleShadowOpacity,
            shadowRadius: prefs.subtitleShadowRadius
        )
        let shadowPad = style.shadowPad
        return SubtitleTextView(style: style)
            .padding(-shadowPad)
            .padding(.horizontal, prefs.subtitleBackground > 0 ? 18 : 12)
            .padding(.vertical, prefs.subtitleBackground > 0 ? 8 : 12)
            .background {
                if prefs.subtitleBackground > 0 {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(prefs.subtitleBackgroundColor.color.opacity(prefs.subtitleBackground))
                }
            }
            .overlay {
                if prefs.subtitleDrag {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.65), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        .overlay { DragSurface().help("Drag vertically to reposition") }
                }
            }
            .frame(maxWidth: .infinity, alignment: prefs.subtitleAlignment.frame)
            .padding(.horizontal, prefs.subtitleMargin)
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
    private var extraPanels: [NSPanel] = []
    private var moving = false
    private var resizing = false
    private var placing = false
    private var previous: Preferences?
    private var lastScreenIDs: [String] = []
    var window: NSPanel { panel }

    init(_ player: Player) {
        self.player = player
        super.init()
        configure(panel, primary: true)
        NotificationCenter.default.addObserver(self, selector: #selector(reposition),
                                              name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(handleSpaceOrAppChange),
                                                          name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    private func configure(_ target: NSPanel, primary: Bool) {
        target.isOpaque = false
        target.backgroundColor = .clear
        target.hasShadow = false
        target.hidesOnDeactivate = false
        target.level = .floating
        target.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        target.isReleasedWhenClosed = false
        target.ignoresMouseEvents = true
        let overlay = Overlay(
            player: player,
            onResizeStart: primary ? { [weak self] in self?.resizing = true } : nil,
            onResizeEnd: primary ? { [weak self] frame in
                guard let self else { return }
                self.resizing = false
                self.persistWidgetFrame(frame)
            } : nil
        )
        target.contentView = NSHostingView(rootView: overlay)
        if primary { target.delegate = self }
    }

    @objc private func handleSpaceOrAppChange() {
        guard player.active, player.prefs.mode == .subtitle, player.prefs.subtitleDisplay == DisplayCatalog.active else { return }
        update()
    }

    private func hideExtraPanels() {
        for extra in extraPanels { extra.orderOut(nil) }
        extraPanels.removeAll()
    }

    private func targetScreens(for prefs: Preferences) -> [NSScreen] {
        guard prefs.mode == .subtitle else {
            return NSScreen.screens.first.map { [$0] } ?? []
        }
        return DisplayCatalog.resolve(for: prefs.subtitleDisplay)
    }

    func update() {
        let p = player.prefs
        guard player.active && p.mode != .off else {
            if panel.isVisible { panel.orderOut(nil) }
            hideExtraPanels()
            previous = nil
            lastScreenIDs = []
            return
        }
        let screens = targetScreens(for: p)
        let screenIDs = screens.map { DisplayCatalog.identifier(for: $0) }
        if screenIDs != lastScreenIDs ||
            previous?.mode != p.mode ||
            previous?.size != p.size ||
            previous?.width != p.width ||
            previous?.widgetSize != p.widgetSize ||
            previous?.widgetHeight != p.widgetHeight ||
            previous?.elevation != p.elevation ||
            previous?.origin != p.origin ||
            previous?.subtitleDisplay != p.subtitleDisplay ||
            previous?.subtitleDrag != p.subtitleDrag ||
            previous?.subtitleMargin != p.subtitleMargin ||
            previous?.subtitleShadow != p.subtitleShadow ||
            previous?.subtitleShadowRadius != p.subtitleShadowRadius ||
            previous?.subtitleStroke != p.subtitleStroke ||
            previous?.subtitleStrokeWidth != p.subtitleStrokeWidth ||
            previous?.subtitleBackground != p.subtitleBackground {
            reposition()
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if p.mode == .subtitle {
            for extra in extraPanels where !extra.isVisible {
                extra.orderFrontRegardless()
            }
        }
    }

    private func subtitleFrame(on screen: NSScreen, prefs p: Preferences) -> NSRect {
        let area = screen.visibleFrame
        let extraShadow = p.subtitleShadow ? max(0.0, p.subtitleShadowRadius * 2.2 + 4.0) : 0.0
        let extraStroke = p.subtitleStroke ? max(0.0, p.subtitleStrokeWidth * 2.0 + 4.0) : 0.0
        let extraPill = p.subtitleBackground > 0 ? 16.0 : 0.0
        let height: CGFloat = CGFloat(p.size * 3.0 + 24.0 + extraShadow + extraStroke + extraPill)
        let width = min(1160.0, area.width * 0.9)
        return NSRect(x: area.midX - width / 2.0,
                      y: area.minY + (area.height - height) * CGFloat(p.elevation),
                      width: width, height: height).integral
    }

    @objc private func reposition() {
        guard !moving, !resizing else { return }
        let p = player.prefs
        let screens = targetScreens(for: p)
        guard let primaryScreen = screens.first else { return }
        previous = p
        lastScreenIDs = screens.map { DisplayCatalog.identifier(for: $0) }
        placing = true
        defer { placing = false }
        let isWidget = p.mode == .widget
        panel.ignoresMouseEvents = isWidget ? false : !p.subtitleDrag
        if isWidget {
            hideExtraPanels()
            panel.styleMask.insert(.resizable)
            panel.minSize = NSSize(width: Preferences.defaultWidgetMinWidth, height: Preferences.defaultWidgetMinHeight)
            panel.maxSize = NSSize(width: Preferences.defaultWidgetMaxWidth, height: Preferences.defaultWidgetMaxHeight)
            var area = primaryScreen.visibleFrame
            let size = NSSize(width: p.width, height: p.resolvedWidgetHeight)
            var origin = p.origin ?? NSPoint(x: area.maxX - size.width - 24, y: area.minY + 28)
            let rect = NSRect(origin: origin, size: size)
            if let target = NSScreen.screens.max(by: { $0.frame.intersection(rect).area < $1.frame.intersection(rect).area }) {
                if target.frame.intersects(rect) { area = target.visibleFrame }
            }
            origin.x = max(area.minX, min(area.maxX - size.width, origin.x))
            origin.y = max(area.minY, min(area.maxY - size.height, origin.y))
            panel.setFrame(NSRect(origin: origin, size: size).integral, display: true)
        } else {
            panel.styleMask.remove(.resizable)
            panel.minSize = .zero
            panel.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            panel.setFrame(subtitleFrame(on: primaryScreen, prefs: p), display: true)

            let additional = Array(screens.dropFirst())
            while extraPanels.count > additional.count {
                extraPanels.removeLast().orderOut(nil)
            }
            while extraPanels.count < additional.count {
                let extra = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                    backing: .buffered, defer: false)
                configure(extra, primary: false)
                extraPanels.append(extra)
            }
            for (extra, screen) in zip(extraPanels, additional) {
                extra.setFrame(subtitleFrame(on: screen, prefs: p), display: true)
                if player.active && p.mode == .subtitle && !extra.isVisible {
                    extra.orderFrontRegardless()
                }
            }
        }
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
        guard !placing && !resizing else { return }
        moving = false
        if player.prefs.mode == .widget {
            if player.prefs.origin != panel.frame.origin { player.prefs.origin = panel.frame.origin }
        } else if player.prefs.mode == .subtitle && player.prefs.subtitleDrag {
            guard let screen = DisplayCatalog.resolve(for: player.prefs.subtitleDisplay).first else { return }
            let area = screen.visibleFrame
            let height = panel.frame.height
            let travel = max(1, area.height - height)
            let nextElevation = min(1, max(0, Double((panel.frame.minY - area.minY) / travel)))
            if abs(nextElevation - player.prefs.elevation) > 0.005 {
                var next = player.prefs
                next.elevation = (nextElevation * 100).rounded() / 100
                previous = next
                player.prefs = next
            }
        }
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
