import CoreGraphics
import Foundation
import Testing
@testable import SwapviewCore

func window(_ id: WindowNumber, _ app: String, _ title: String, pid: Int32 = 1, placement: WindowPlacement = .visible,
            frame: CGRect = CGRect(x: 0, y: 0, width: 800, height: 600), bundle: String? = nil) -> WindowEntry {
    WindowEntry(id: id, pid: pid, bundleID: bundle ?? "test.\(app.lowercased())", appName: app, title: title, frame: frame, placement: placement)
}

struct MRUListTests {
    @Test func touchMovesToFrontWithoutDuplicates() {
        var list = MRUList()
        list.seed([1, 2, 3])
        list.touch(3)
        list.touch(2)
        #expect(list.order == [2, 3, 1])
    }

    @Test func sortsKnownFirstAndKeepsUnknownOrder() {
        var list = MRUList()
        list.touch(30)
        list.touch(10)
        let entries = [window(5, "A", "a"), window(10, "B", "b"), window(6, "C", "c"), window(30, "D", "d")]
        #expect(list.sorted(entries).map(\.id) == [10, 30, 5, 6])
    }

    @Test func pruneAndCapacity() {
        var list = MRUList(capacity: 3)
        for id: WindowNumber in 1...5 { list.touch(id) }
        #expect(list.order == [5, 4, 3])
        list.prune(keeping: [3, 5])
        #expect(list.order == [5, 3])
        list.remove(5)
        #expect(list.order == [3])
    }

    @Test func seedAppendsOnlyNewWindows() {
        var list = MRUList()
        list.touch(2)
        list.seed([1, 2, 3])
        #expect(list.order == [2, 1, 3])
    }
}

struct WindowFilterTests {
    let entries = [
        window(1, "Safari", "a", pid: 1, bundle: "com.apple.Safari"),
        window(2, "Pages", "b", pid: 2, placement: .minimized),
        window(3, "Notes", "c", pid: 3, placement: .hidden),
        window(4, "Mail", "d", pid: 4, placement: .otherSpace),
        window(5, "Safari", "e", pid: 1, frame: CGRect(x: 2000, y: 0, width: 800, height: 600), bundle: "com.apple.Safari"),
        window(6, "1Password", "Vault", pid: 6, bundle: "com.1password.1password"),
    ]
    let display = CGRect(x: 0, y: 0, width: 1728, height: 1117)

    @Test func defaultsShowEverything() {
        let filter = WindowFilter(settings: SwapviewSettings(), currentDisplay: display)
        #expect(filter.apply(entries).count == 6)
    }

    @Test func thisSpaceHidesOtherSpaces() {
        var settings = SwapviewSettings()
        settings.spaces = .current
        #expect(WindowFilter(settings: settings, currentDisplay: display).apply(entries).map(\.id) == [1, 2, 3, 5, 6])
    }

    @Test func minimizedAndHiddenSwitches() {
        var settings = SwapviewSettings()
        settings.includeMinimized = false
        settings.includeHidden = false
        #expect(WindowFilter(settings: settings, currentDisplay: display).apply(entries).map(\.id) == [1, 4, 5, 6])
    }

    @Test func thisDisplayUsesTheWindowCentre() {
        var settings = SwapviewSettings()
        settings.displays = .current
        #expect(!WindowFilter(settings: settings, currentDisplay: display).apply(entries).contains { $0.id == 5 })
        // Straddling: centre on the display wins.
        #expect(WindowFilter.isMostlyOn(CGRect(x: 1400, y: 0, width: 600, height: 400), display: display))
        #expect(!WindowFilter.isMostlyOn(CGRect(x: 1600, y: 0, width: 600, height: 400), display: display))
    }

    @Test func exclusionsByBundleID() {
        var settings = SwapviewSettings()
        settings.exclude(bundleID: "com.1password.1password")
        settings.exclude(bundleID: "com.1password.1password")
        #expect(settings.excludedBundleIDs.count == 1)
        #expect(!WindowFilter(settings: settings, currentDisplay: nil).apply(entries).contains { $0.id == 6 })
        settings.include(bundleID: "com.1password.1password")
        #expect(WindowFilter(settings: settings, currentDisplay: nil).apply(entries).contains { $0.id == 6 })
    }

    @Test func appScopeShowsOneApp() {
        let filter = WindowFilter(settings: SwapviewSettings(), currentDisplay: nil, scope: .app(pid: 1, name: "Safari"))
        #expect(filter.apply(entries).map(\.id) == [1, 5])
    }
}

struct SearchMatcherTests {
    let entries = [
        window(1, "Safari", "Apple — Start Page"),
        window(2, "Pages", "Exhibition proposal"),
        window(3, "Google Chrome", "Google Docs — Budget"),
        window(4, "Terminal", "exports — zsh"),
        window(5, "Préview", "scan.pdf"),
    ]

