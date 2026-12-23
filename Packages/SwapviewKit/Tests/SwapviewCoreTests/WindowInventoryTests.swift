import CoreGraphics
import Foundation
import Testing
@testable import SwapviewCore

struct WindowInventoryTests {
    static func fixtureRecords() throws -> [CGWindowRecord] {
        let url = try #require(Bundle.module.url(forResource: "window-list", withExtension: "json", subdirectory: "Fixtures"))
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let windows = try #require(object?["windows"] as? [[String: Any]])
        return windows.compactMap(CGWindowRecord.init(dictionary:))
    }

    static let apps = [
        AppRecord(pid: 501, bundleID: "com.apple.Safari", name: "Safari", isHidden: false, isRegular: true),
        AppRecord(pid: 502, bundleID: "com.apple.iWork.Pages", name: "Pages", isHidden: false, isRegular: true),
        AppRecord(pid: 503, bundleID: "com.apple.Notes", name: "Notes", isHidden: true, isRegular: true),
        AppRecord(pid: 504, bundleID: "com.example.helper", name: "Helper", isHidden: false, isRegular: false),
        AppRecord(pid: 505, bundleID: "com.apple.Terminal", name: "Terminal", isHidden: false, isRegular: true),
        AppRecord(pid: 999, bundleID: "com.macloving.swapview", name: "Swapview", isHidden: false, isRegular: true),
    ]

    static let ax: [Int32: [AXWindowRecord]] = [
        501: [
            AXWindowRecord(pid: 501, index: 0, title: "Apple — Start Page", frame: CGRect(x: 100, y: 80, width: 1200, height: 800), subrole: "AXStandardWindow", isMinimized: false),
            AXWindowRecord(pid: 501, index: 1, title: "Reading List", frame: CGRect(x: 100, y: 80, width: 1200, height: 800), subrole: "AXStandardWindow", isMinimized: false),
        ],
        502: [
            AXWindowRecord(pid: 502, index: 0, title: "Proposal", frame: CGRect(x: 300, y: 120, width: 900, height: 700), subrole: "AXStandardWindow", isMinimized: false),
            AXWindowRecord(pid: 502, index: 1, title: "Caption list", frame: CGRect(x: 320, y: 140, width: 900, height: 700), subrole: "AXStandardWindow", isMinimized: true),
            AXWindowRecord(pid: 502, index: 2, title: "Inspector", frame: CGRect(x: 0, y: 0, width: 260, height: 600), subrole: "AXFloatingWindow", isMinimized: false),
        ],
        503: [
            AXWindowRecord(pid: 503, index: 0, title: "Shoot list", frame: CGRect(x: 200, y: 200, width: 700, height: 500), subrole: "AXStandardWindow", isMinimized: false),
        ],
        504: [],
    ]

    @Test func parsesTheWindowServerList() throws {
        let records = try Self.fixtureRecords()
        // The entry without an owner or bounds is skipped.
        #expect(records.count == 15)
        let terminal = try #require(records.first { $0.number == 140 })
        #expect(terminal.name == "build — zsh")
        #expect(terminal.bounds == CGRect(x: 50, y: 500, width: 640, height: 400))
        #expect(terminal.isOnScreen)
        #expect(records.first { $0.number == 200 }?.layer == 20)
    }

    @Test func assemblesSwitchableWindowsInWindowServerOrder() throws {
        let entries = WindowInventory.assemble(
            cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax,
            knownTitles: [160: "Slides", 113: "Budget"], ownPID: 999
        )
        #expect(entries.map(\.id) == [101, 102, 110, 111, 113, 120, 140, 160])
    }

    @Test func pairsIdenticalFramesFrontToBack() throws {
        let entries = WindowInventory.assemble(cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax, knownTitles: [:], ownPID: 999)
        #expect(entries.first { $0.id == 101 }?.title == "Apple — Start Page")
        #expect(entries.first { $0.id == 102 }?.title == "Reading List")
    }

