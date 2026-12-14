import Foundation
import GRDB
import ShuinCore

public struct TodayResult: Equatable, Sendable {
    /// Nil only when nothing was carried, no note existed and `create` was false.
    public let note: Note?
    public let created: Bool
    /// Items carried into today by this call.
    public let moved: Int

    public init(note: Note?, created: Bool, moved: Int) {
        self.note = note; self.created = created; self.moved = moved
    }
}

extension NoteStore {
    // Shaped like a day; `Daily.day(of:)` makes the exact check.
    static let dayGlob = "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"

    /// Runs carryover (`spec/RULES.md` section 11) for the day `now` falls on and returns its daily note.
    @discardableResult
    public func openToday(
        template: String = "", create: Bool = true, now: Date = Date(), calendar: Calendar = .current
    ) throws -> TodayResult {
        let day = Capture.dayTitle(now, calendar: calendar)
        return try dbWriter.write { db in
            try Self.openDay(db, day: day, template: template, create: create, now: now)
        }
    }

    /// How many items carryover would move into today; writes nothing.
    public func pendingCarryover(now: Date = Date(), calendar: Calendar = .current) throws -> Int {
        let day = Capture.dayTitle(now, calendar: calendar)
        return try dbWriter.read { db in
            let earlier = try Self.earlierDailyNotes(db, before: day)
            guard !earlier.isEmpty else { return 0 }
            let today = try Self.dailyNote(db, day: day)
            return Daily.carryover(earlier: earlier.map(\.body), today: today?.body, day: day, template: "").moved
        }
    }

    static func openDay(_ db: Database, day: String, template: String, create: Bool, now: Date) throws -> TodayResult {
        let earlier = try earlierDailyNotes(db, before: day)
        let existing = try dailyNote(db, day: day)
        let result = Daily.carryover(earlier: earlier.map(\.body), today: existing?.body, day: day, template: template)
        if existing == nil, !create, result.moved == 0 { return TodayResult(note: nil, created: false, moved: 0) }

        for (note, body) in zip(earlier, result.earlier) where body != note.body {
            var note = note
            try writeBody(db, &note, body, now: now)
        }
        if var today = existing {
            if result.today != today.body { try writeBody(db, &today, result.today, now: now) }
            return TodayResult(note: today, created: false, moved: result.moved)
        }
        let note = Note(body: result.today, createdAt: now)
        try insert(db, note)
        return TodayResult(note: try Note.fetchOne(db, key: note.id), created: true, moved: result.moved)
    }

    /// The day's daily note: the most recently edited one outside Trash (section 10).
    static func dailyNote(_ db: Database, day: String) throws -> Note? {
        try Note.filter(Column("title") == day && Column("trashed") == false && Column("deleted") == false)
            .order(Column("updated_at").desc).fetchAll(db)
            .first { Daily.day(of: $0.body) == day }
    }

    /// Daily notes before `day` that still have an open task, oldest day first.
    static func earlierDailyNotes(_ db: Database, before day: String) throws -> [Note] {
        try Note.fetchAll(
            db,
            sql: """
                SELECT * FROM note WHERE deleted = 0 AND trashed = 0 AND has_open_todo = 1
                AND title GLOB ? AND title < ? ORDER BY title, updated_at
                """, arguments: [dayGlob, day]
        ).filter { Daily.day(of: $0.body) != nil }
    }
}
