import Foundation

/// Daily notes and carryover, `spec/RULES.md` section 11.
public enum Daily {
    public static let carriedHeading = "## Carried over"
    public static let carryoverMarker = "{{carryover}}"

    public enum TaskState: Equatable, Sendable { case open, done, migrated }

    public struct Counts: Equatable, Sendable {
        public var done = 0, open = 0, migrated = 0
        public init(done: Int = 0, open: Int = 0, migrated: Int = 0) {
            self.done = done; self.open = open; self.migrated = migrated
        }
    }

    public struct Carryover: Equatable, Sendable {
        /// The earlier notes' bodies, in the order given; unchanged ones are equal to the input.
        public var earlier: [String]
        public var today: String
        /// Items copied into today (skipped duplicates are not counted).
        public var moved: Int
    }

    // A box needs whitespace or end of line after it (section 4).
    private static let taskLine = try! NSRegularExpression(
        pattern: #"^([ \t]*)(?:[-*+]|[0-9]+\.)[ \t]+\[([ xX>])\](?=[ \t]|$)"#)

    /// The task state of one line, ignoring fences (callers drop fenced lines).
    public static func taskState(of line: String) -> TaskState? {
        let ns = line as NSString
        guard let m = taskLine.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        switch ns.substring(with: m.range(at: 2)) {
        case " ": return .open
        case ">": return .migrated
        default: return .done
        }
    }

    public static func counts(in body: String) -> Counts {
        var c = Counts()
        let lines = split(body)
        let roles = Fence.lineRoles(in: body)
        for (line, role) in zip(lines, roles) where role == .none {
            switch taskState(of: line) {
            case .open?: c.open += 1
            case .done?: c.done += 1
            case .migrated?: c.migrated += 1
            case nil: break
            }
        }
        return c
    }

    /// True for a real calendar date written `YYYY-MM-DD`.
    public static func isDay(_ text: String) -> Bool {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard text.count == 10, parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
            text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "-") }),
            let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]), (1...12).contains(m)
        else { return false }
        return (1...daysIn(month: m, year: y)).contains(d)
    }

    /// The note's day when it is a daily note, else nil.
    public static func day(of body: String) -> String? {
        let title = TextRules.title(of: body)
        guard isDay(title), TextRules.tags(in: body).contains(where: { $0.lowercased() == Capture.dailyTag })
        else { return nil }
        return title
    }

    /// English weekday name of a `YYYY-MM-DD` day (Gregorian), "" if it is not a day.
    public static func weekday(of day: String) -> String {
        guard isDay(day) else { return "" }
        let p = day.split(separator: "-").compactMap { Int($0) }
        // Sakamoto's method, 0 = Sunday.
        let t = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        let y = p[1] < 3 ? p[0] - 1 : p[0]
        let w = (y + y / 4 - y / 100 + y / 400 + t[p[1] - 1] + p[2]) % 7
        return ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][w]
    }

    /// Moves open tasks from `earlier` daily notes (oldest first) into today's note, or into a new one
    /// made from `template` when `today` is nil.
    public static func carryover(earlier: [String], today: String?, day: String, template: String) -> Carryover {
        var keys = Set<String>()
        if let today {
            for (line, role) in zip(split(today), Fence.lineRoles(in: today)) where role == .none {
                if taskState(of: line) == .open { keys.insert(trimmedLeading(line)) }
            }
        }
        var items: [[String]] = []
        var updated: [String] = []
        for body in earlier {
            var lines = split(body)
            let roles = Fence.lineRoles(in: body)
            var i = 0
            while i < lines.count {
                guard roles[i] == .none, taskState(of: lines[i]) == .open else { i += 1; continue }
                let indent = columns(lines[i])
                var item = [lines[i]]
                lines[i] = migrated(lines[i])
                var j = i + 1
                while j < lines.count, !isBlank(lines[j]), columns(lines[j]) > indent {
                    item.append(lines[j])
                    if roles[j] == .none, taskState(of: lines[j]) == .open { lines[j] = migrated(lines[j]) }
                    j += 1
                }
                let copied = item.map { dedent($0, by: indent) }
                if keys.insert(copied[0]).inserted { items.append(copied) }
                i = j
            }
            updated.append(lines.joined(separator: "\n"))
        }
        let moved = items.count
        let itemLines = items.flatMap { $0 }

        guard let today else {
            return Carryover(
                earlier: updated, today: newBody(day: day, template: template, items: itemLines), moved: moved)
        }
        guard !itemLines.isEmpty else { return Carryover(earlier: updated, today: today, moved: 0) }
        var lines = split(today)
        let roles = Fence.lineRoles(in: today)
        if let heading = lines.indices.first(where: { roles[$0] == .none && lines[$0] == carriedHeading }) {
            var end = heading + 1
            while end < lines.count, !isBlank(lines[end]), !isHeading(lines[end]) { end += 1 }
            lines.insert(contentsOf: itemLines, at: end)
        } else {
            let title = lines.firstIndex(where: { !isBlank($0) }) ?? 0
            var section = [carriedHeading] + itemLines
            let next = title + 1
            if next < lines.count, !isBlank(lines[next]) { section.append("") }
            lines.insert(contentsOf: section, at: min(next, lines.count))
        }
        return Carryover(earlier: updated, today: lines.joined(separator: "\n"), moved: moved)
    }

    /// A new daily note for `day` from `template`, with `items` (already copied task lines) carried in.
    public static func newBody(day: String, template: String, items: [String] = []) -> String {
        let expanded = template.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "{{date}}", with: day)
            .replacingOccurrences(of: "{{weekday}}", with: weekday(of: day))
        var lines = expanded.isEmpty ? [] : split(expanded)
        let section = items.isEmpty ? [] : [carriedHeading] + items
        if let marker = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == carryoverMarker }) {
            lines.replaceSubrange(marker...marker, with: section)
        } else if !section.isEmpty {
            lines = section + (lines.isEmpty ? [] : [""] + lines)
        }
        var text = lines.joined(separator: "\n")
        while let last = text.last, last.isWhitespace { text.removeLast() }
        var body = "# " + day + (text.isEmpty ? "" : "\n" + text)
        if !TextRules.tags(in: text).contains(where: { $0.lowercased() == Capture.dailyTag }) {
            body += text.isEmpty ? "\n#" + Capture.dailyTag : "\n\n#" + Capture.dailyTag
        }
        return body
    }

    // MARK: Lines

    private static func split(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private static func isBlank(_ line: String) -> Bool { line.allSatisfy(\.isWhitespace) }

    private static func isHeading(_ line: String) -> Bool {
        line.range(of: #"^#{1,6}[ \t]"#, options: .regularExpression) != nil
    }

    private static func columns(_ line: String) -> Int {
        var n = 0
        for c in line {
            if c == " " { n += 1 } else if c == "\t" { n += 4 } else { break }
        }
        return n
    }

    private static func trimmedLeading(_ line: String) -> String {
        String(line.drop(while: { $0 == " " || $0 == "\t" }))
    }

    /// Drops leading whitespace worth up to `columns`.
    private static func dedent(_ line: String, by columns: Int) -> String {
        var used = 0
        var rest = Substring(line)
        while used < columns, let c = rest.first, c == " " || c == "\t" {
            used += c == "\t" ? 4 : 1
            rest = rest.dropFirst()
        }
        return String(rest)
    }

    private static func migrated(_ line: String) -> String {
        guard let open = line.range(of: "[ ]") else { return line }
        return line.replacingCharacters(in: open, with: "[>]")
    }

    private static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }
}
