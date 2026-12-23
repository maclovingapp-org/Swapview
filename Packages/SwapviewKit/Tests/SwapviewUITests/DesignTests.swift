import AppKit
import SwapviewCore
import SwiftUI
import Testing
@testable import SwapviewUI

struct ContrastTableTests {
    /// Every text colour reaches 4.5:1 and every control and focus ring 3:1, in Light, Dark and both
    /// Increase Contrast variants. The table in docs/design-system.md comes from `ContrastReport`.
    @Test(arguments: [(false, false), (true, false), (false, true), (true, true)])
    func everyPairMeetsWCAGAA(dark: Bool, highContrast: Bool) {
        for pair in Palette.contrastTable {
            let ratio = pair.ratio(dark: dark, highContrast: highContrast)
            #expect(
                ratio >= pair.minimum,
                "\(pair.foreground.id) on \(pair.background.id) (\(pair.use)) is \(String(format: "%.2f", ratio)):1 in \(dark ? "dark" : "light")\(highContrast ? " high contrast" : "")"
            )
        }
    }

    @Test func tokenNamesAreUnique() {
        #expect(Set(Palette.all.map(\.id)).count == Palette.all.count)
    }

    /// Writes the measured table as Markdown when SWAPVIEW_CONTRAST_REPORT is set (used for the design doc).
    @Test func writesTheReport() throws {
        guard let path = ProcessInfo.processInfo.environment["SWAPVIEW_CONTRAST_REPORT"] else { return }
        var lines = ["| Foreground | Background | Use | Needs | Light | Dark | Light HC | Dark HC |", "|---|---|---|---|---|---|---|---|"]
        for pair in Palette.contrastTable {
            let background = pair.base.map { "\(pair.background.id) on \($0.id)" } ?? pair.background.id
            let values = [(false, false), (true, false), (false, true), (true, true)].map {
                String(format: "%.1f", pair.ratio(dark: $0.0, highContrast: $0.1))
            }
            lines.append("| \(pair.foreground.id) | \(background) | \(pair.use) | \(pair.minimum == 4.5 ? "4.5" : "3") | \(values.joined(separator: " | ")) |")
        }
        try (lines.joined(separator: "\n") + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
}

@MainActor
struct GlyphTests {
    @Test(arguments: Glyph.allCases)
    func everyGlyphDraws(glyph: Glyph) throws {
        let image = glyph.image(size: 32, template: false)
        let tiff = try #require(image.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: tiff))
        var inked = 0
        for x in 0..<rep.pixelsWide { for y in 0..<rep.pixelsHigh where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.2 { inked += 1 } }
        #expect(inked > 12, "\(glyph) draws almost nothing")
        #expect(image.isTemplate == false)
        #expect(glyph.image().isTemplate)
    }
}

@MainActor
struct TypefaceTests {
    @Test func bundledFontRegisters() {
        #expect(Typeface.register())
        let font = Typeface.nsFont(size: 13, weight: 600)
        #expect(font.familyName == Typeface.family)
        #expect(Typeface.licenseURL != nil)
    }
}

/// Renders views offscreen (no window on screen, no focus change) for visual checks and design screenshots.
@MainActor
enum Snapshot {
    static var directory: URL {
        if let path = ProcessInfo.processInfo.environment["SWAPVIEW_SNAPSHOT_DIR"] {
            return URL(fileURLWithPath: path)
        }
        return FileManager.default.temporaryDirectory.appendingPathComponent("swapview-snapshots")
    }

    @discardableResult
    static func render<V: View>(_ view: V, size: CGSize, dark: Bool, name: String) throws -> NSBitmapImageRep {
        _ = NSApplication.shared
        Typeface.register()
        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        hosting.layoutSubtreeIfNeeded()
        let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png")
        try rep.representation(using: .png, properties: [:])?.write(to: url)
        return rep
    }

    /// How many different colours a sample of the image has: a blank render has one or two.
    static func distinctColours(_ rep: NSBitmapImageRep) -> Int {
        var seen = Set<UInt32>()
        let step = max(1, rep.pixelsWide / 120)
        for x in stride(from: 0, to: rep.pixelsWide, by: step) {
            for y in stride(from: 0, to: rep.pixelsHigh, by: step) {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                seen.insert(UInt32(c.redComponent * 63) << 12 | UInt32(c.greenComponent * 63) << 6 | UInt32(c.blueComponent * 63))
            }
        }
        return seen.count
    }
}

@MainActor
struct SheetRenderTests {
    static let screen = CGSize(width: 1512 * 0.88, height: 945 * 0.8)

    func model(count: Int, pictures: Bool, message: SheetMessage? = nil, query: String = "", scale: CGFloat = 1) -> SheetModel {
        let entries = Fixtures.entries(count: count)
        var state = SwitcherState(entries: entries, mode: .held)
        if !query.isEmpty { state.type(query) }
        let metrics = SheetMetrics.forTextScale(scale)
        let layout = SheetLayout.compute(count: message == nil ? state.visible.count : 0, available: Self.screen, metrics: metrics)
        let model = SheetModel(state: state, layout: layout, metrics: metrics, showsPictures: pictures, message: message, textScale: scale)
        model.icons = Fixtures.icons(for: entries)
        if pictures { model.pictures = Fixtures.pictures(for: entries) }
        return model
    }

    @Test(arguments: [2, 6, 12, 20, 36, 60])
    func picturesRender(count: Int) throws {
        for dark in [false, true] {
            let model = model(count: count, pictures: true)
            let rep = try Snapshot.render(ContactSheetView(model: model), size: model.layout.panelSize, dark: dark, name: "sheet-pictures-\(count)")
            #expect(rep.pixelsWide >= Int(model.layout.panelSize.width))
            #expect(Snapshot.distinctColours(rep) > 20)
        }
    }

    @Test(arguments: [2, 6, 20, 60])
    func iconsAndTitlesRender(count: Int) throws {
        for dark in [false, true] {
            let model = model(count: count, pictures: false)
            let rep = try Snapshot.render(ContactSheetView(model: model), size: model.layout.panelSize, dark: dark, name: "sheet-icons-\(count)")
            #expect(Snapshot.distinctColours(rep) > 10)
        }
    }

    @Test func filterLargeTextAndLatched() throws {
        for dark in [false, true] {
            let filtered = model(count: 20, pictures: true, query: "saf")
            #expect(filtered.state.mode == .latched)
            try Snapshot.render(ContactSheetView(model: filtered), size: filtered.layout.panelSize, dark: dark, name: "sheet-filter")
            let large = model(count: 12, pictures: true, scale: TextSize.large.scale)
            try Snapshot.render(ContactSheetView(model: large), size: large.layout.panelSize, dark: dark, name: "sheet-large-text")
        }
    }

    @Test(arguments: [
        SheetMessage.needsAccessibility, .noWindows(reason: "Every window is on another Space. Choose All Spaces in Settings › Windows to see them."),
        .noMatches(query: "zebra"),
    ])
    func messagesRender(message: SheetMessage) throws {
        for dark in [false, true] {
            let model = model(count: 6, pictures: false, message: message, query: message == .noMatches(query: "zebra") ? "zebra" : "")
            let name: String = switch message {
            case .needsAccessibility: "sheet-message-accessibility"
            case .noWindows: "sheet-message-empty"
            case .noMatches: "sheet-message-nomatch"
            }
            let rep = try Snapshot.render(ContactSheetView(model: model), size: model.layout.panelSize, dark: dark, name: name)
            #expect(Snapshot.distinctColours(rep) > 4)
        }
    }
}

@MainActor
struct SettingsRenderTests {
    func model(section: SettingsSection, allowed: Bool, scale: TextSize = .standard) -> SettingsModel {
        var settings = SwapviewSettings()
        settings.textSize = scale
        settings.exclude(bundleID: "com.apple.Notes")
        settings.exclude(bundleID: "com.apple.Terminal")
        let model = SettingsModel(settings: settings)
        model.section = section
        model.accessibility = allowed ? .allowed : .notAllowed
        model.screenRecording = allowed ? .allowed : .notAllowed
        model.commandTab = allowed ? .off : .unavailable(reason: "macOS didn’t allow Swapview’s keyboard hook, so ⌘Tab still opens the macOS switcher. Allow Accessibility, then turn this on again. ⌥Tab works meanwhile.")
        model.appName = { id in Fixtures.apps.first { $0.bundleID == id }?.name ?? id }
        model.icon = { id in
            Fixtures.apps.first { $0.bundleID == id }.flatMap(Fixtures.icon(for:))
        }
        return model
    }

    @Test(arguments: SettingsSection.allCases)
    func sectionsRender(section: SettingsSection) throws {
        for dark in [false, true] {
            for allowed in [true, false] {
                let rep = try Snapshot.render(
                    SettingsView(model: model(section: section, allowed: allowed)), size: CGSize(width: 760, height: 600),
                    dark: dark, name: "settings-\(section.rawValue)-\(allowed ? "allowed" : "denied")"
                )
                #expect(Snapshot.distinctColours(rep) > 10)
            }
        }
    }

    @Test func smallestWindowAndLargeText() throws {
        for dark in [false, true] {
            try Snapshot.render(SettingsView(model: model(section: .general, allowed: true)), size: CGSize(width: 640, height: 480), dark: dark, name: "settings-general-smallest")
            try Snapshot.render(SettingsView(model: model(section: .general, allowed: true, scale: .large)), size: CGSize(width: 760, height: 600), dark: dark, name: "settings-general-large-text")
        }
    }

    @Test func controlGallery() throws {
        struct Gallery: View {
            @State private var on = true
            @State private var off = false
            @State private var choice = SpaceScope.all
            var body: some View {
                VStack(alignment: .leading, spacing: 16) {
                    Toggle("On", isOn: $on).toggleStyle(SwitchStyle())
                    Toggle("Off", isOn: $off).toggleStyle(SwitchStyle())
                    SegmentedPicker("Spaces", selection: $choice, options: [(.current, "This Space"), (.all, "All Spaces")])
                    HStack {
                        Button("Primary") {}.buttonStyle(SVButtonStyle(.primary))
                        Button("Secondary") {}.buttonStyle(SVButtonStyle(.secondary))
                        Button("Quiet") {}.buttonStyle(SVButtonStyle(.quiet))
                    }
                    KeyCapRow(["⌥", "Tab"])
                    HStack(spacing: 16) {
                        StatusLabel(.good("Allowed")); StatusLabel(.attention("Not allowed yet")); StatusLabel(.neutral("Paused"))
                    }
                    HStack(spacing: 10) { ForEach(Glyph.allCases, id: \.self) { GlyphView($0, size: 16).foregroundStyle(Palette.ink.color) } }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Palette.paper.color)
            }
        }
        for dark in [false, true] {
            try Snapshot.render(Gallery(), size: CGSize(width: 620, height: 330), dark: dark, name: "controls")
        }
    }
}
