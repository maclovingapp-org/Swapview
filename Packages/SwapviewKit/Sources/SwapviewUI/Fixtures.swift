import AppKit
import SwapviewCore

/// Generated sample windows and window pictures, for tests, design screenshots and the Debug fixture mode.
/// Nothing here reads real windows or user data: titles are made up and pictures are drawn.
public enum Fixtures {
    public struct App: Sendable {
        public let name: String
        public let bundleID: String
        /// An app that ships with macOS, used only for its icon.
        public let iconPath: String
        public let titles: [String]
        /// The drawn picture's style.
        public let kind: PictureKind
    }

    public enum PictureKind: Sendable {
        case browser, document, mail, code, finder, notes, calendar, terminal
    }

    public static let apps: [App] = [
        App(name: "Safari", bundleID: "com.apple.Safari", iconPath: "/Applications/Safari.app",
            titles: ["Field notes on contact printing", "Darkroom timer chart", "Film stock comparison", "Local weather"], kind: .browser),
        App(name: "Pages", bundleID: "com.apple.iWork.Pages", iconPath: "/Applications/Pages.app",
            titles: ["Exhibition proposal", "Caption list, final", "Grant letter draft"], kind: .document),
        App(name: "Mail", bundleID: "com.apple.mail", iconPath: "/System/Applications/Mail.app",
            titles: ["Inbox", "Re: Print sizes for the show"], kind: .mail),
        App(name: "Xcode", bundleID: "com.apple.dt.Xcode", iconPath: "/Applications/Xcode.app",
            titles: ["Lightbox — ContactSheet.swift", "Lightbox — Tests"], kind: .code),
        App(name: "Finder", bundleID: "com.apple.finder", iconPath: "/System/Library/CoreServices/Finder.app",
            titles: ["Scans 2026", "Downloads", "Prints to order"], kind: .finder),
        App(name: "Notes", bundleID: "com.apple.Notes", iconPath: "/System/Applications/Notes.app",
            titles: ["Shoot list", "Paper and chemistry"], kind: .notes),
        App(name: "Calendar", bundleID: "com.apple.iCal", iconPath: "/System/Applications/Calendar.app",
            titles: ["Calendar"], kind: .calendar),
        App(name: "Terminal", bundleID: "com.apple.Terminal", iconPath: "/System/Applications/Utilities/Terminal.app",
            titles: ["exports — zsh — 80×24", "~ — zsh"], kind: .terminal),
    ]

    /// `count` windows spread across the fixture apps, most recent first, with a few minimized, hidden or on
    /// another Space so every caption state appears.
    public static func entries(count: Int) -> [WindowEntry] {
        var result: [WindowEntry] = []
        var titleIndex = [Int](repeating: 0, count: apps.count)
        var number: WindowNumber = 1000
        var appIndex = 0
        while result.count < count {
            let app = apps[appIndex % apps.count]
            let index = titleIndex[appIndex % apps.count]
            titleIndex[appIndex % apps.count] += 1
            let base = app.titles[index % app.titles.count]
            let title = index < app.titles.count ? base : "\(base) \(index / app.titles.count + 1)"
            let placement: WindowPlacement
            switch result.count {
            case 5: placement = .minimized
            case 9: placement = .otherSpace
            case 13: placement = .hidden
            case let n where n > 16 && n % 7 == 0: placement = .otherSpace
            default: placement = .visible
            }
            let sizes = [CGSize(width: 1280, height: 800), CGSize(width: 900, height: 700), CGSize(width: 1440, height: 900), CGSize(width: 720, height: 860)]
            let size = sizes[(result.count + appIndex) % sizes.count]
            result.append(WindowEntry(
                id: number, pid: Int32(9000 + appIndex % apps.count), bundleID: app.bundleID, appName: app.name,
                title: title, frame: CGRect(origin: CGPoint(x: 40 + result.count * 7, y: 60), size: size), placement: placement
            ))
            number += 1
            appIndex += 1
        }
        return result
    }