    @Test func marksMinimizedHiddenAndOtherSpaceWindows() throws {
        let entries = WindowInventory.assemble(
            cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax, knownTitles: [160: "Slides"], ownPID: 999
        )
        let byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        #expect(byID[110]?.placement == .visible)
        #expect(byID[111]?.placement == .minimized)
        #expect(byID[111]?.title == "Caption list")
        #expect(byID[120]?.placement == .hidden)
        #expect(byID[160]?.placement == .otherSpace)
        #expect(byID[160]?.title == "Slides")
    }

    @Test func dropsOffscreenWindowsItHasNeverSeen() throws {
        let entries = WindowInventory.assemble(cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax, knownTitles: [:], ownPID: 999)
        // 112 and 113 are off screen and AX doesn't list them: without a title they could be hidden helpers.
        #expect(!entries.contains { $0.id == 112 || $0.id == 113 || $0.id == 160 })
    }

    @Test func skipsPalettesTinyWindowsOverlaysAgentsAndItself() throws {
        let entries = WindowInventory.assemble(cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax, knownTitles: [:], ownPID: 999)
        let ids = Set(entries.map(\.id))
        #expect(!ids.contains(103)) // 30 × 20
        #expect(!ids.contains(130)) // agent app
        #expect(!ids.contains(141)) // fully transparent
        #expect(!ids.contains(150)) // Swapview
        #expect(!ids.contains(200)) // Dock, layer 20
    }

    @Test func fallsBackToOnScreenWindowsWhenAccessibilityDoesNotAnswer() throws {
        let entries = WindowInventory.assemble(cg: try Self.fixtureRecords(), apps: Self.apps, ax: Self.ax, knownTitles: [:], ownPID: 999)
        let terminal = try #require(entries.first { $0.id == 140 })
        #expect(terminal.placement == .visible)
        #expect(terminal.title == "build — zsh")
        #expect(terminal.appName == "Terminal")
    }

    @Test func matchesAWindowThatMovedSlightly() {
        let ax = [AXWindowRecord(pid: 1, index: 0, title: "Moving", frame: CGRect(x: 103, y: 90, width: 800, height: 600), subrole: "AXStandardWindow", isMinimized: false)]
        let cg = [
            CGWindowRecord(number: 7, pid: 1, ownerName: "A", name: nil, bounds: CGRect(x: 100, y: 80, width: 800, height: 600), layer: 0, alpha: 1, isOnScreen: true),
            CGWindowRecord(number: 8, pid: 1, ownerName: "A", name: nil, bounds: CGRect(x: 0, y: 0, width: 300, height: 200), layer: 0, alpha: 1, isOnScreen: true),
        ]
        #expect(WindowInventory.match(ax: ax, cg: cg) == [0: 7])
    }

    @Test func doesNotPairWindowsOfDifferentSizes() {
        let ax = [AXWindowRecord(pid: 1, index: 0, title: "A", frame: CGRect(x: 0, y: 0, width: 800, height: 600), subrole: "AXStandardWindow", isMinimized: false)]
        let cg = [CGWindowRecord(number: 7, pid: 1, ownerName: "A", name: nil, bounds: CGRect(x: 0, y: 0, width: 400, height: 300), layer: 0, alpha: 1, isOnScreen: true)]
        #expect(WindowInventory.match(ax: ax, cg: cg).isEmpty)
    }

    @Test func displayTitleFallsBackToTheAppName() {
        let untitled = WindowEntry(id: 1, pid: 1, bundleID: nil, appName: "Calculator", title: "  ", frame: .zero, placement: .visible)
        #expect(untitled.displayTitle == "Calculator")
        #expect(untitled.accessibilityDescription == "Calculator")
        let minimized = WindowEntry(id: 2, pid: 1, bundleID: nil, appName: "Pages", title: "Proposal", frame: .zero, placement: .minimized)
        #expect(minimized.accessibilityDescription == "Proposal, Pages, Minimized")
    }
}
