import SwiftUI

struct SettingsView: View {
    enum Page: String { case main = "Senada", appearance = "Appearance", timing = "Lyric timing" }
    enum StyleTab: String, CaseIterable { case subtitle = "Subtitle", widget = "Widget", touch = "Touch Bar" }
    @ObservedObject var player: Player
    @State private var page: Page
    @State private var styleTab: StyleTab
    @State private var showPlain = false

    init(player: Player, page: Page = .main, styleTab: StyleTab? = nil) {
        self.player = player
        _page = State(initialValue: page)
        let initialTab: StyleTab
        if let styleTab {
            initialTab = styleTab
        } else {
            switch player.prefs.mode {
            case .subtitle: initialTab = .subtitle
            case .widget: initialTab = .widget
            case .off: initialTab = .touch
            }
        }
        _styleTab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch page {
            case .main: main
            case .appearance: appearance
            case .timing: timing
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .frame(width: 304)
        .onDisappear { page = .main }
    }

    @ViewBuilder private var main: some View {
        HStack(spacing: 8) {
            Text("Senada")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Menu {
                Button(player.preview ? "End preview" : "Preview lyrics") { player.togglePreview() }
                Toggle("Touch Bar playback buttons", isOn: $player.prefs.controls)
                if player.track != nil {
                    Divider()
                    Button(player.isPlaying ? "Pause" : "Play") { player.control(.toggle) }
                    Button("Previous track") { player.control(.previous) }
                    Button("Next track") { player.control(.next) }
                }
                Divider()
                Button("Quit Senada") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Preview, playback controls and quit")
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, 8)
        .padding(.top, 2)
        .padding(.bottom, (player.preview || !player.isPlaying || !player.ready) ? 4 : 10)

        if player.preview || !player.isPlaying || !player.ready {
            playbackStatus
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
        }

        sectionLabel("Desktop")
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

        modes
            .padding(.horizontal, 8)
            .padding(.bottom, 10)

        Toggle(isOn: $player.prefs.touch) {
            Text("Touch Bar")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .help(player.barStatus)

        if player.prefs.touch && (player.barStatus.hasPrefix("API") || player.barStatus.hasPrefix("Hidden by")) {
            Text(player.barStatus)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .padding(.top, 2)
                .padding(.bottom, 4)
        }

        divider
        link(.appearance)
        link(.timing, value: timingLabel)
        divider

        Button { player.hidden.toggle() } label: {
            HStack(spacing: 6) {
                Image(systemName: player.hidden ? "eye" : "eye.slash")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                Text(player.hidden ? "Show lyrics" : "Hide lyrics")
                Spacer()
                Text("⌃⌥L")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle())
        .help("Control + Option + L")
    }

    private var divider: some View {
        Divider()
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
    }

    private var modeBinding: Binding<Mode> {
        Binding(
            get: { player.prefs.mode },
            set: {
                player.prefs.mode = $0
                player.hidden = false
            }
        )
    }

    private var modes: some View {
        NativeSegmentedControl(selection: modeBinding)
            .frame(maxWidth: .infinity)
            .frame(height: 24)
    }

    private func link(_ target: Page, value: String? = nil) -> some View {
        Button {
            if target == .appearance {
                switch player.prefs.mode {
                case .subtitle: styleTab = .subtitle
                case .widget: styleTab = .widget
                case .off: styleTab = .touch
                }
            }
            page = target
        } label: {
            HStack(spacing: 6) {
                Text(target.rawValue)
                Spacer()
                if let value {
                    Text(value)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle())
    }

    private var back: some View {
        HStack(spacing: 6) {
            Button { page = .main } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(IconHoverStyle())
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Back")
            Text(page.rawValue)
                .font(.system(size: 13, weight: .semibold))
            Spacer()
        }
    }

    private var appearance: some View {
        VStack(alignment: .leading, spacing: 10) {
            back
            NativeTabControl(selection: $styleTab)
                .frame(maxWidth: .infinity)
                .frame(height: 24)

            VStack(alignment: .leading, spacing: 8) {
                switch styleTab {
                case .subtitle: subtitleControls
                case .widget: widgetControls
                case .touch: touchControls
                }
            }
            .padding(.vertical, 2)

            Divider()
            HStack {
                Button("Reset") {
                    switch styleTab {
                    case .subtitle: player.prefs.resetSubtitle()
                    case .widget: player.prefs.resetWidget()
                    case .touch: player.prefs.resetTouch()
                    }
                }
                .controlSize(.small)
                Spacer()
                previewButton
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }

    @ViewBuilder private var subtitleControls: some View {
        let presetBinding = Binding<SubtitlePreset?>(
            get: { player.prefs.activeSubtitlePreset },
            set: { preset in
                guard let preset else { return }
                var next = player.prefs
                preset.apply(to: &next)
                player.prefs = next
            }
        )

        sectionLabel("Font")
        HStack(spacing: 8) {
            Text("Preset")
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            PresetPopUpButton(selection: presetBinding)
                .frame(maxWidth: .infinity)
                .frame(height: 22)
        }
        fontPicker($player.prefs.subtitleFont)
        weightPicker($player.prefs.subtitleWeight)
        HStack(spacing: 12) {
            Toggle("Italic", isOn: $player.prefs.subtitleItalic)
                .toggleStyle(.checkbox)
            Toggle("Uppercase", isOn: $player.prefs.subtitleUppercase)
                .toggleStyle(.checkbox)
            Spacer()
        }
        .font(.system(size: 12))
        .controlSize(.small)

        HStack(spacing: 8) {
            Text("Align")
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            Picker("Alignment", selection: $player.prefs.subtitleAlignment) {
                ForEach(LyricAlignment.allCases, id: \.self) { alignment in
                    Text(alignment.rawValue).tag(alignment)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
        }

        slider("Size", $player.prefs.size, 14...72, 1, "\(Int(player.prefs.size)) pt")
        slider("Spacing", $player.prefs.subtitleTracking, -2...8, 0.2, String(format: "%+.1f pt", player.prefs.subtitleTracking))
        slider("Height", $player.prefs.elevation, 0...1, 0.01, percent(player.prefs.elevation))

        Divider()
        sectionLabel("Color & Backdrop")
        colorRow("Text color", colorBinding($player.prefs.subtitleColor))
        slider("Opacity", $player.prefs.opacity, 0.15...1, 0.05, percent(player.prefs.opacity))
        slider("Backdrop", $player.prefs.subtitleBackground, 0...1, 0.05, percent(player.prefs.subtitleBackground))
        if player.prefs.subtitleBackground > 0 {
            colorRow("Bg color", colorBinding($player.prefs.subtitleBackgroundColor))
        }

        Divider()
        HStack {
            sectionLabel("Border")
            Spacer()
            Toggle("", isOn: $player.prefs.subtitleStroke)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
                .accessibilityLabel("Enable subtitle border")
        }
        if player.prefs.subtitleStroke {
            colorRow("Color", colorBinding($player.prefs.subtitleStrokeColor))
            slider("Width", $player.prefs.subtitleStrokeWidth, 0.5...8, 0.5, String(format: "%.1f pt", player.prefs.subtitleStrokeWidth))
            slider("Opacity", $player.prefs.subtitleStrokeOpacity, 0...1, 0.05, percent(player.prefs.subtitleStrokeOpacity))
        }

        Divider()
        HStack {
            sectionLabel("Shadow")
            Spacer()
            Toggle("", isOn: $player.prefs.subtitleShadow)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
                .accessibilityLabel("Enable subtitle shadow")
        }
        if player.prefs.subtitleShadow {
            colorRow("Color", colorBinding($player.prefs.subtitleShadowColor))
            slider("Opacity", $player.prefs.subtitleShadowOpacity, 0...1, 0.05, percent(player.prefs.subtitleShadowOpacity))
            slider("Blur", $player.prefs.subtitleShadowRadius, 0...20, 1, "\(Int(player.prefs.subtitleShadowRadius)) pt")
        }
    }

    @ViewBuilder private var widgetControls: some View {
        let effectiveWidgetColor = Binding<Color>(
            get: {
                (player.prefs.widgetColor?.color) ?? (player.prefs.background < 0.45 ? .white : .lavender)
            },
            set: { player.prefs.widgetColor = RGBColor($0) }
        )
        let heightBinding = Binding<Double>(
            get: { player.prefs.resolvedWidgetHeight },
            set: { player.prefs.widgetHeight = $0 }
        )

        sectionLabel("Font")
        fontPicker($player.prefs.widgetFont)
        weightPicker($player.prefs.widgetWeight)
        HStack {
            Toggle("Italic", isOn: $player.prefs.widgetItalic)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))
                .controlSize(.small)
            Spacer()
        }
        slider("Text size", $player.prefs.widgetSize, 14...48, 1, "\(Int(player.prefs.widgetSize)) pt")
        HStack(spacing: 8) {
            Text("Text color")
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            ColorPicker("", selection: effectiveWidgetColor, supportsOpacity: false)
                .labelsHidden()
                .controlSize(.small)
            Spacer()
            if player.prefs.widgetColor != nil {
                Button("Auto") { player.prefs.widgetColor = nil }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
            } else {
                Text("Auto")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }

        Divider()
        sectionLabel("Card")
        slider("Opacity", $player.prefs.opacity, 0.2...1, 0.05, percent(player.prefs.opacity))
        slider("Background", $player.prefs.background, 0...1, 0.01, percent(player.prefs.background))
        slider("Width", $player.prefs.width, Preferences.defaultWidgetMinWidth...Preferences.defaultWidgetMaxWidth, 2, "\(Int(player.prefs.width)) pt")
        slider("Height", heightBinding, Preferences.defaultWidgetMinHeight...Preferences.defaultWidgetMaxHeight, 2, "\(Int(heightBinding.wrappedValue)) pt")
        HStack(spacing: 8) {
            Text("Drag title to move, corner to resize.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Button("Reset size") {
                    player.prefs.width = 354
                    player.prefs.widgetHeight = nil
                }
                .buttonStyle(.link)
                Button("Reset position") { player.prefs.origin = nil }
                    .buttonStyle(.link)
            }
        }
        .font(.system(size: 11))
    }

    @ViewBuilder private var touchControls: some View {
        sectionLabel("Font")
        fontPicker($player.prefs.touchFont)
        slider("Text size", $player.prefs.touchSize, 11...22, 1, "\(Int(player.prefs.touchSize)) pt")
        colorRow("Text color", colorBinding($player.prefs.touchColor))

        Divider()
        Toggle(isOn: $player.prefs.controls) {
            Text("Touch Bar buttons")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private func colorBinding(_ target: Binding<RGBColor>) -> Binding<Color> {
        Binding(
            get: { target.wrappedValue.color },
            set: { target.wrappedValue = RGBColor($0) }
        )
    }

    private func colorRow(_ name: String, _ selection: Binding<Color>) -> some View {
        HStack(spacing: 8) {
            Text(name)
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            ColorPicker("", selection: selection, supportsOpacity: false)
                .labelsHidden()
                .controlSize(.small)
            Spacer()
        }
    }

    private func fontPicker(_ selection: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Text("Family")
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            FontPopUpButton(selection: selection)
                .frame(maxWidth: .infinity)
                .frame(height: 22)
        }
    }

    private func weightPicker(_ selection: Binding<LyricWeight>) -> some View {
        HStack(spacing: 8) {
            Text("Style")
                .font(.system(size: 12))
                .frame(width: 72, alignment: .leading)
            WeightPopUpButton(selection: selection)
                .frame(maxWidth: .infinity)
                .frame(height: 22)
        }
    }

    private var timingLabel: String {
        String(format: "%+.1f s", abs(player.prefs.offset) < 0.05 ? 0 : player.prefs.offset)
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: 10) {
            back
            Text("If lyrics appear late, move the slider to the right. Applies to all songs and displays.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            slider("Offset", $player.prefs.offset, -4...4, 0.1, timingLabel)
                .padding(.vertical, 2)
            HStack {
                Button("Reset timing") { player.prefs.offset = 0 }
                    .controlSize(.small)
                    .disabled(abs(player.prefs.offset) < 0.05)
                Spacer()
                previewButton
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }

    private var previewButton: some View {
        Button(player.preview ? "End preview" : "Preview lyrics") { player.togglePreview() }
            .controlSize(.small)
    }

    private var playbackStatus: some View {
        HStack(spacing: 8) {
            Text(player.preview ? "Sample lyrics" : player.status)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if player.preview {
                Button("End") { player.togglePreview() }
                    .buttonStyle(.link)
            } else if player.denied {
                Button("Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                }
                .buttonStyle(.link)
            } else if player.track == nil {
                Button("Open Spotify") {
                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Spotify.bundle) {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.link)
            } else if !player.isPlaying {
                Button("Resume") { player.control(.toggle) }
                    .buttonStyle(.link)
            } else if player.plain != nil {
                Button("Read") { showPlain.toggle() }
                    .buttonStyle(.link)
                    .popover(isPresented: $showPlain) {
                        ScrollView { Text(player.plain ?? "").textSelection(.enabled).padding() }
                            .frame(width: 320, height: 360)
                    }
            } else if player.canRetry {
                Button("Retry") { player.retry() }
                    .buttonStyle(.link)
            }
        }
        .font(.system(size: 11.5))
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    private func slider(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                        _ step: Double, _ label: String) -> some View {
        let stepped = Binding<Double>(
            get: { value.wrappedValue },
            set: { value.wrappedValue = min(range.upperBound, max(range.lowerBound, ($0 / step).rounded() * step)) }
        )
        return HStack(spacing: 8) {
            Text(name)
                .frame(width: 72, alignment: .leading)
            Slider(value: stepped, in: range)
                .controlSize(.small)
                .accessibilityLabel(name)
                .accessibilityValue(label)
                .accessibilityAdjustableAction { direction in
                    stepped.wrappedValue += direction == .increment ? step : -step
                }
            Text(label)
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .trailing)
                .onTapGesture(count: 2) { if range.lowerBound < 0 { value.wrappedValue = 0 } }
        }
        .font(.system(size: 12))
    }
}

private struct NativeSegmentedControl: NSViewRepresentable {
    @Binding var selection: Mode

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(
            labels: Mode.allCases.map(\.rawValue),
            trackingMode: .selectOne,
            target: context.coordinator,
            action: #selector(Coordinator.changed(_:))
        )
        control.segmentDistribution = .fillEqually
        control.setAccessibilityLabel("Desktop display mode")
        control.selectedSegment = Mode.allCases.firstIndex(of: selection) ?? 0
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        let index = Mode.allCases.firstIndex(of: selection) ?? 0
        if control.selectedSegment != index { control.selectedSegment = index }
    }

    final class Coordinator: NSObject {
        var selection: Binding<Mode>
        init(selection: Binding<Mode>) { self.selection = selection }
        @objc func changed(_ sender: NSSegmentedControl) {
            guard Mode.allCases.indices.contains(sender.selectedSegment) else { return }
            selection.wrappedValue = Mode.allCases[sender.selectedSegment]
        }
    }
}

private struct PresetPopUpButton: NSViewRepresentable {
    @Binding var selection: SubtitlePreset?

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.controlSize = .small
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        button.cell?.lineBreakMode = .byTruncatingTail
        button.target = context.coordinator
        button.action = #selector(Coordinator.changed(_:))
        button.setAccessibilityLabel("Subtitle preset")
        let menu = NSMenu()
        menu.autoenablesItems = false
        for preset in SubtitlePreset.allCases {
            let item = NSMenuItem(title: preset.rawValue, action: nil, keyEquivalent: "")
            item.representedObject = preset
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let custom = NSMenuItem(title: "Custom", action: nil, keyEquivalent: "")
        custom.isEnabled = false
        menu.addItem(custom)
        button.menu = menu
        select(button, value: selection)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        select(button, value: selection)
    }

    private func select(_ button: NSPopUpButton, value: SubtitlePreset?) {
        let target: NSMenuItem?
        if let value {
            target = button.itemArray.first { ($0.representedObject as? SubtitlePreset) == value }
        } else {
            target = button.itemArray.first { $0.title == "Custom" }
        }
        if let target, button.selectedItem !== target {
            button.select(target)
        }
    }

    final class Coordinator: NSObject {
        var selection: Binding<SubtitlePreset?>
        init(selection: Binding<SubtitlePreset?>) { self.selection = selection }
        @objc func changed(_ sender: NSPopUpButton) {
            guard let preset = sender.selectedItem?.representedObject as? SubtitlePreset else { return }
            selection.wrappedValue = preset
        }
    }
}

private struct FontPopUpButton: NSViewRepresentable {
    @Binding var selection: String

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.controlSize = .small
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        button.cell?.lineBreakMode = .byTruncatingTail
        button.target = context.coordinator
        button.action = #selector(Coordinator.changed(_:))
        button.setAccessibilityLabel("Font family")
        let menu = NSMenu()
        let system = NSMenuItem(title: "System (SF Pro)", action: nil, keyEquivalent: "")
        system.representedObject = ""
        menu.addItem(system)
        if !FontCatalog.featuredFamilies.isEmpty {
            menu.addItem(.separator())
            for family in FontCatalog.featuredFamilies {
                let item = NSMenuItem(title: family, action: nil, keyEquivalent: "")
                item.representedObject = family
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        for family in FontCatalog.families {
            let item = NSMenuItem(title: family, action: nil, keyEquivalent: "")
            item.representedObject = family
            menu.addItem(item)
        }
        button.menu = menu
        select(button, value: selection)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        select(button, value: selection)
    }

    private func select(_ button: NSPopUpButton, value: String) {
        guard let item = button.itemArray.first(where: { ($0.representedObject as? String) == value }) else { return }
        if button.selectedItem !== item { button.select(item) }
    }

    final class Coordinator: NSObject {
        var selection: Binding<String>
        init(selection: Binding<String>) { self.selection = selection }
        @objc func changed(_ sender: NSPopUpButton) {
            guard let family = sender.selectedItem?.representedObject as? String else { return }
            selection.wrappedValue = family
        }
    }
}

private struct WeightPopUpButton: NSViewRepresentable {
    @Binding var selection: LyricWeight

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.controlSize = .small
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        button.cell?.lineBreakMode = .byTruncatingTail
        button.target = context.coordinator
        button.action = #selector(Coordinator.changed(_:))
        button.setAccessibilityLabel("Font style")
        for weight in LyricWeight.allCases {
            button.addItem(withTitle: weight.rawValue)
            button.lastItem?.representedObject = weight
        }
        select(button, value: selection)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        select(button, value: selection)
    }

    private func select(_ button: NSPopUpButton, value: LyricWeight) {
        guard let item = button.itemArray.first(where: { ($0.representedObject as? LyricWeight) == value }) else { return }
        if button.selectedItem !== item { button.select(item) }
    }

    final class Coordinator: NSObject {
        var selection: Binding<LyricWeight>
        init(selection: Binding<LyricWeight>) { self.selection = selection }
        @objc func changed(_ sender: NSPopUpButton) {
            guard let weight = sender.selectedItem?.representedObject as? LyricWeight else { return }
            selection.wrappedValue = weight
        }
    }
}

private struct NativeTabControl: NSViewRepresentable {
    @Binding var selection: SettingsView.StyleTab

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(
            labels: SettingsView.StyleTab.allCases.map(\.rawValue),
            trackingMode: .selectOne,
            target: context.coordinator,
            action: #selector(Coordinator.changed(_:))
        )
        control.segmentDistribution = .fillEqually
        control.setAccessibilityLabel("Appearance target")
        control.selectedSegment = SettingsView.StyleTab.allCases.firstIndex(of: selection) ?? 0
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        let index = SettingsView.StyleTab.allCases.firstIndex(of: selection) ?? 0
        if control.selectedSegment != index { control.selectedSegment = index }
    }

    final class Coordinator: NSObject {
        var selection: Binding<SettingsView.StyleTab>
        init(selection: Binding<SettingsView.StyleTab>) { self.selection = selection }
        @objc func changed(_ sender: NSSegmentedControl) {
            guard SettingsView.StyleTab.allCases.indices.contains(sender.selectedSegment) else { return }
            selection.wrappedValue = SettingsView.StyleTab.allCases[sender.selectedSegment]
        }
    }
}

private struct MenuRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false
        var body: some View {
            configuration.label
                .foregroundStyle(.primary)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (hovering ? 0.08 : 0)))
                )
                .onHover { hovering = $0 }
        }
    }
}

private struct IconHoverStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        IconButton(configuration: configuration)
    }

    private struct IconButton: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false
        var body: some View {
            configuration.label
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (hovering ? 0.08 : 0)))
                )
                .onHover { hovering = $0 }
        }
    }
}