    public static func app(for entry: WindowEntry) -> App? {
        apps.first { $0.bundleID == entry.bundleID }
    }

    /// App icons for fixture entries, by process.
    @MainActor
    public static func icons(for entries: [WindowEntry]) -> [Int32: NSImage] {
        var icons: [Int32: NSImage] = [:]
        for entry in entries where icons[entry.pid] == nil {
            guard let app = app(for: entry) else { continue }
            icons[entry.pid] = icon(for: app)
        }
        return icons
    }

    /// The installed app's icon (found by bundle ID, so aliases like /Applications/Safari.app don't get an
    /// alias badge), or nil when it isn't installed.
    @MainActor
    public static func icon(for app: App) -> NSImage? {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return FileManager.default.fileExists(atPath: app.iconPath) ? NSWorkspace.shared.icon(forFile: app.iconPath) : nil
    }

    /// Drawn pictures for fixture entries (windows that are minimized or on another Space get none, as with
    /// real windows that haven't been seen yet).
    public static func pictures(for entries: [WindowEntry], width: Int = 480) -> [WindowNumber: CGImage] {
        var pictures: [WindowNumber: CGImage] = [:]
        for (index, entry) in entries.enumerated() where entry.placement == .visible || entry.placement == .hidden {
            let kind = app(for: entry)?.kind ?? .document
            if let image = drawPicture(kind: kind, size: entry.frame.size, width: width, seed: index) {
                pictures[entry.id] = image
            }
        }
        return pictures
    }

