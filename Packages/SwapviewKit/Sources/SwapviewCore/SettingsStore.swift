import Foundation

/// Reads and writes `settings.json` in Swapview's Application Support folder.
///
/// Writes are atomic (a temporary file, then a rename), so a force quit never leaves half a file. A file that
/// can't be read is moved aside as `settings.damaged-<date>.json` and reported; a file from a newer Swapview
/// is left untouched and Swapview runs with defaults without saving over it.
public final class SettingsStore: @unchecked Sendable {
    public enum LoadIssue: Equatable, Sendable {
        /// The file was damaged; it was moved to this name.
        case damaged(movedTo: String)
        /// The file is from a newer Swapview (its format version). It is left as it is.
        case newerFormat(version: Int)

        public var message: String {
            switch self {
            case let .damaged(name):
                "Swapview’s settings file couldn’t be read, so it was set aside as “\(name)” and the defaults are in use."
            case let .newerFormat(version):
                "These settings were saved by a newer Swapview (format \(version)). They’re left unchanged; this copy uses the defaults and won’t save over them."
            }
        }
    }

    public let fileURL: URL
    public private(set) var issue: LoadIssue?
    private let lock = NSLock()

    public init(directory: URL) {
        fileURL = directory.appendingPathComponent("settings.json")
    }

    /// `~/Library/Application Support/Swapview/`.
    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Swapview", isDirectory: true)
    }

    public func load() -> SwapviewSettings {
        lock.lock()
        defer { lock.unlock() }
        issue = nil
        guard let data = try? Data(contentsOf: fileURL) else { return SwapviewSettings() }
        if let version = Self.formatVersion(of: data), version > SwapviewSettings.currentVersion {
            issue = .newerFormat(version: version)
            return SwapviewSettings()
        }
        do {
            var settings = try JSONDecoder().decode(SwapviewSettings.self, from: data)
            settings.version = SwapviewSettings.currentVersion
            return settings
        } catch {
            issue = .damaged(movedTo: setAside())
            return SwapviewSettings()
        }
    }

    /// Saves atomically. Does nothing while a newer file is on disk.
    public func save(_ settings: SwapviewSettings) throws {
        lock.lock()
        defer { lock.unlock() }
        if case .newerFormat = issue { return }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var copy = settings
        copy.version = SwapviewSettings.currentVersion
        try encoder.encode(copy).write(to: fileURL, options: [.atomic])
    }

    static func formatVersion(of data: Data) -> Int? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (object["version"] as? NSNumber)?.intValue
    }

    private func setAside() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        let name = "settings.damaged-\(formatter.string(from: Date())).json"
        let destination = fileURL.deletingLastPathComponent().appendingPathComponent(name)
        try? FileManager.default.removeItem(at: destination)
        try? FileManager.default.moveItem(at: fileURL, to: destination)
        return name
    }
}
