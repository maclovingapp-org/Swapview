# Swapview design system: Contact Sheet

Owner decision, 13 Nov 2026: Swapview draws its own interface instead of Liquid Glass and system materials,
and must not look like any other Macloving app. Code: `Packages/SwapviewKit/Sources/SwapviewUI/`
(`DesignSystem.swift` tokens, `Typeface.swift`, `Glyphs.swift`, `Controls.swift`), with the views
`ContactSheetView.swift` (the switcher) and `SettingsView.swift`. Views use tokens, never literals.
Light and dark screenshots are in `docs/design-review/`.

## The idea

A photographer's contact sheet on a lightbox. The switcher is a graphite sheet; every window is a frame:
a print in a darker well, and under it a narrow caption strip (app icon, title, app, frame number). The
frame you'll switch to gets a **thick paper-white border**, never a glow or a tint. Settings is the same
sheet in daylight: warm paper, graphite ink, numbered sections like a frame index, and one **grease-pencil
red** for marks (the current section, focus rings, the filter caret), the colour photographers circle the
keeper with.

## Where the palette comes from

The app icon (`Design/Icon/make-icon.swift`, SVG in `Design/Icon/swapview-icon.svg`): four frames on
graphite, the chosen one with a paper-white border and a red grease-pencil tick. Graphite → `sheet`,
`well`; the print tones → the warm greys of `sheetInk2/3` and `ink2/3`; paper → `selection`, `paper`;
the tick → `mark`, `sheetMark`.

## Colour roles

All values sRGB. "Light/Dark" is the Mac's appearance; HC is Increase Contrast.

| Role | Light | Dark | Used for |
|---|---|---|---|
| `sheet` | #2A2926 | #171715 | The switcher panel (graphite in both modes, a little lighter in Light) |
| `sheetEdge` | white 10% (HC 35%) | white 10% (HC 35%) | The panel's 1 px edge |
| `well` | #1A1917 | #0D0D0C | Behind each picture |
| `wellEdge` | white 12% (HC 32%) | white 11% (HC 32%) | The well's hairline |
| `sheetInk` | #F1EDE5 | #EEEAE2 | Titles on the sheet |
| `sheetInk2` | #BCB7AD (HC #DAD5CB) | #ADA89E (HC #D3CEC4) | App names, counts |
| `sheetInk3` | #B0AB9F (HC #CCC7BD) | #9C978C (HC #C4BFB5) | Frame numbers, key hints, tags |
| `selection` | #F6F2EA | #F4F0E8 | The chosen frame's border; the sheet's button |
| `hover` | paper 42% (HC 70%) | paper 36% (HC 70%) | 1 pt border under the pointer |
| `sheetChip` / `sheetChipEdge` | white 9% / 16% | white 8% / 15% | Key caps and tags on the sheet |
| `sheetMark` | #FF7A66 | #F5715D | Filter label and caret, glyph on sheet messages |
| `paper` | #F3F1EC | #1B1A18 | Settings and onboarding window |
| `surface` | #FBFAF7 | #252422 | Cards (groups of rows), the current rail item |
| `rail` | #EAE7E0 | #141412 | Settings' section index |
| `rule` | ink 10% (HC 35%) | white 9% (HC 35%) | Hairlines |
| `ink` / `ink2` / `ink3` | #1C1B19 / #58544C / #6A655B | #EFEBE3 / #B0ABA1 / #9C978D | Text, secondary, notes |
| `control` / `onControl` | #24231F / #F7F5F0 | #EDE9E1 / #1B1A18 | Switch on, primary button, chosen segment |
| `controlEdge` | #86817A (HC #4F4B45) | #7F7A72 (HC #B5B0A6) | Switch off, outlines, fields |
| `mark` | #B93D2C (HC #962E20) | #F27F69 (HC #FF9C88) | Current section, focus rings, quiet buttons |
| `field` | #FFFFFF | #1E1D1B | Shortcut fields |
| `positive` / `caution` | #2D7541 / #9A5300 | #74C98D / #F2A65A | Allowed / not allowed, always with a word |

Colour never carries meaning alone: permission states are a filled dot or a ring plus a word; the
selection is a border (shape), the hovered frame a thinner one.

## Contrast (WCAG AA), measured

Every text colour reaches 4.5:1 and every control, ring and focus indicator 3:1, against every surface it
sits on, in Light, Dark and both Increase Contrast variants. `ContrastTableTests` fails the build's tests
if a token change breaks this; the table below is its output (`SWAPVIEW_CONTRAST_REPORT=… swift test`).

