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
        _ text: String, to destination: CaptureDestination, dailyTemplate: String = "", now: Date = Date(),
        calendar: Calendar = .current
    ) throws -> Note? {
        switch destination {
        case .note(let tag):
            guard let body = Capture.noteBody(text, tag: tag) else { return nil }
            return try createNote(body: body, now: now)
        case .daily:
            guard Capture.cleaned(text) != nil else { return nil }
            let day = Capture.dayTitle(now, calendar: calendar)
            return try dbWriter.write { db in
                guard var note = try Self.openDay(db, day: day, template: dailyTemplate, create: true, now: now).note
                else { return nil }
                try Self.writeBody(db, &note, Capture.appending(text, to: note.body) ?? note.body, now: now)
                return note
            }
        }
    }
}
