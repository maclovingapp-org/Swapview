import AppKit
import SwapviewCore
import SwiftUI

/// Swapview's Settings window: a numbered index of sections on the left (like the frame index on a contact
/// sheet), the section's cards on the right.
public struct SettingsView: View {
    @Bindable var model: SettingsModel

    public init(model: SettingsModel) {
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 0) {
            SettingsRail(model: model)
                .frame(width: 212)
            Rectangle().fill(Palette.rule.color).frame(width: 1).ignoresSafeArea()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(model.section.title)
                            .svFont(.title, .semibold)
                            .foregroundStyle(Palette.ink.color)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .svFont(.body)
                            .foregroundStyle(Palette.ink2.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let issue = model.storageIssue {
                        Notice(glyph: .alert, text: issue)
                    }
                    switch model.section {
                    case .general: GeneralSection(model: model)
                    case .windows: WindowsSection(model: model)
                    case .pictures: PicturesSection(model: model)
                    case .excluded: ExcludedSection(model: model)
                    }
                }
                .frame(maxWidth: 560, alignment: .leading)
                .padding(.horizontal, Spacing.xxl)
                .padding(.top, Spacing.xxl + Spacing.l)
                .padding(.bottom, Spacing.xxl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.automatic)
            .background(Palette.paper.color)
        }
        .background(Palette.paper.color)
        .environment(\.swapviewTextScale, model.settings.textSize.scale)
        .tint(Palette.mark.color)
    }

    var subtitle: String {
        switch model.section {
        case .general: "Shortcuts, permissions and startup."
        case .windows: "Which windows the switcher shows."
        case .pictures: "A picture of each window, or its icon and shape."
        case .excluded: "Apps whose windows never appear."
        }
    }
}

// MARK: - Rail

struct SettingsRail: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Spacing.s) {
                GlyphView(.sheet, size: 18)
                    .foregroundStyle(Palette.ink.color)
                Text("Swapview")
                    .svFont(.emphasis, .semibold)
                    .foregroundStyle(Palette.ink.color)
            }
            .padding(.horizontal, Spacing.l + 2)
            .padding(.top, 52)
            .padding(.bottom, Spacing.l)
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(SettingsSection.allCases.enumerated()), id: \.element) { index, section in
                    RailItem(number: index + 1, section: section, isCurrent: model.section == section) {
                        model.section = section
                    }
                }
            }
            .padding(.horizontal, Spacing.s)

            Spacer()

            StatusLabel(status)
                .padding(.horizontal, Spacing.l + 2)
                .padding(.bottom, Spacing.l + 2)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.rail.color)
    }

    var status: StatusLabel.State {
        if model.accessibility != .allowed { return .attention("Needs Accessibility") }
        if model.settings.isPaused { return .neutral("Paused") }
        return .good("Ready")
    }
}

struct RailItem: View {
    let number: Int
    let section: SettingsSection
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s + 2) {
                Text(String(format: "%02d", number))
                    .svFont(.micro, .medium, tabular: true)
                    .foregroundStyle(isCurrent ? Palette.mark.color : Palette.ink3.color)
                    .frame(width: 16, alignment: .leading)
                GlyphView(section.glyph, size: 15)
                    .foregroundStyle(isCurrent ? Palette.ink.color : Palette.ink2.color)
                Text(section.title)
                    .svFont(.body, isCurrent ? .semibold : .medium)
                    .foregroundStyle(isCurrent ? Palette.ink.color : Palette.ink2.color)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.s + 2)
            .frame(height: 32)
            .background {
                if isCurrent {
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(Palette.surface.color)
                        .overlay(alignment: .leading) {
                            Pill().fill(Palette.mark.color).frame(width: 3, height: 16).offset(x: -1)
                        }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .modifier(FocusRing(radius: Radius.control))
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
    }
}

// MARK: - Shared pieces

/// A highlighted note above the cards (a damaged settings file, a refused shortcut).
struct Notice: View {
    let glyph: Glyph
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            GlyphView(glyph, size: 16)
                .foregroundStyle(Palette.caution.color)
            Text(text)
                .svFont(.label)
                .foregroundStyle(Palette.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Palette.surface.color))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(Palette.caution.color, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}

/// A permission card: what it's for, its live state, and the button that opens the right pane.
struct PermissionCard<Actions: View>: View {
    let glyph: Glyph
    let title: String
    let text: String
    let state: StatusLabel.State
    let actions: Actions