    @Test func appNamePrefixRanksFirst() {
        #expect(SearchMatcher.filter(entries, query: "pa").map(\.id).first == 2)
        #expect(SearchMatcher.filter(entries, query: "saf").map(\.id) == [1])
    }

    @Test func titleWordsAndSubstrings() {
        #expect(SearchMatcher.filter(entries, query: "budget").map(\.id) == [3])
        #expect(SearchMatcher.filter(entries, query: "proposal").map(\.id) == [2])
        #expect(SearchMatcher.filter(entries, query: "xpor").map(\.id).contains(4))
    }

    @Test func initialsAndSubsequence() {
        #expect(SearchMatcher.filter(entries, query: "gc").map(\.id).first == 3)
        #expect(SearchMatcher.score("trml", entry: entries[3]) != nil)
    }

    @Test func ignoresCaseAndAccents() {
        #expect(SearchMatcher.filter(entries, query: "PREVIEW").map(\.id) == [5])
    }

    @Test func emptyQueryKeepsEverythingInOrder() {
        #expect(SearchMatcher.filter(entries, query: "  ").map(\.id) == [1, 2, 3, 4, 5])
    }

    @Test func noMatch() {
        #expect(SearchMatcher.filter(entries, query: "qqq").isEmpty)
    }
}

struct SheetLayoutTests {
    let screen = CGSize(width: 1728 * 0.88, height: 1080 * 0.8)

    @Test(arguments: 1...60)
    func everyCountFitsTheScreen(count: Int) {
        let layout = SheetLayout.compute(count: count, available: screen)
        #expect(layout.panelSize.width <= screen.width + 0.5)
        #expect(layout.panelSize.height <= screen.height + 0.5)
        #expect(layout.frameWidth >= SheetMetrics().minFrameWidth)
        #expect(layout.frameWidth <= SheetMetrics().maxFrameWidth)
        #expect(layout.columns * layout.rows >= count)
        // Balanced: the last row is never missing a whole row's worth.
        #expect(layout.columns * layout.rows - count < layout.columns)
    }

    @Test func framesShrinkAsWindowsAreAdded() {
        var previous = CGFloat.infinity
        for count in 1...60 {
            let width = SheetLayout.compute(count: count, available: screen).frameWidth
            #expect(width <= previous)
            previous = width
        }
    }

    @Test func twoWindowsSitSideBySideAtFullSize() {
        let layout = SheetLayout.compute(count: 2, available: screen)
        #expect(layout.columns == 2 && layout.rows == 1)
        #expect(layout.frameWidth == SheetMetrics().maxFrameWidth)
        #expect(!layout.scrolls)
    }

    @Test func sixtyWindowsOnASmallScreenScroll() {
        let small = CGSize(width: 1280 * 0.88, height: 800 * 0.8)
        let layout = SheetLayout.compute(count: 60, available: small)
        #expect(layout.scrolls)
        #expect(layout.frameWidth == SheetMetrics().minFrameWidth)
        #expect(layout.viewportSize.height < layout.gridSize.height)
        #expect(layout.panelSize.height <= small.height + 0.5)
    }

    @Test func sixtyWindowsOnALargeScreenFitWithoutScrolling() {
        let layout = SheetLayout.compute(count: 60, available: CGSize(width: 2560 * 0.88, height: 1440 * 0.8))
        #expect(!layout.scrolls)
    }

    @Test func emptySheetUsesTheMessageSize() {
        let layout = SheetLayout.compute(count: 0, available: screen)
        #expect(layout.panelSize == SheetMetrics().messagePanelSize)
    }

    @Test func rectsDoNotOverlapAndLeaveRoomForTheSelectionFrame() {
        let layout = SheetLayout.compute(count: 12, available: screen)
        let a = layout.rect(of: 0), b = layout.rect(of: 1)
        #expect(b.minX - a.maxX == layout.gap)
        #expect(layout.gap >= 2 * (4 + 3))
        #expect(layout.position(of: layout.columns) == (1, 0))
    }

    @Test func largerTextMakesTallerCaptions() {
        let large = SheetMetrics.forTextScale(TextSize.large.scale)
        #expect(large.captionHeight > SheetMetrics().captionHeight)
        let layout = SheetLayout.compute(count: 8, available: screen, metrics: large)
        #expect(layout.captionHeight == large.captionHeight)
    }
}

struct SwitcherStateTests {
    let entries = (1...7).map { window(WindowNumber($0), "App\($0)", "Window \($0)", pid: Int32($0)) }

