import Foundation
import ShuinStore

extension AppModel {
    /// A note `newNote` made and nobody typed into is removed when left (`spec/RULES.md` section 10).
    func discardIfUntouched(_ id: String) {
        guard let fresh = untouchedNote, fresh.id == id else { return }
        untouchedNote = nil
        guard let note = note(id), !note.deleted, note.body == fresh.body else { return }
        deleteForever(id)
    }

    @discardableResult
    func capture(_ text: String, to destination: CaptureDestination) -> Note? {
        guard let note = try? store.capture(text, to: destination, dailyTemplate: dailyTemplate) else { return nil }
        sync.noteChanged()
        return note
    }
}
