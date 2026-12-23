import AppKit
import ApplicationServices
import CoreGraphics
import ServiceManagement

/// Accessibility (required) and Screen Recording (optional, for pictures). Swapview never asks for Input
/// Monitoring: registered hot keys and the ⌘Tab tap work with Accessibility.
@MainActor
enum Permissions {
    static var accessibilityAllowed: Bool { AXIsProcessTrusted() }

    /// Screen Recording as macOS reports it to this process. macOS may only report a new grant after a
    /// restart, which is why Settings offers Restart Swapview.
    static var screenRecordingAllowed: Bool { CGPreflightScreenCaptureAccess() }

    static func openAccessibilitySettings() {
        // Adds Swapview to the list (switched off) without the system alert, so it's there to switch on.
        let options = ["AXTrustedCheckOptionPrompt": false] as CFDictionary // kAXTrustedCheckOptionPrompt
        _ = AXIsProcessTrustedWithOptions(options)
        open("Privacy_Accessibility")
    }

    static func openScreenRecordingSettings() {
        open("Privacy_ScreenCapture")
    }

    /// Asks macOS for Screen Recording: the first time, macOS shows its own prompt and adds Swapview to the
    /// list. Only called when the person turns the feature on.
    static func requestScreenRecording() {
        if !CGRequestScreenCaptureAccess() { openScreenRecordingSettings() }
    }

    private static func open(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Quits and opens Swapview again (for a Screen Recording grant macOS applies only to new processes).
    static func restart() {
        let path = Bundle.main.bundlePath
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 0.6; /usr/bin/open \"$0\"", path]
        try? process.run()
        NSApp.terminate(nil)
    }
}

/// Open at login, with `SMAppService` (off by default).
@MainActor
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns a problem to show, or nil.
    static func set(_ enabled: Bool) -> String? {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            if enabled, SMAppService.mainApp.status == .requiresApproval {
                return "Allow Swapview in System Settings › General › Login Items to finish."
            }
            return nil
        } catch {
            return "macOS didn’t change the login item: \(error.localizedDescription)"
        }
    }
}