    @Test func startsOnThePreviousWindow() {
        #expect(SwitcherState(entries: entries, mode: .held).selectedID == 2)
        #expect(SwitcherState(entries: entries, mode: .held, backwards: true).selectedID == 7)
        #expect(SwitcherState(entries: [entries[0]], mode: .held).selectedID == 1)
        #expect(SwitcherState(entries: [], mode: .held).selectedID == nil)
    }

    @Test func tabWraps() {
        var state = SwitcherState(entries: entries, mode: .held)
        for _ in 0..<5 { state.selectNext() }
        #expect(state.selectedID == 7)
        state.selectNext()
        #expect(state.selectedID == 1)
        state.selectPrevious()
        #expect(state.selectedID == 7)
    }

    @Test func arrowsMoveInTheGrid() {
        // 7 windows in 3 columns: rows [1 2 3] [4 5 6] [7].
        var state = SwitcherState(entries: entries, mode: .held)
        state.move(.down, columns: 3)
        #expect(state.selectedID == 5)
        state.move(.down, columns: 3) // nothing below 5: goes to the last frame
        #expect(state.selectedID == 7)
        state.move(.up, columns: 3)
        #expect(state.selectedID == 4)
        state.move(.up, columns: 3)
        #expect(state.selectedID == 1)
        state.move(.up, columns: 3)
        #expect(state.selectedID == 1)
        state.move(.left, columns: 3)
        #expect(state.selectedID == 7)
        state.move(.right, columns: 3)
        #expect(state.selectedID == 1)
    }

    @Test func typingFiltersAndLatches() {
        var state = SwitcherState(entries: entries, mode: .held)
        state.type("app5")
        #expect(state.mode == .latched)
        #expect(state.visible.map(\.id) == [5])
        #expect(state.selectedID == 5)
        state.deleteBackward()
        #expect(state.query == "app")
        #expect(state.visible.count == 7)
        state.clearQuery()
        #expect(state.query.isEmpty)
    }

    @Test func clearingTheFilterKeepsTheSelection() {
        var state = SwitcherState(entries: entries, mode: .held)
        state.type("window 6")
        #expect(state.selectedID == 6)
        state.clearQuery()
        #expect(state.selectedID == 6)
    }

    @Test func removingTheSelectedWindowSelectsTheNextOne() {
        var state = SwitcherState(entries: entries, mode: .held)
        state.select(3)
        state.remove([3])
        #expect(state.selectedID == 4)
        state.select(7)
        state.remove([7])
        #expect(state.selectedID == 6)
        state.remove(Set(entries.map(\.id)))
        #expect(state.selectedID == nil)
    }

    @Test func updateKeepsPosition() {
        var state = SwitcherState(entries: entries, mode: .held)
        var minimized = entries[1]
        minimized.placement = .minimized
        state.update(minimized)
        #expect(state.selected?.placement == .minimized)
        #expect(state.positionDescription == "2 of 7")
    }

    @Test func selectIgnoresUnknownWindows() {
        var state = SwitcherState(entries: entries, mode: .held)
        state.select(99)
        #expect(state.selectedID == 2)
    }
}

struct SwitcherKeysTests {
    func command(_ keyCode: UInt16, _ characters: String? = nil, _ modifiers: KeyShortcut.Modifiers = [], _ mode: SwitcherMode = .held) -> SwitcherCommand {
        SwitcherKeys.command(keyCode: keyCode, characters: characters, modifiers: modifiers, mode: mode)
    }

    @Test func navigation() {
        #expect(command(KeyCode.tab, "\t", .option) == .next)
        #expect(command(KeyCode.tab, "\t", [.option, .shift]) == .previous)
        #expect(command(KeyCode.leftArrow) == .move(.left))
        #expect(command(KeyCode.downArrow) == .move(.down))
        #expect(command(KeyCode.returnKey) == .commit)
        #expect(command(KeyCode.escape) == .escape)
        #expect(command(KeyCode.home) == .first)
        #expect(command(KeyCode.end) == .last)
    }

    @Test func heldLettersActOrStartAFilter() {
        #expect(command(12, "q", .option) == .perform(.quit))
        #expect(command(13, "w", .option) == .perform(.close))
        #expect(command(46, "m", .option) == .perform(.minimize))
        #expect(command(4, "H", [.option, .shift]) == .perform(.hide))
        #expect(command(1, "s", .option) == .type("s"))
        #expect(command(KeyCode.space, " ", .option) == .startFilter)
        #expect(command(18, "1", .option) == .type("1"))
    }

    @Test func latchedLettersTypeAndCommandLettersAct() {
        #expect(command(12, "q", [], .latched) == .type("q"))
        #expect(command(12, "q", .command, .latched) == .perform(.quit))
        #expect(command(1, "s", .command, .latched) == .ignore)
        #expect(command(KeyCode.space, " ", [], .latched) == .type(" "))
        #expect(command(KeyCode.delete, nil, [], .latched) == .deleteBackward)
    }

