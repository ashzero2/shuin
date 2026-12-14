import Foundation

/// New notes and quick capture, `spec/RULES.md` section 10.
public enum Capture {
    public static let inboxTag = "inbox"
    public static let dailyTag = "daily"

    /// The body a new note starts with: empty, or a blank title line above the open tag's written form.
    public static func newNoteBody(inTag tag: String?) -> String {
        guard let tag = tag.flatMap(TagEdit.normalizedName) else { return "" }
        return "\n" + TagEdit.writtenForm(tag)
    }

    /// Captured text without leading blank lines and trailing whitespace; nil when nothing is left.
    public static func cleaned(_ text: String) -> String? {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").split(
            separator: "\n", omittingEmptySubsequences: false)
        while let first = lines.first, first.allSatisfy(\.isWhitespace) { lines.removeFirst() }
        var joined = lines.joined(separator: "\n")
        while let last = joined.last, last.isWhitespace { joined.removeLast() }
        return joined.isEmpty ? nil : joined
    }

    /// The body of a note captured with `tag`; the tag is added below the text unless the text has it.
    public static func noteBody(_ text: String, tag: String?) -> String? {
        guard let text = cleaned(text) else { return nil }
        guard let tag = tag.flatMap(TagEdit.normalizedName),
            !TextRules.tags(in: text).contains(where: { $0.lowercased() == tag.lowercased() })
        else { return text }
        return text + "\n\n" + TagEdit.writtenForm(tag)
    }

    /// `YYYY-MM-DD` for the day `date` falls on in `calendar`.
    public static func dayTitle(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func dailyNoteBody(day: String) -> String { "# \(day)\n#\(dailyTag)" }

    public static func isDailyNote(_ body: String, day: String) -> Bool {
        TextRules.title(of: body) == day && TextRules.tags(in: body).contains { $0.lowercased() == dailyTag }
    }

    /// `body` with the captured text added as its own paragraph at the end.
    public static func appending(_ text: String, to body: String) -> String? {
        guard let text = cleaned(text) else { return nil }
        var body = body
        while let last = body.last, last.isWhitespace { body.removeLast() }
        return body.isEmpty ? text : body + "\n\n" + text
    }
}
