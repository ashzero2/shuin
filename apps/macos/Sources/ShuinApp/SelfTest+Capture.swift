import Foundation
import ShuinStore

extension SelfTest {
    static func capture() async {
        step("capture")
        let suite = "app.shuin.capture-check"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: AppModel.welcomeShownKey)
        defaults.set(CaptureSettings.Shortcut.off.rawValue, forKey: "captureShortcut")
        guard let store = try? NoteStore.inMemory(), (try? store.insert([Note(body: "# Mine\n#work")])) != nil
        else { return expect(false, "an in-memory library opens") }
        let model = AppModel(store: store, credentials: MemoryCredentialStore(), defaults: defaults)
        func all() -> [Note] { (try? store.notes(in: .all)) ?? [] }
        let mine = all().first!.id

        model.selectSidebar(.tag("work"))
        model.newNote()
        await settle()
        let fresh = model.selectedNoteID
        expect(fresh != mine && model.note(fresh ?? "")?.body == "\n#work", "a new note in a tag starts tagged")
        model.selectedNoteID = mine
        expect(model.note(fresh ?? "") == nil, "leaving it untouched discards it")
        model.newNote()
        await settle()
        let first = model.selectedNoteID
        model.newNote()
        await settle()
        expect(model.note(first ?? "") == nil && all().count == 2, "a second new note replaces an untouched first")
        let typed = model.selectedNoteID!
        model.edit(typed, "Kept\n#work")
        model.selectedNoteID = mine
        expect(model.note(typed)?.body == "Kept\n#work", "a note you typed in is kept")
        model.trash(typed)

        expect(model.capture(" \n", to: .inbox) == nil, "blank capture saves nothing")
        expect(model.capture("Call Sam", to: .inbox)?.body == "Call Sam\n\n#inbox", "capture to the inbox")
        let day = model.capture("One", to: .daily)
        expect(model.capture("Two", to: .daily)?.id == day?.id, "captures share the day's daily note")

        var s = CaptureSettings()
        s.destination = .note
        s.tag = "a#b"
        expect(s.target() == .note(tag: nil), "an invalid capture tag saves untagged")
        s.tag = " reading  list "
        expect(s.target() == .note(tag: "reading list"), "the capture tag is normalised")
        expect(s.describe() == "New note in #reading list#", "the panel names where text goes")
        model.captureSettings = s
        expect(CaptureSettings.saved(defaults) == s, "capture settings persist")

        let capture = QuickCapture(model: model)
        if AppRuntime.capture.model.captureSettings.shortcut == s.shortcut, !AppRuntime.capture.shortcutTaken {
            expect(capture.shortcutTaken, "a shortcut already in use is reported")
        }
        model.captureSettings.shortcut = .off
        expect(!capture.shortcutTaken, "no shortcut, nothing to collide with")
        expect(!capture.open(URL(string: "https://example.com/capture?text=x")!), "other schemes are ignored")
        expect(!capture.open(URL(string: "shuin://nonsense")!), "unknown actions are ignored")
        let before = all().count
        expect(capture.open(URL(string: "shuin://capture?text=From%20Shortcuts&to=inbox")!), "capture URL is handled")
        expect(
            all().contains { $0.body == "From Shortcuts\n\n#inbox" } && all().count == before + 1,
            "a capture URL with text saves without a panel")
        capture.open(URL(string: "shuin://capture?text=Tagged&to=note&tag=work")!)
        expect(all().contains { $0.body == "Tagged\n\n#work" }, "a capture URL can pick a tag")
        capture.open(URL(string: "shuin://capture?to=daily")!)
        expect(capture.isShown && capture.destination == .daily, "a capture URL without text opens the panel")

        capture.show("selected text")
        expect(capture.draft == "selected text", "Services text fills the panel")
        capture.close()
        capture.show("more")
        expect(capture.draft == "selected text\n\nmore", "a closed panel keeps its draft and adds to it")
        capture.destination = .inbox
        capture.save()
        expect(!capture.isShown && capture.draft.isEmpty, "saving closes the panel and clears it")
        expect(all().contains { $0.body == "selected text\n\nmore\n\n#inbox" }, "the panel saves to its destination")
        expect(capture.lastSaved == "Inbox", "and remembers where")
    }
}
