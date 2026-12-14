import AppKit
import Foundation
import ShuinCore
import ShuinEditor
import ShuinStore

extension SelfTest {
    /// Today and the journal on the demo library, which is already carried over to today.
    static func dailyJournal(_ model: AppModel) async {
        step("Today opens today's daily note and lists the journal")
        let today = Capture.dayTitle(Date())
        model.selectSidebar(.today)
        await settle()
        expect(model.sidebar == .today, "Today is selected")
        expect(model.selectedNote?.title == today, "today's daily note is open: \(model.selectedNote?.title ?? "none")")
        expect(
            model.notes.count == 3 && model.notes.first?.title == today, "the journal lists daily notes, newest first")
        expect(model.journalDays[today]?.counts == Daily.Counts(done: 1, open: 3), "today's counts")
        let yesterday = Capture.dayTitle(Date().addingTimeInterval(-86_400))
        expect(model.journalDays[yesterday]?.counts.migrated == 2, "yesterday shows what slipped")

        model.openAdjacentDay(-1)
        await settle()
        expect(model.selectedNote?.title == yesterday, "Previous Day opens yesterday")
        model.openAdjacentDay(-1)
        await settle()
        expect(
            model.selectedNote?.title == Capture.dayTitle(Date().addingTimeInterval(-3 * 86_400)),
            "Previous Day skips days without a note")
        model.openAdjacentDay(1)
        model.openAdjacentDay(1)
        await settle()
        expect(model.selectedNote?.title == today, "Next Day comes back to today")
        expect(model.notes.count == 3, "moving through days makes no notes")

        model.shiftJournalMonth(-1)
        model.shiftJournalMonth(13)
        expect(
            model.journalMonth == String(Capture.dayTitle(Date().addingTimeInterval(366 * 86_400)).prefix(7))
                || model.journalMonth > String(today.prefix(7)), "month stepping wraps years: \(model.journalMonth)")
        model.openToday()
        await settle()
        expect(model.journalMonth == String(today.prefix(7)), "Today brings the calendar back to this month")
        model.selectSidebar(.all)
        await settle()
    }

    /// A library of its own: the first-run prompt, the template and discarding an untouched day.
    static func dailyCarryover() async {
        step("carryover: first-run prompt, template, untouched day")
        let suite = "app.shuin.daily-check"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: AppModel.welcomeShownKey)
        defaults.set(CaptureSettings.Shortcut.off.rawValue, forKey: "captureShortcut")
        let yesterday = Capture.dayTitle(Date().addingTimeInterval(-86_400))
        guard let store = try? NoteStore.inMemory(),
            let old = try? store.createNote(body: "# \(yesterday)\n- [ ] Renew domain\n- [x] Backup\n#daily"),
            let other = try? store.createNote(body: "# Other\nplain")
        else { return expect(false, "an in-memory library opens") }
        let model = AppModel(store: store, credentials: MemoryCredentialStore(), defaults: defaults)

        model.carryOverIfNeeded()
        expect(
            model.carryoverPrompt == 1,
            "the first automatic run asks first: \(String(describing: model.carryoverPrompt))")
        model.answerCarryoverPrompt(bringIn: false)
        model.carryOverIfNeeded()
        expect(model.carryoverPrompt == nil, "Not Now is not asked again this session")
        expect(model.note(old.id)?.body.contains("- [ ] Renew domain") == true, "and moves nothing")

        model.dailyTemplate = "## Plan\n{{carryover}}\n\n## Log"
        expect(defaults.string(forKey: AppModel.dailyTemplateKey) == model.dailyTemplate, "the template persists")
        model.openToday()
        await settle()
        let today = model.selectedNote
        expect(
            today?.body
                == "# \(Capture.dayTitle(Date()))\n## Plan\n## Carried over\n- [ ] Renew domain\n\n## Log\n\n#daily",
            "opening Today carries over into the template: \(today?.body ?? "none")")
        expect(model.note(old.id)?.body.contains("- [>] Renew domain") == true, "the old line is marked migrated")
        expect(defaults.bool(forKey: AppModel.carryoverAskedKey), "opening Today answers the prompt for good")
        model.selectedNoteID = other.id
        expect(model.note(today?.id ?? "") != nil, "a day with carried tasks is kept when left")

        guard let empty = try? NoteStore.inMemory() else { return }
        let fresh = AppModel(store: empty, credentials: MemoryCredentialStore(), defaults: defaults)
        fresh.dailyTemplate = "## Plan"
        fresh.openToday()
        await settle()
        let made = fresh.selectedNoteID
        expect(
            fresh.note(made ?? "")?.body.hasSuffix("## Plan\n\n#daily") == true, "a new day starts from the template")
        fresh.newNote()
        await settle()
        expect(fresh.note(made ?? "") == nil, "a day left as its template is discarded")
        fresh.dailyTemplate = ""

        let styled = MarkdownStyler.style(paragraph: "- [>] moved on", fence: .none, table: nil)
        let key = NSAttributedString.Key("shuin.migratedBox")
        expect(styled.attribute(key, at: 2, effectiveRange: nil) as? Bool == true, "[>] is drawn as a migrated box")
        expect(
            (styled.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? NSColor) == NSColor.clear,
            "its brackets are hidden")
    }
}