    @Test func ignoresUntypeableKeys() {
        #expect(command(122, "\u{F704}", .option) == .ignore)
        #expect(command(99, nil, .option) == .ignore)
    }
}

struct KeyShortcutTests {
    @Test func defaultsAndText() {
        #expect(KeyShortcut.defaultSwitch.description == "⌥⇥")
        #expect(KeyShortcut.defaultSwitch.keyCaps == ["⌥", "Tab"])
        #expect(KeyShortcut.defaultSwitch.spokenName == "Option-Tab")
        #expect(KeyShortcut.defaultAppWindows.description == "⌥`")
        #expect(KeyShortcut(keyCode: 0, modifiers: [.control, .command]).keyCaps == ["⌃", "⌘", "A"])
        #expect(KeyShortcut(keyCode: 122, modifiers: .option).description == "⌥F1")
    }

    @Test func holdModifiersIgnoreShift() {
        #expect(KeyShortcut(keyCode: 48, modifiers: [.option, .shift]).holdModifiers == .option)
    }

    @Test func validation() {
        #expect(KeyShortcut(keyCode: 48, modifiers: .shift).validate(against: nil) == .needsHoldModifier)
        #expect(KeyShortcut(keyCode: 48, modifiers: []).validate(against: nil) == .needsHoldModifier)
        #expect(KeyShortcut(keyCode: KeyCode.escape, modifiers: .option).validate(against: nil) == .reservedKey)
        #expect(KeyShortcut.defaultSwitch.validate(against: .defaultSwitch) == .sameAsOther)
        #expect(KeyShortcut.defaultSwitch.validate(against: .defaultAppWindows) == nil)
    }

    @Test func codableRoundTrip() throws {
        let shortcut = KeyShortcut(keyCode: 50, modifiers: [.control, .option])
        let data = try JSONEncoder().encode(shortcut)
        #expect(try JSONDecoder().decode(KeyShortcut.self, from: data) == shortcut)
    }
}

struct SettingsStoreTests {
    func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("swapview-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func missingFileGivesDefaults() throws {
        let store = SettingsStore(directory: try temporaryDirectory())
        #expect(store.load() == SwapviewSettings())
        #expect(store.issue == nil)
    }

    @Test func roundTrip() throws {
        let store = SettingsStore(directory: try temporaryDirectory())
        var settings = SwapviewSettings()
        settings.takeOverCommandTab = true
        settings.spaces = .current
        settings.exclude(bundleID: "com.example.vault")
        settings.switchShortcut = KeyShortcut(keyCode: 48, modifiers: .control)
        try store.save(settings)
        #expect(store.load() == settings)
    }

    @Test func damagedFileIsSetAsideAndReported() throws {
        let directory = try temporaryDirectory()
        let store = SettingsStore(directory: directory)
        try Data("{ not json".utf8).write(to: store.fileURL)
        #expect(store.load() == SwapviewSettings())
        guard case let .damaged(name) = store.issue else { Issue.record("expected damaged"); return }
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path))
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path))
    }

    @Test func newerFormatIsRefusedAndNeverOverwritten() throws {
        let store = SettingsStore(directory: try temporaryDirectory())
        let newer = Data(#"{"version": 7, "futureThing": true}"#.utf8)
        try newer.write(to: store.fileURL)
        #expect(store.load() == SwapviewSettings())
        #expect(store.issue == .newerFormat(version: 7))
        try store.save(SwapviewSettings())
        #expect(try Data(contentsOf: store.fileURL) == newer)
    }

    @Test func olderFileWithMissingKeysKeepsDefaults() throws {
        let store = SettingsStore(directory: try temporaryDirectory())
        try Data(#"{"version": 1, "includeMinimized": false}"#.utf8).write(to: store.fileURL)
        let settings = store.load()
        #expect(settings.includeMinimized == false)
        #expect(settings.switchShortcut == .defaultSwitch)
        #expect(settings.spaces == .all)
    }
}

struct ContrastTests {
    @Test func knownRatios() {
        #expect(abs(Contrast.ratio(RGB(hex: 0x000000), RGB(hex: 0xFFFFFF)) - 21) < 0.01)
        #expect(abs(Contrast.ratio(RGB(hex: 0x777777), RGB(hex: 0xFFFFFF)) - 4.48) < 0.02)
        #expect(Contrast.ratio(RGB(hex: 0xFFFFFF, alpha: 0), RGB(hex: 0x000000)) < 1.01)
    }

    @Test func hexDescription() {
        #expect(RGB(hex: 0xB93D2C).description == "#B93D2C")
    }
}