| Foreground | Background | Use | Needs | Light | Dark | Light HC | Dark HC |
|---|---|---|---|---|---|---|---|
| sheetInk | sheet | Titles | 4.5 | 12.5 | 15.0 | 12.5 | 15.0 |
| sheetInk2 | sheet | App names | 4.5 | 7.3 | 7.6 | 9.9 | 11.5 |
| sheetInk3 | sheet | Frame numbers, hints | 4.5 | 6.4 | 6.2 | 8.6 | 9.8 |
| selection | sheet | Selection frame | 3 | 13.0 | 15.8 | 13.0 | 15.8 |
| sheetMark | sheet | Filter caret | 3 | 5.7 | 6.3 | 5.7 | 6.3 |
| sheetInk | well | Titles | 4.5 | 15.0 | 16.2 | 15.0 | 16.2 |
| sheetInk2 | well | App names | 4.5 | 8.8 | 8.2 | 12.0 | 12.4 |
| sheetInk3 | well | Frame numbers, hints | 4.5 | 7.7 | 6.7 | 10.4 | 10.6 |
| selection | well | Selection frame | 3 | 15.7 | 17.1 | 15.7 | 17.1 |
| sheetMark | well | Filter caret | 3 | 6.9 | 6.9 | 6.9 | 6.9 |
| sheetMark | sheet | Filter label | 4.5 | 5.7 | 6.3 | 5.7 | 6.3 |
| sheetInk | sheetChip on sheet | Key caps | 4.5 | 9.4 | 12.1 | 7.4 | 9.2 |
| sheetInk2 | sheetChip on sheet | Tags | 4.5 | 5.5 | 6.1 | 5.9 | 7.0 |
| sheetInk3 | sheetChip on sheet | Tags (quiet) | 4.5 | 4.8 | 5.0 | 5.2 | 6.0 |
| ink | paper | Text | 4.5 | 15.2 | 14.6 | 15.2 | 14.6 |
| ink2 | paper | Secondary text | 4.5 | 6.7 | 7.6 | 10.5 | 11.2 |
| ink3 | paper | Notes, numbers | 4.5 | 5.1 | 6.0 | 9.0 | 10.0 |
| mark | paper | Current section, links | 4.5 | 4.9 | 6.6 | 6.9 | 8.6 |
| mark | paper | Focus ring | 3 | 4.9 | 6.6 | 6.9 | 8.6 |
| control | paper | Switch on, primary button | 3 | 13.9 | 14.4 | 13.9 | 14.4 |
| controlEdge | paper | Switch off, outlines | 3 | 3.4 | 4.1 | 7.7 | 8.1 |
| positive | paper | Allowed | 4.5 | 5.0 | 8.7 | 5.0 | 8.7 |
| caution | paper | Not allowed | 4.5 | 5.2 | 8.6 | 5.2 | 8.6 |
| ink | surface | Text | 4.5 | 16.5 | 13.0 | 16.5 | 13.0 |
| ink2 | surface | Secondary text | 4.5 | 7.2 | 6.8 | 11.4 | 10.0 |
| ink3 | surface | Notes, numbers | 4.5 | 5.5 | 5.3 | 9.7 | 8.9 |
| mark | surface | Current section, links | 4.5 | 5.3 | 5.9 | 7.4 | 7.7 |
| mark | surface | Focus ring | 3 | 5.3 | 5.9 | 7.4 | 7.7 |
| control | surface | Switch on, primary button | 3 | 15.1 | 12.8 | 15.1 | 12.8 |
| controlEdge | surface | Switch off, outlines | 3 | 3.7 | 3.6 | 8.3 | 7.2 |
| positive | surface | Allowed | 4.5 | 5.4 | 7.7 | 5.4 | 7.7 |
| caution | surface | Not allowed | 4.5 | 5.6 | 7.7 | 5.6 | 7.7 |
| ink | rail | Text | 4.5 | 13.9 | 15.5 | 13.9 | 15.5 |
| ink2 | rail | Secondary text | 4.5 | 6.1 | 8.1 | 9.6 | 11.9 |
| ink3 | rail | Notes, numbers | 4.5 | 4.7 | 6.3 | 8.2 | 10.6 |
| mark | rail | Current section, links | 4.5 | 4.5 | 7.0 | 6.3 | 9.1 |
| mark | rail | Focus ring | 3 | 4.5 | 7.0 | 6.3 | 9.1 |
| control | rail | Switch on, primary button | 3 | 12.7 | 15.2 | 12.7 | 15.2 |
| controlEdge | rail | Switch off, outlines | 3 | 3.1 | 4.3 | 7.0 | 8.5 |
| positive | rail | Allowed | 4.5 | 4.6 | 9.2 | 4.6 | 9.2 |
| caution | rail | Not allowed | 4.5 | 4.7 | 9.1 | 4.7 | 9.1 |
| onControl | control | Primary button label | 4.5 | 14.4 | 14.4 | 14.4 | 14.4 |
| ink | field | Field text | 4.5 | 17.2 | 14.2 | 17.2 | 14.2 |
| controlEdge | field | Field outline | 3 | 3.9 | 4.0 | 8.7 | 7.8 |
| sheet | selection | Sheet button label | 4.5 | 13.0 | 15.8 | 13.0 | 15.8 |

## Type

Instrument Sans (SIL OFL 1.1), one bundled variable font (weight 400–700), for every piece of interface
text. No SF. No second typeface: frame numbers use Instrument Sans with tabular figures. Sentence case,
no uppercase labels.

