import Foundation

/// Type-to-filter: matches what the person types against the app name and the window title.
///
/// Ranking, best first: the app name starts with the query; a word in the title or app name starts with it;
/// it appears anywhere; its letters appear in order as word initials, or anywhere in order in the app name ("gd" finds "Google
/// Docs"). Case and accents are ignored. Ties keep the most-recently-used order.
public enum SearchMatcher {
    public static func score(_ query: String, entry: WindowEntry) -> Int? {
        let needle = normalize(query)
        guard !needle.isEmpty else { return 0 }
        let app = normalize(entry.appName)
        let title = normalize(entry.title)

        if app.hasPrefix(needle) { return 100 }
        if wordPrefix(needle, in: title) || wordPrefix(needle, in: app) { return 80 }
        if title.hasPrefix(needle) { return 75 }
        if title.contains(needle) || app.contains(needle) { return 60 }
        if initials(of: app + " " + title).hasPrefix(needle) { return 40 }
        // Loose matching only on app names: on titles it finds too much ("saf" in "scan.pdf").
        if isSubsequence(needle, of: app) { return 20 }
        return nil
    }

    /// Entries that match, best first; equal scores keep their order.
    public static func filter(_ entries: [WindowEntry], query: String) -> [WindowEntry] {
        guard !normalize(query).isEmpty else { return entries }
        return entries.enumerated()
            .compactMap { offset, entry in score(query, entry: entry).map { (offset, $0, entry) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
            .map(\.2)
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
    }

    static func words(_ text: String) -> [Substring] {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
    }

    static func wordPrefix(_ needle: String, in text: String) -> Bool {
        words(text).contains { $0.hasPrefix(needle) }
    }

    static func initials(of text: String) -> String {
        String(words(text).compactMap(\.first))
    }

    static func isSubsequence(_ needle: String, of text: String) -> Bool {
        var remaining = needle.makeIterator()
        var next = remaining.next()
        for character in text where character == next {
            next = remaining.next()
            if next == nil { return true }
        }
        return next == nil
    }
}
