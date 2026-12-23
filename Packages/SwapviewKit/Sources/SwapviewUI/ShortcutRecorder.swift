import AppKit
import SwapviewCore
import SwiftUI

/// Shows a shortcut as key caps; click (or press Space when focused) to record a new one. Esc cancels.
/// While it records, the app pauses its global shortcuts (`SettingsModel.recording`) so ⌥Tab can be typed.
public struct ShortcutRecorder: View {
    let field: ShortcutField
    @Bindable var model: SettingsModel
    @State private var monitor: Any?
    @State private var problem: KeyShortcut.Problem?

    public init(field: ShortcutField, model: SettingsModel) {
        self.field = field
        self.model = model
    }

    private var isRecording: Bool { model.recording == field }

    public var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Button {
                isRecording ? stop() : start()
            } label: {
                Group {
                    if isRecording {
                        Text("Type a shortcut")
                            .svFont(.label, .medium)
                            .foregroundStyle(Palette.mark.color)
                    } else {
                        KeyCapRow(model.shortcut(for: field).keyCaps)
                    }
                }
                .padding(.horizontal, Spacing.s)
                .frame(minWidth: 112, minHeight: 30)
                .background(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(Palette.field.color))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .strokeBorder(isRecording ? Palette.mark.color : Palette.controlEdge.color, lineWidth: isRecording ? 2 : 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .modifier(FocusRing(radius: Radius.control))
            .accessibilityLabel(isRecording ? "Recording. Type a shortcut, or press Escape to cancel." : model.shortcut(for: field).spokenName)
            .accessibilityHint("Changes the shortcut")

            if let problem {
                Text(problem.message)
                    .svFont(.caption)
                    .foregroundStyle(Palette.caution.color)
                    .frame(maxWidth: 220, alignment: .trailing)
                    .multilineTextAlignment(.trailing)
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        problem = nil
        model.recording = field
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if model.recording == field { model.recording = nil }
    }

    private func handle(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode == KeyCode.escape, flags.isDisjoint(with: [.command, .option, .control]) {
            stop()
            return
        }
        var modifiers: KeyShortcut.Modifiers = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        let shortcut = KeyShortcut(keyCode: event.keyCode, modifiers: modifiers)
        problem = model.setShortcut(shortcut, for: field)
        if problem == nil { stop() }
    }
}
