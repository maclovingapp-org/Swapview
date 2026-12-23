# Working on Swapview

## What it does

- **⌥Tab** shows every window, most recently used first, across all apps (Shift reverses).
- **⌥\`** shows only the front app's windows.
- **Optional ⌘Tab takeover** (Settings › General › Use Command-Tab). Turn it off and the macOS switcher is back.
- While open: **Tab / Shift-Tab, arrows, Home/End, hover and click** select; **let go** (or Return) switches;
  **Esc** cancels. **Q** quits the window's app, **W** closes the window, **M** minimizes it, **H** hides its
  app. **Any other letter filters** by app name or title (Space starts an empty filter); while filtering,
  ⌘Q/⌘W/⌘M/⌘H act and Return switches.
- Filters (Settings › Windows): this Space or all Spaces, this display or all displays, minimized windows,
  hidden apps' windows, and excluded apps (Settings › Excluded Apps).
- Pictures of windows with Screen Recording (optional); without it, a complete icon-and-shape sheet.
- Lays out two to sixty windows: frames shrink to a floor, then the sheet scrolls.

## Run, build, test

```bash
./script/build_and_run.sh              # Debug build, launch (menu bar app)
./script/build_and_run.sh --release    # Release configuration
./script/build_and_run.sh --fixtures 20  # Debug with 20 generated windows (no real windows touched)
./script/build_and_run.sh --verify     # fixtures + automated checks through the Debug hook
./script/test.sh                       # unit tests + offscreen renders (headless)
```

DerivedData is kept at `~/Library/Developer/Xcode/DerivedData/Swapview-local` (never on the SMB share).
`project.yml` (XcodeGen) is the source of truth; run `xcodegen generate` after changing it and commit the
generated `Swapview.xcodeproj`.

## Architecture

```
Packages/SwapviewKit/            Swift package (no app services), unit tested with Swift Testing
  SwapviewCore/                  domain logic: WindowEntry, WindowInventory (joins the window server's list
                                 with the Accessibility API's), WindowFilter, MRUList, SearchMatcher,
                                 SheetLayout (2–60 windows), SwitcherState + SwitcherKeys (every key rule),
                                 KeyShortcut, SwapviewSettings + SettingsStore (atomic, versioned), Contrast
  SwapviewUI/                    design system and views: DesignSystem (tokens), Typeface (Instrument Sans),
                                 Glyphs, Controls, ContactSheetView (the switcher), SettingsView,
                                 ShortcutRecorder, Fixtures (generated windows and pictures)
App/Sources/
  App/                           SwapviewApp (menu bar extra, menus), AppController (wiring, the one
                                 Macloving object, AppAccess)
  Services/                      LiveWindowSource (CGWindowList + AX), ActivityTracker (MRU via
                                 NSWorkspace + AXObserver), WindowActions, HotKeys (Carbon),
                                 CommandTabTap (CGEventTap), Thumbnails (ScreenCaptureKit), Permissions,
                                 LoginItem
  Switcher/                      SwitcherPanel (non-activating NSPanel), SwitcherController
  Settings/                      SettingsWindowController, app chooser, keyboard layout lookup
  Onboarding/                    MaclovingOnboarding pages in Swapview's look
  Debug/                         Fixture mode and the automation hook (Debug builds only)
Design/Icon/make-icon.swift      the app icon as vector artwork → SVG + AppIcon.icon layers
docs/                            design-system.md, CapabilityMatrix.md, Permissions.md, DECISIONS.md,
                                 design-review/ (screenshots)
```

How a switch works: the hot key fires → `LiveWindowSource` reads `CGWindowListCopyWindowInfo` and each
app's AX windows in parallel (0.25 s timeout per app) → `WindowInventory.assemble` pairs them by frame →
the MRU order and filters are applied → the panel shows icons and titles → ScreenCaptureKit pictures
arrive one by one → releasing the modifier raises the window through AX and activates its app.

## Permissions

Accessibility (required): list, raise, close and minimize windows, follow focus, the ⌘Tab tap. Screen
Recording (optional): window pictures. No Input Monitoring, no sandbox. Details and the entitlement table:
`docs/Permissions.md`. What public APIs can and can't do (other Spaces): `docs/CapabilityMatrix.md`.

## Data

- `~/Library/Application Support/Swapview/settings.json`: shortcuts, filters, excluded bundle IDs, text
  size. Written atomically. A damaged file is set aside as `settings.damaged-<date>.json` and reported in
  Settings; a file from a newer Swapview is left untouched and not overwritten.
- Window titles and pictures stay in memory only. Nothing is logged except counts and timings.
- MaclovingKit: `macloving.betaUpdates` in UserDefaults; the membership token (membership builds only) in
  the shared Macloving Keychain group.

## Troubleshooting

- **Nothing happens on ⌥Tab:** check the menu bar icon's menu: "Allow Accessibility…" means it isn't
  allowed. Also check Settings › General for a refused shortcut (another app may own ⌥Tab), and that
  Swapview isn't paused.
- **Accessibility is on but the switcher says it's off:** after rebuilding a Debug copy, macOS may keep the
  old entry. Remove Swapview from Privacy & Security › Accessibility and add it again.
- **⌘Tab still opens the macOS switcher:** Settings › General shows why under Use Command-Tab.
- **No pictures:** Settings › Pictures shows Screen Recording's state; after allowing it, use Restart
  Swapview if it says "Waiting for restart".
- **A window on another Space is missing:** without Screen Recording, Swapview lists another Space's windows
  once they've been on screen while it runs (see CapabilityMatrix.md).
- Logs: `log stream --predicate 'subsystem == "com.macloving.swapview"'`.

## Licences

See `LICENSES.md`.