    init(glyph: Glyph, title: String, text: String, state: StatusLabel.State, @ViewBuilder actions: () -> Actions) {
        self.glyph = glyph
        self.title = title
        self.text = text
        self.state = state
        self.actions = actions()
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                HStack(spacing: Spacing.s + 2) {
                    GlyphView(glyph, size: 16).foregroundStyle(Palette.ink.color)
                    Text(title).svFont(.emphasis, .semibold).foregroundStyle(Palette.ink.color)
                    Spacer()
                    StatusLabel(state)
                }
                Text(text)
                    .svFont(.label)
                    .foregroundStyle(Palette.ink2.color)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Spacing.s) { actions }
            }
            .padding(Spacing.l)
        }
    }
}

// MARK: - General

struct GeneralSection: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            if model.accessibility == .allowed {
                Card {
                    SettingRow("Accessibility", detail: "Lets Swapview list windows and bring the one you pick to the front.") {
                        StatusLabel(.good("Allowed"))
                    }
                }
            } else {
                PermissionCard(
                    glyph: .lock, title: "Allow Accessibility",
                    text: "Swapview needs it to list your windows and bring the one you pick to the front. The switcher can’t work without it.",
                    state: .attention("Not allowed yet")
                ) {
                    Button("Open Accessibility Settings") { model.openAccessibilitySettings() }
                        .buttonStyle(SVButtonStyle(.primary))
                }
            }

            VStack(alignment: .leading, spacing: Spacing.s) {
                GroupTitle("Shortcuts")
                Card {
                    SettingRow("Switch windows", detail: shortcutDetail(.switchWindows, fallback: "Hold, press again to move, let go to switch.")) {
                        ShortcutRecorder(field: .switchWindows, model: model)
                    }
                    RowRule()
                    SettingRow("This app’s windows", detail: shortcutDetail(.appWindows, fallback: "Only the front app’s windows.")) {
                        ShortcutRecorder(field: .appWindows, model: model)
                    }
                    RowRule()
                    SwitchRow(
                        "Use Command-Tab",
                        detail: "⌘Tab opens Swapview instead of the macOS app switcher. Turn it off to get the macOS switcher back.",
                        isOn: $model.settings.takeOverCommandTab
                    )
                    if case let .unavailable(reason) = model.commandTab {
                        HStack(alignment: .top, spacing: Spacing.s) {
                            GlyphView(.alert, size: 14).foregroundStyle(Palette.caution.color)
                            Text(reason).svFont(.label).foregroundStyle(Palette.ink.color)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, Spacing.l)
                        .padding(.bottom, Spacing.m)
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            VStack(alignment: .leading, spacing: Spacing.s) {
                GroupTitle("Startup and text")
                Card {
                    SwitchRow(
                        "Open at login", detail: model.openAtLoginProblem ?? "Swapview starts in the menu bar when you log in.",
                        isOn: Binding(get: { model.openAtLogin }, set: { model.setOpenAtLogin($0) })
                    )
                    RowRule()
                    SettingRow("Text size", detail: "For the switcher and Settings.") {
                        SegmentedPicker("Text size", selection: $model.settings.textSize, options: [(.standard, "Default"), (.large, "Large")])
                    }
                }
            }
        }
    }

    func shortcutDetail(_ field: ShortcutField, fallback: String) -> String {
        model.shortcutProblems[field] ?? fallback
    }
}

// MARK: - Windows

struct WindowsSection: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                GroupTitle("Show windows from")
                Card {
                    SettingRow("Spaces", detail: "Picking a window on another Space moves you to that Space.") {
                        SegmentedPicker("Spaces", selection: $model.settings.spaces, options: [(.current, "This Space"), (.all, "All Spaces")])
                    }
                    RowRule()
                    SettingRow("Displays", detail: "This display is the one the switcher opens on.") {
                        SegmentedPicker("Displays", selection: $model.settings.displays, options: [(.current, "This Display"), (.all, "All Displays")])
                    }
                }
            }
            VStack(alignment: .leading, spacing: Spacing.s) {
                GroupTitle("Include")
                Card {
                    SwitchRow("Minimized windows", detail: "Picking one brings it back from the Dock.", isOn: $model.settings.includeMinimized)
                    RowRule()
                    SwitchRow("Windows of hidden apps", detail: "Picking one shows its app again.", isOn: $model.settings.includeHidden)
                }
            }
            Text("Windows are listed most recent first, across all apps.")
                .svFont(.label)
                .foregroundStyle(Palette.ink3.color)
                .padding(.leading, Spacing.xs)
        }
    }
}

// MARK: - Pictures

