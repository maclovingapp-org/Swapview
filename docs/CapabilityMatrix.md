# Swapview capability matrix

What Swapview can and can't do with public APIs only (no private window-server or Accessibility calls; see
DECISIONS.md #2). "Verified" says how each row was checked; rows marked *not yet verified on screen* depend
on real apps, Spaces and permissions and are listed in OWNER-TODO.md.

## Listing

| Window | Listed? | Title from | Notes |
|---|---|---|---|
| On the current Space, any display | Yes | Accessibility (`kAXTitleAttribute`) | Paired with the window server's window by frame within its app; identical frames pair front to back. Unit tested with a fixture list. |
| Minimized | Yes (switch in Settings) | Accessibility | AX lists minimized windows; tagged "Minimized". |
| App hidden (⌘H) | Yes (switch in Settings) | Accessibility | Tagged "Hidden". |
| Another Space / another app's full-screen Space | Yes, if Swapview has seen it on screen since launch, or Screen Recording is allowed | Remembered title, or `kCGWindowName` with Screen Recording | AX only reports the current Space's windows. Off-screen layer-0 windows that Swapview has never seen are skipped: without private calls they can't be told apart from invisible helper windows. |
| Palettes, sheets, popovers, system dialogs | No | n/a | Only `AXStandardWindow` and `AXDialog` subroles. |
| Agent / menu bar apps' windows | No | n/a | Only apps with a Dock presence (`.regular`). |
| Windows smaller than 80 × 50, transparent, or above layer 0 | No | n/a | Overlays, the menu bar, the Dock. |
| An app that doesn't answer Accessibility within 0.25 s | Its on-screen windows only | `kCGWindowName` (Screen Recording) or remembered title, else the app name | So a hung app never holds up the panel. |

## Switching

| Case | What happens | Limits |
|---|---|---|
| Window on this Space | AX: unminimize if needed, set main, raise; app frontmost via AX and `NSRunningApplication.activate` | Some apps bring their own front window forward on activation; Swapview raises its window once more after. |
| Minimized | Unminimized, then as above | |
| Hidden app | `unhide()`, then as above | |
| Another Space | Activates the app, so macOS moves to a Space where it has windows; after the Space change (`activeSpaceDidChangeNotification`) Swapview finds the window by its number and raises it | If the app has windows on several Spaces, macOS picks the Space; when that isn't the window's Space, the app is activated but the window can't be reached without private calls. macOS's "When switching to an application, switch to a Space with open windows" must be on (the default). |

## Actions from the panel

| Action | API | Notes |
|---|---|---|
| W Close | Presses the window's close button (`kAXCloseButtonAttribute` → `AXPress`) | The app's own unsaved-changes prompt appears as usual. Not possible for windows on other Spaces (no AX element): the panel says so. |
| M Minimize | `kAXMinimizedAttribute = true` | Same Space limit. |
| H Hide | `NSRunningApplication.hide()` | Works for any app. |
| Q Quit | `NSRunningApplication.terminate()` | Polite quit; the app may ask to save. The panel updates when the app is gone. |

## Shortcuts

| Feature | API | Notes |
|---|---|---|
| ⌥Tab, ⌥\` (and Shift to reverse) | Carbon `RegisterEventHotKey` | No permission. Refused combinations (another app has them) are reported in Settings. |
| ⌘Tab takeover | Session `CGEventTap` at the head, swallowing ⌘Tab key down and up | Needs Accessibility. If the tap can't be made, Settings says why and ⌥Tab keeps working. Turning it off removes the tap and the macOS switcher returns at once. *Not yet verified on screen* (needs Accessibility for this build). |
| Release to switch | Panel key window's `flagsChanged`, plus a global flags monitor as a backstop | A release during the snapshot switches straight away without showing the panel. |

## Pictures

| Case | Behaviour |
|---|---|
| Screen Recording allowed | `SCShareableContent` once per opening, then `SCScreenshotManager.captureImage` one window at a time, six in parallel, selection first, after the panel is on screen. The last picture per window is kept in memory (up to 90). |
| Minimized window | Not captured; shows its last picture if Swapview has one, else the silhouette. |
| Not allowed | Silhouette (window proportions) and app icon. No ScreenCaptureKit call is made, so no prompt. |
| Granted while running | Pictures appear at the next opening if macOS reports the grant; otherwise Settings › Pictures shows "Waiting for restart" with Restart Swapview. |
| Panel closed | No capture at all; any capture in flight is cancelled. |

## Checked on screen (14 Nov 2026, this Mac, Debug build)

- **Held shortcut with real key events** (generated windows): ⌥Tab opens in held mode and the panel takes
  the keys without activating Swapview; Tab, arrows and W work while held; letting go switches; a quick ⌥Tab
  goes to the previous window; ⌥⇧Tab starts at the end; Esc cancels; typing latches the panel; ⌥` shows one
  app. Letting go needed a fix: the panel missed the modifier release, so Swapview also checks the modifier
  state while the panel is open (DECISIONS.md #18).
- **Opening time:** 23 to 72 ms with 24 generated windows (target 80 ms).
- **Without Accessibility** (this build isn't allowed yet): the panel opens in 11 ms with "Swapview needs
  Accessibility" and lists nothing.
- **Idle:** 0.0 % CPU, about 110 MB resident (Debug build) over 30 s with the panel closed.
- **Not checked yet:** real windows, the ⌘Tab takeover and window pictures, which need Accessibility and Screen
  Recording for this build (OWNER-TODO.md).