| Style | Size | Use |
|---|---|---|
| `micro` | 10 | Frame numbers, tags, key caps on the sheet |
| `caption` | 11 | App names, key-hint labels, counts |
| `label` | 12 | Window titles in captions, row details, group titles |
| `body` | 13 | Settings rows and text, buttons |
| `emphasis` | 15 | The filter text, permission card titles |
| `title` | 20 | Settings page titles, sheet messages |
| `display` | 24 | Onboarding titles (×1.17) |

Settings › General › Text size: Default or Large (×1.18). Large grows the captions and edge strips of the
sheet too (`SheetMetrics.forTextScale`).

## Spacing, radii, strokes, motion

- Spacing on a 4 pt grid: 2, 4, 8, 12, 16, 24, 32.
- Radii: picture 3 (a print), selection border 6, chips 4, controls 6, cards 10, panel 12. Pills have
  fully round ends (`Pill`, circular corners).
- Strokes: hairline 1; selection 3, sitting 4 pt outside the frame; focus ring 2 in `mark`, 3 pt out;
  glyphs 1.5 on a 16 pt grid.
- Motion: the panel appears at once (no slide, no scale); the selection moves without animation (it's a
  border being redrawn on a sheet, and speed matters); a picture "develops" over the icon in 0.16 s; switches
  and segments move in 0.14 s. Reduce Motion turns every one of these off.

## The switcher sheet (`ContactSheetView`)

- **Edge strips.** Top: the scope ("All windows", "Safari windows") or, while filtering, "Filter" in red,
  the typed text with a red caret, and the count on the right. Bottom: key hints as key caps (Q Quit,
  W Close, M Minimize, H Hide, Space Filter … Esc Cancel; while filtering ⌘Q…, Return Switch, Esc Clear).
  Hints collapse to key caps alone when the panel is narrow.
- **Frames.** `SheetLayout` in SwapviewCore: frames start 288 pt wide and shrink in 4 pt steps until every
  row fits in 90% × 84% of the display; rows are balanced; below 136 pt the sheet scrolls, showing a slice
  of the next row. 16:10 pictures, 40 pt captions, 20 pt gaps (room for the selection border).
- **Picture.** Aspect-fit in the well with an 8 pt mat. Without Screen Recording (or with pictures off):
  the **silhouette**, an outline at the window's own proportions with a title-bar rule and the app icon
  (24–52 pt). Windows that aren't simply visible are dimmed to 78% and tagged Minimized, Hidden or Other
  Space.
- **States.** Populated; loading (icons and silhouettes first, pictures develop in); empty ("No windows to
  show" with the filter that hid them); no matches; Accessibility missing (with the button to its pane);
  locked (membership); an action that couldn't run (red note in the top strip for 2.5 s).

## Settings (`SettingsView`)

- Window: titled, transparent title bar, resizable from 640 × 480, full screen, size and position
  remembered (`SwapviewSettings` frame autosave).
- Left: the **index rail** (212 pt): the app mark and name, then the sections numbered 01–04 with their
  glyphs; the current one sits on `surface` with a 3 pt red bar and a red number. Status at the bottom
  ("Ready", "Needs Accessibility", "Paused").
- Right: page title and one-line subtitle, then **cards** of rows: title (13 medium), detail (12, `ink2`),
  control on the right. Group titles above cards.
- Controls (`Controls.swift`, all keyboard-reachable with the red focus ring and native roles):
  - **Switch** 34 × 20: off is an outlined track with an ink knob; on is a solid ink track with a paper knob.
  - **Segmented**: an outlined pill track, the chosen option filled in ink.
  - **Buttons**: primary is a solid ink pill (one per card); secondary an outlined paper pill; quiet is red
    text with a glyph (Remove).
  - **Shortcut field**: key caps in a white field; while recording, a 2 pt red outline and "Type a
    shortcut"; Esc cancels; refused shortcuts explain why in `caution`.
  - **Status**: filled dot (good), ring (attention or neutral), always with the word.
  - **Add App**: a secondary pill opening the system menu of running apps and "Choose an App…".
- What stays the system's: the menu bar and menus, the Open panel, alerts, permission prompts, the About
  window (shared `MaclovingAbout`), the window's traffic lights.

## Glyphs (`Glyphs.swift`)

Twenty drawings on a 16 pt grid, 1.5 pt stroke, round caps and joins: sheet (the app mark, also the menu
bar template image), close, minimize, hide, quit, search, plus, minus, check, alert, keyboard, display,
spaces, picture, open external, chevron down, sliders, ban, lock, restart. No SF Symbols in Swapview's
windows. (The shared onboarding template takes SF Symbol names for its two item rows; see DECISIONS.md.)

## Onboarding

MaclovingOnboarding with `OnboardingStyle` set from these tokens: Instrument Sans, `paper` background,
`ink` text, `mark` accent, primary and secondary pills. The welcome page's illustration is a real
`ContactSheetView` with three generated windows.

## Alternative considered

**Lightbox (light sheet).** The switcher as a backlit white lightbox with frames as dark negatives and a
red grease-pencil circle as the selection. It's closer to the word "lightbox", but a white panel flares
over dark desktops, makes window pictures (mostly light) blend into the sheet, and the brief asks for a
paper-white selection frame, which needs a dark ground. Kept as a possible "Light sheet" option for later.