struct PicturesSection: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            PermissionCard(
                glyph: .picture, title: "Screen Recording", text: permissionText, state: permissionState
            ) {
                switch model.screenRecording {
                case .notAllowed:
                    Button("Allow Screen Recording") { model.requestScreenRecording() }
                        .buttonStyle(SVButtonStyle(.primary))
                    Button("Open Settings") { model.openScreenRecordingSettings() }
                        .buttonStyle(SVButtonStyle(.secondary))
                case .needsRestart:
                    Button("Restart Swapview") { model.restart() }
                        .buttonStyle(SVButtonStyle(.primary))
                    Button("Open Settings") { model.openScreenRecordingSettings() }
                        .buttonStyle(SVButtonStyle(.secondary))
                case .allowed:
                    Button("Open Screen Recording Settings") { model.openScreenRecordingSettings() }
                        .buttonStyle(SVButtonStyle(.secondary))
                }
            }
            Card {
                SwitchRow(
                    "Show window pictures",
                    detail: model.screenRecording == .allowed
                        ? "Turn off to see each window’s icon and shape instead."
                        : "Takes effect once Screen Recording is allowed.",
                    isOn: $model.settings.showThumbnails
                )
            }
            Text("Swapview takes pictures only while the switcher is open, keeps them in memory, and never saves or sends them. macOS reminds you from time to time that Swapview can record the screen; that’s expected.")
                .svFont(.label)
                .foregroundStyle(Palette.ink3.color)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Spacing.xs)
        }
    }

    var permissionState: StatusLabel.State {
        switch model.screenRecording {
        case .allowed: .good("Allowed")
        case .notAllowed: .neutral("Not allowed")
        case .needsRestart: .attention("Waiting for restart")
        }
    }

    var permissionText: String {
        switch model.screenRecording {
        case .allowed:
            "Each frame shows a picture of its window."
        case .notAllowed:
            "Optional. With it, each frame shows a picture of its window. Without it, you see each window’s app icon and shape, and everything else works the same."
        case .needsRestart:
            "If you’ve allowed Swapview in System Settings, macOS applies it after Swapview restarts. If not, allow it there first."
        }
    }
}

// MARK: - Excluded apps

struct ExcludedSection: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text("Windows from these apps never appear in Swapview, for example a password manager or a private browser window you’d rather not show.")
                .svFont(.body)
                .foregroundStyle(Palette.ink2.color)
                .fixedSize(horizontal: false, vertical: true)
            Card {
                if model.excludedApps.isEmpty {
                    Text("No apps are excluded.")
                        .svFont(.body)
                        .foregroundStyle(Palette.ink2.color)
                        .padding(Spacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(model.excludedApps.enumerated()), id: \.element.id) { index, app in
                        if index > 0 { RowRule() }
                        HStack(spacing: Spacing.m) {
                            Group {
                                if let icon = model.icon(app.bundleID) {
                                    Image(nsImage: icon).resizable()
                                } else {
                                    RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.controlEdge.color)
                                }
                            }
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(app.name).svFont(.body, .medium).foregroundStyle(Palette.ink.color)
                                Text(app.bundleID).svFont(.caption).foregroundStyle(Palette.ink3.color)
                            }
                            Spacer()
                            Button {
                                model.settings.include(bundleID: app.bundleID)
                            } label: {
                                HStack(spacing: 4) {
                                    GlyphView(.minus, size: 12)
                                    Text("Remove")
                                }
                            }
                            .buttonStyle(SVButtonStyle(.quiet))
                            .accessibilityLabel("Remove \(app.name)")
                        }
                        .padding(.horizontal, Spacing.l)
                        .padding(.vertical, Spacing.s + 2)
                    }
                }
            }
            AddAppMenu(model: model)
        }
    }
}

struct AddAppMenu: View {
    @Bindable var model: SettingsModel

    var body: some View {
        let candidates = model.runningApps.filter { !model.settings.excludedBundleIDs.contains($0.bundleID) }
        Menu {
            if !candidates.isEmpty {
                Section("Running apps") {
                    ForEach(candidates) { app in
                        Button(app.name) { model.settings.exclude(bundleID: app.bundleID) }
                    }
                }
            }
            Button("Choose an App…") {
                if let app = model.chooseApp() { model.settings.exclude(bundleID: app.bundleID) }
            }
        } label: {
            HStack(spacing: 5) {
                GlyphView(.plus, size: 12)
                Text("Add App")
            }
        }
        .menuStyle(.button)
        .buttonStyle(SVButtonStyle(.secondary))
        .menuIndicator(.hidden)
        .fixedSize()
        .onAppear { model.refreshRunningApps() }
        .accessibilityLabel("Add an app to exclude")
    }
}
