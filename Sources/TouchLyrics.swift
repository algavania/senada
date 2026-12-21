import AppKit

private final class ScrollingLine: NSView {
    private var started = 0.0
    private var content = NSAttributedString()
    private var currentLine = ""
    private var currentFont = ""
    private var currentSize = 16.0
    private var currentColor = RGBColor.lavender
    private var timer: Timer?
    var tap: (() -> Void)?
    var swipe: ((Bool) -> Void)?

    override var intrinsicContentSize: NSSize { NSSize(width: 360, height: 30) }
    override func mouseUp(with event: NSEvent) { tap?() }
    override func touchesEnded(with event: NSEvent) {
        defer { startX = nil }
        guard let startX, let touch = event.touches(matching: .ended, in: self).first else { return }
        let delta = touch.location(in: self).x - startX
        if abs(delta) > 35 { swipe?(delta < 0) } else { tap?() }
    }
    private var startX: CGFloat?
    override func touchesBegan(with event: NSEvent) {
        startX = event.touches(matching: .began, in: self).first?.location(in: self).x
    }

    func set(_ line: String, fontFamily: String, fontSize: Double, color: RGBColor) {
        let styleChanged = currentFont != fontFamily || currentSize != fontSize || currentColor != color
        guard currentLine != line || styleChanged else { return }
        let lineChanged = currentLine != line
        currentLine = line
        currentFont = fontFamily
        currentSize = fontSize
        currentColor = color
        let font = FontCatalog.nsFont(family: fontFamily, size: CGFloat(fontSize), weight: .semibold, italic: false)
        content = NSAttributedString(string: line, attributes: [
            .font: font,
            .foregroundColor: color.nsColor
        ])
        setAccessibilityLabel(line)
        if lineChanged { started = ProcessInfo.processInfo.systemUptime }
        updateTimer()
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        updateTimer()
    }

    private func updateTimer() {
        let overflow = content.size().width - bounds.width
        if overflow > 0 && timer == nil && bounds.width > 0 {
            timer = Timer.scheduledTimer(withTimeInterval: 1/30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.needsDisplay = true }
            }
        } else if overflow <= 0 || bounds.width <= 0 {
            timer?.invalidate()
            timer = nil
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let size = content.size()
        let extra = size.width - bounds.width
        let delay = max(0, ProcessInfo.processInfo.systemUptime - started - 0.4)
        let x = extra <= 0 ? -extra / 2 : -min(extra, delay * max(60, extra / 2.6))
        content.draw(at: NSPoint(x: x, y: (bounds.height - size.height) / 2))
        if extra > 0 && -x >= extra { timer?.invalidate(); timer = nil }
    }
}

@MainActor final class TouchLyrics: NSObject {
    private let bar = NSTouchBar()
    private let line = ScrollingLine()
    private let item = NSCustomTouchBarItem(identifier: .init("com.algavania.Senada.lyric"))
    private let player: Player
    private var presented = false
    private var checked = false
    private var buttons: [NSButton] = []
    private var since = 0.0
    var visible: Bool { bar.isVisible && item.isVisible }
    var lineWidth: CGFloat { line.visibleRect.width }

    init(_ player: Player) {
        self.player = player
        super.init()
        line.allowedTouchTypes = [.direct]
        line.tap = { [weak player] in player?.control(.toggle) }
        line.swipe = { [weak player] forward in player?.control(forward ? .next : .previous) }
        line.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.distribution = .fill
        line.clipsToBounds = true
        stack.spacing = 5
        stack.widthAnchor.constraint(equalToConstant: 600).isActive = true
        line.setContentHuggingPriority(.defaultLow, for: .horizontal)
        func add(_ symbol: String, _ description: String, _ action: Selector) {
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)!
            let button = NSButton(image: image, target: self, action: action)
            button.widthAnchor.constraint(equalToConstant: 42).isActive = true
            stack.addArrangedSubview(button)
            buttons.append(button)
        }
        add("backward.fill", "Previous", #selector(previous))
        add("pause.fill", "Pause", #selector(pause))
        add("forward.fill", "Next", #selector(next))
        stack.addArrangedSubview(line)
        add("xmark", "Disable Touch Bar lyrics", #selector(close))
        item.view = stack
        bar.templateItems = [item]
        bar.defaultItemIdentifiers = [item.identifier]
    }

    @objc private func previous() { player.control(.previous) }
    @objc private func pause() { player.control(.toggle) }
    @objc private func next() { player.control(.next) }
    @objc private func close() { player.prefs.touch = false }

    func dismiss() {
        if presented { _ = SenadaSetBar(bar, false) }
        presented = false
        checked = false
        line.set("", fontFamily: player.prefs.touchFont, fontSize: player.prefs.touchSize, color: player.prefs.touchColor)
    }

    func update() {
        guard player.active && player.prefs.touch else {
            dismiss()
            status(player.prefs.touch ? (player.hidden ? "Hidden" : "Waiting for playback") : "Disabled")
            return
        }
        guard SenadaBarSupported() else { status("API unavailable on this Mac"); return }
        for button in buttons.prefix(3) where button.isHidden == player.prefs.controls {
            button.isHidden = !player.prefs.controls
        }
        line.set(player.text, fontFamily: player.prefs.touchFont, fontSize: player.prefs.touchSize, color: player.prefs.touchColor)
        if !presented && !checked {
            presented = SenadaSetBar(bar, true)
            since = ProcessInfo.processInfo.systemUptime
            checked = true
        }
        if visible { status("Showing across apps") }
        else if !presented || ProcessInfo.processInfo.systemUptime - since > 1.5 {
            status("Hidden by system • Toggle to retry")
        } else { status("Opening…") }
    }

    private func status(_ value: String) {
        if value != player.barStatus { player.barStatus = value }
    }
}
