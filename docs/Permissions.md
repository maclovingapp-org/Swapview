# Swapview permissions

Swapview asks for a permission only when the feature that needs it is used, and never for more than it
needs. It is not sandboxed (see DECISIONS.md #1), so there are no sandbox entitlements.

## Capability → permission

| Capability | Mechanism | When it's asked | Without it |
|---|---|---|---|
| List windows with titles, minimized state; raise, close and minimize a window; follow focus for the most-recent order | **Accessibility** (TCC, `AXIsProcessTrusted`) | Onboarding page 2, Settings › General, or the switcher's own message | The switcher shows "Swapview needs Accessibility" with a button to the right pane. Nothing else works. **Required.** |
| ⌘Tab takeover (session `CGEventTap` that swallows ⌘Tab) | **Accessibility** (an active keyboard tap needs it; no Input Monitoring) | Only when "Use Command-Tab" is turned on | Settings says why ⌘Tab is still the macOS switcher; ⌥Tab keeps working |
| Notice the modifier being released while another app has focus (`NSEvent` global flags monitor) | **Accessibility** | Same as above | n/a (Accessibility is required) |
| Window pictures (ScreenCaptureKit, one window at a time, only while the panel is open) | **Screen & System Audio Recording** (TCC, `CGPreflightScreenCaptureAccess`) | Onboarding page 3 ("Not Now" until allowed), or Settings › Pictures › Allow Screen Recording | The icon-and-shape sheet; everything else works the same. **Optional.** |
| Titles of windows on other Spaces before Swapview has seen them | Screen Recording (`kCGWindowName`) | as above | Those windows appear once they've been on screen while Swapview runs |
| Global shortcuts ⌥Tab and ⌥` | none (Carbon `RegisterEventHotKey`) | n/a | n/a |
| Open at login | `SMAppService.mainApp` (may ask for approval in Login Items) | Settings › General, off by default | n/a |
| Quit and hide apps | `NSRunningApplication.terminate()` / `.hide()` | n/a | n/a |
| Updates, Report a Problem | network to macloving.app only, through MaclovingKit | n/a | n/a |

## Entitlements (App/Resources/Swapview.entitlements, from project.yml)

| Entitlement | Why |
|---|---|
| `keychain-access-groups` = `$(AppIdentifierPrefix)com.airlystudio.macloving` | MaclovingKit keeps the membership device token in the group every Macloving app shares. Unused while Swapview is free. |
| Hardened Runtime (`ENABLE_HARDENED_RUNTIME`) | Required for notarization. No runtime exceptions. |

No App Sandbox, no `com.apple.security.*` exceptions, no usage-description strings: Accessibility and
Screen Recording have none, and Swapview doesn't use Apple Events, the camera, the microphone or files.

## Not asked for

- **Input Monitoring:** not needed for hot keys or the ⌘Tab tap.
- **Full Disk Access, Automation, Files and Folders:** never.
- **Notifications:** Swapview sends none.

## Privacy

- Window titles and pictures stay in memory while Swapview runs and are never written to disk, logged or sent.
- Logs (`log stream --predicate 'subsystem == "com.macloving.swapview"'`) contain counts and timings, never titles.
- Settings (`~/Library/Application Support/Swapview/settings.json`) hold shortcuts, filters and the bundle IDs
  of excluded apps.