    /// A plain, generated window: title bar, and content blocks in the app's style.
    public static func drawPicture(kind: PictureKind, size: CGSize, width: Int, seed: Int) -> CGImage? {
        let height = max(1, Int(CGFloat(width) * size.height / max(1, size.width)))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let w = CGFloat(width), h = CGFloat(height)
        // Flip to top-left origin.
        context.translateBy(x: 0, y: h)
        context.scaleBy(x: 1, y: -1)
        let dark = kind == .terminal || kind == .code || seed % 5 == 3
        func gray(_ value: CGFloat, _ alpha: CGFloat = 1) -> CGColor { CGColor(gray: value, alpha: alpha) }
        func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        let background = dark ? gray(0.13) : gray(0.98)
        let chrome = dark ? gray(0.19) : gray(0.93)
        let line = dark ? gray(0.42) : gray(0.80)
        let strong = dark ? gray(0.62) : gray(0.55)
        let accents: [CGColor] = [rgb(0.86, 0.42, 0.33), rgb(0.33, 0.55, 0.80), rgb(0.42, 0.66, 0.45), rgb(0.86, 0.68, 0.30), rgb(0.55, 0.45, 0.75)]
        let accent = accents[seed % accents.count]
        let radius = w * 0.018
        context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.clip()
        context.setFillColor(background)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let bar = max(10, h * 0.07)
        context.setFillColor(chrome)
        context.fill(CGRect(x: 0, y: 0, width: w, height: bar))
        for (i, color) in [rgb(0.93, 0.42, 0.37), rgb(0.96, 0.75, 0.29), rgb(0.38, 0.78, 0.36)].enumerated() {
            context.setFillColor(color)
            let d = bar * 0.36
            context.fillEllipse(in: CGRect(x: bar * 0.5 + CGFloat(i) * d * 1.6, y: (bar - d) / 2, width: d, height: d))
        }
        func lines(x: CGFloat, y: CGFloat, width: CGFloat, count: Int, spacing: CGFloat, thickness: CGFloat, color: CGColor) {
            context.setFillColor(color)
            for i in 0..<count {
                let fraction: CGFloat = [1, 0.92, 0.97, 0.7, 0.88, 0.95, 0.6][(i + seed) % 7]
                context.fill(CGRect(x: x, y: y + CGFloat(i) * spacing, width: width * fraction, height: thickness))
            }
        }
        let pad = w * 0.05
        switch kind {
        case .browser:
            context.setFillColor(line)
            context.fill(CGRect(x: w * 0.25, y: bar * 0.3, width: w * 0.5, height: bar * 0.4))
            context.setFillColor(accent)
            context.fill(CGRect(x: 0, y: bar, width: w, height: h * 0.32))
            context.setFillColor(strong)
            context.fill(CGRect(x: pad, y: bar + h * 0.38, width: w * 0.55, height: h * 0.05))
            lines(x: pad, y: bar + h * 0.48, width: w * 0.8, count: 6, spacing: h * 0.06, thickness: h * 0.022, color: line)
        case .document:
            context.setFillColor(dark ? gray(0.2) : gray(1))
            context.fill(CGRect(x: w * 0.2, y: bar + h * 0.05, width: w * 0.6, height: h))
            context.setFillColor(strong)
            context.fill(CGRect(x: w * 0.26, y: bar + h * 0.12, width: w * 0.35, height: h * 0.045))
            lines(x: w * 0.26, y: bar + h * 0.22, width: w * 0.48, count: 7, spacing: h * 0.07, thickness: h * 0.02, color: line)
            context.setFillColor(accent)
            context.fill(CGRect(x: w * 0.26, y: bar + h * 0.74, width: w * 0.2, height: h * 0.14))
        case .mail, .notes, .finder:
            let sidebar = w * (kind == .finder ? 0.22 : 0.26)
            context.setFillColor(chrome)
            context.fill(CGRect(x: 0, y: bar, width: sidebar, height: h))
            lines(x: pad * 0.6, y: bar + h * 0.06, width: sidebar * 0.7, count: 7, spacing: h * 0.08, thickness: h * 0.02, color: line)
            if kind == .finder {
                for row in 0..<3 {
                    for column in 0..<4 {
                        let x = sidebar + pad + CGFloat(column) * (w - sidebar - 2 * pad) / 4
                        let y = bar + h * 0.1 + CGFloat(row) * h * 0.28
                        context.setFillColor((row + column + seed) % 3 == 0 ? accent : line)
                        context.fill(CGRect(x: x, y: y, width: w * 0.1, height: h * 0.12))
                    }
                }
            } else {
                context.setFillColor(strong)
                context.fill(CGRect(x: sidebar + pad, y: bar + h * 0.07, width: w * 0.3, height: h * 0.04))
                lines(x: sidebar + pad, y: bar + h * 0.16, width: w - sidebar - 2 * pad, count: 8, spacing: h * 0.08, thickness: h * 0.02, color: line)
                context.setFillColor(accent)
                context.fill(CGRect(x: sidebar + pad, y: bar + h * 0.82, width: w * 0.08, height: h * 0.03))
            }
        case .code, .terminal:
            let colors = kind == .code ? [accent, line, strong, rgb(0.5, 0.7, 0.55)] : [rgb(0.45, 0.8, 0.5), line]
            for i in 0..<14 {
                let indent = CGFloat([0, 1, 2, 2, 1, 2, 3, 1, 0, 1, 2, 2, 1, 0][(i + seed) % 14]) * w * 0.04
                context.setFillColor(colors[(i + seed) % colors.count])
                let length = w * [0.4, 0.55, 0.3, 0.62, 0.25, 0.48][(i + seed) % 6]
                context.fill(CGRect(x: pad + indent, y: bar + h * 0.05 + CGFloat(i) * h * 0.062, width: length, height: h * 0.022))
            }
        case .calendar:
            let top = bar + h * 0.1
            for row in 0..<5 {
                for column in 0..<7 {
                    let cw = (w - 2 * pad) / 7, ch = (h - top - pad) / 5
                    let rect = CGRect(x: pad + CGFloat(column) * cw, y: top + CGFloat(row) * ch, width: cw - 2, height: ch - 2)
                    context.setFillColor(chrome)
                    context.fill(rect)
                    if (row * 7 + column + seed) % 6 == 0 {
                        context.setFillColor(accent)
                        context.fill(CGRect(x: rect.minX + 3, y: rect.minY + ch * 0.4, width: cw * 0.7, height: ch * 0.18))
                    }
                }
            }
        }
        return context.makeImage()
    }
}
