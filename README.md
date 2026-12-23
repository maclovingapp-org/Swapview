<p align="center">
  <a href="https://macloving.app/apps/swapview"><img src="docs/icon.png" width="128" height="128" alt="Swapview app icon"></a>
</p>

<h1 align="center">Swapview for Mac</h1>

<p align="center"><strong>Switch to the window, not the app: hold Option and press Tab to see every open window and pick one.</strong></p>

<p align="center">
  <img alt="macOS: 26+" src="https://img.shields.io/badge/macOS-26%2B-1f6feb">
  <img alt="Mac: Apple silicon" src="https://img.shields.io/badge/Mac-Apple%20silicon-444">
  <img alt="License: GPL-3.0" src="https://img.shields.io/badge/License-GPL--3.0-2ea043">
  <img alt="Price: Free" src="https://img.shields.io/badge/Price-Free-8957e5">
</p>

<p align="center">
  <a href="https://macloving.app/download/swapview"><strong>Download</strong></a> ·
  <a href="https://macloving.app/apps/swapview">Website</a> ·
  <a href="#features">Features</a> ·
  <a href="#questions">Questions</a> ·
  <a href="https://macloving.app/support">Support</a>
</p>

A window switcher for macOS. See every open window as a contact sheet, type to filter, and let go to jump straight to it.

<!-- screenshot: docs/screenshot-light.png and docs/screenshot-dark.png go here once they exist -->

## What it does

Swapview shows every open window, across all your apps, as a sheet of pictures with their titles. Hold Option and press Tab, move to the window you want with Tab, the arrow keys or the pointer, and let go. That window comes to the front, even when its app has several windows open.

Windows are listed most recently used first. Type a few letters to filter by app name or window title, or press Q, W, M or H to quit, close, minimize or hide without leaving the switcher. You can choose whether to include other Spaces, other displays, minimized windows and hidden apps, and leave out apps you never want to see there.

Swapview lives in the menu bar and needs Accessibility to list and raise windows. Screen Recording is optional: with it each frame shows a picture of its window, and without it you see the app icon and the window's shape.

Use it to:

- Get to the exact window you want in one keystroke, not just its app
- Find a window in a crowded desktop by typing part of its title
- Close, minimize or hide windows without hunting for them

## Features

- **Every window at a glance:** Option-Tab shows all open windows, most recently used first, as pictures with their titles and app names. Shift reverses the direction.
- **Just this app's windows:** Option and the key above Tab show only the front app's windows.
- **Type to filter:** Type to filter the sheet by app name or window title. Q, W, M and H act on the selected window instead, so press Space first to search for those letters. Space starts an empty filter, and Return switches.
- **Act from the switcher:** Press Q to quit a window's app, W to close the window, M to minimize it or H to hide its app.
- **Optional Command-Tab:** Let Command-Tab open Swapview instead of the macOS app switcher. Turn it off to get the macOS switcher back.
- **Choose what's shown:** Show windows from this Space or all Spaces, this display or all displays, and decide whether minimized windows and hidden apps are included.
- **Exclude apps:** Leave out apps you never want in the switcher, such as a password manager.
- **Works without pictures:** Without Screen Recording, each window appears as its app icon and shape, so the switcher still works in full.
- **Your shortcuts, your text size:** Change both shortcuts, open at login, and switch to large text for the switcher and Settings.

## Install

1. [Download Swapview](https://macloving.app/download/swapview) from macloving.app.
2. Open the disk image and drag Swapview to Applications.
3. Open it. Swapview checks macloving.app for updates and installs them when you agree.

The download is signed and notarized by Apple. It's free, with no Macloving account.

## Requirements

- macOS 26 or later
- A Mac with Apple silicon
- Needs Accessibility permission to list and switch windows.

### Permissions

| Permission | Why |
| --- | --- |
| Accessibility | Required. Asked on first launch so Swapview can list your windows, bring the one you pick to the front, close, minimize or hide windows, and use Command-Tab if you turn that on. |
| Screen Recording | Optional. Asked during setup or from Settings so each frame can show a picture of its window. Swapview only looks while the switcher is open. |

## Privacy

- **Network:** Swapview only connects to macloving.app to check for updates.
- **Your data:** Window titles and pictures stay in memory while the switcher is open and are never saved or sent. Your settings are stored on your Mac. Logs never contain window titles.

Read the full [privacy policy](https://macloving.app/privacy).

## Questions

### Do I have to allow Screen Recording?

No. Without it Swapview shows each window's app icon and shape instead of a picture. Everything else works the same.

### Can Command-Tab open Swapview?

Yes. Turn on Use Command-Tab in Settings, General. Turn it off and the macOS app switcher comes back.

### Why is a window on another Space missing?

Without Screen Recording, macOS only lets Swapview list another Space's windows after they have been on screen while Swapview is running. With Screen Recording allowed, they are listed right away.

## Build from source

You need Xcode 27 or later.

```bash
git clone https://github.com/maclovingapp-org/Swapview.git
cd Swapview
open Swapview.xcodeproj
```

Pick the **Swapview** scheme, choose your own team under Signing & Capabilities, and press Run.

[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) explains how the code is laid out and tested.

## Help and contributing

- Found a bug or have an idea? [Open an issue](https://github.com/maclovingapp-org/Swapview/issues).
- Want to send a change? Read [CONTRIBUTING.md](CONTRIBUTING.md) first.
- Found a security problem? Please report it privately. [SECURITY.md](SECURITY.md) explains how.

## More free Mac apps from Macloving

- [BrowserPick](https://github.com/maclovingapp-org/BrowserPick): The right browser for every link.
- [Clonewell](https://github.com/maclovingapp-org/Clonewell): Keeps a complete, verified copy of your Mac on another disk, up to date on a schedule and simple to restore.
- [Crossmount](https://github.com/maclovingapp-org/Crossmount): Read and write Windows and Linux disks on your Mac, right in Finder.
- [Edgehop](https://github.com/maclovingapp-org/Edgehop): Use one keyboard and mouse for your Mac and the PC beside it, moving the pointer across the shared screen edge.

See [all apps](https://macloving.app/apps).

## License

Swapview is released under the [GPL-3.0 license](LICENSE). Third-party parts keep their own licenses.

The Macloving and Swapview names, logos and icons are not covered by that license. Please use your own if you publish a changed version.

© 2026 Macloving, a Space Cherries LLC product.
