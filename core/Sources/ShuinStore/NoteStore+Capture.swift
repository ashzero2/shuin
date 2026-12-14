import Foundation
import GRDB
import ShuinCore

public enum CaptureDestination: Equatable, Sendable {
    case note(tag: String?)
    case daily

    public static let inbox = CaptureDestination.note(tag: Capture.inboxTag)
}

extension NoteStore {
    /// Saves captured text (`spec/RULES.md` section 10); returns the note written, or nil for blank text.
    @discardableResult
    public func capture(
        _ text: String, to destination: CaptureDestination, now: Date = Date(), calendar: Calendar = .current
    ) throws -> Note? {
        switch destination {
        case .note(let tag):
            guard let body = Capture.noteBody(text, tag: tag) else { return nil }
            return try createNote(body: body, now: now)
        case .daily:
            guard Capture.cleaned(text) != nil else { return nil }
            let day = Capture.dayTitle(now, calendar: calendar)
            return try dbWriter.write { db in
                let candidates = try Note.filter(
                    Column("title") == day && Column("trashed") == false && Column("deleted") == false
                )
                .order(Column("updated_at").desc).fetchAll(db)
                var note: Note
                if let found = candidates.first(where: { Capture.isDailyNote($0.body, day: day) }) {
                    note = found
                } else {
                    note = Note(body: Capture.dailyNoteBody(day: day), createdAt: now)
                    try Self.insert(db, note)
                    note = try Note.fetchOne(db, key: note.id)!
                }
                try Self.writeBody(db, &note, Capture.appending(text, to: note.body) ?? note.body, now: now)
                return note
            }
        }
    }
}
