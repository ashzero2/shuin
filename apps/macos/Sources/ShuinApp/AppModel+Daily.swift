import Foundation
import ShuinCore
import ShuinStore

/// Today and the journal (ADR-011): carryover runs on open, on activation and at midnight.
extension AppModel {
    static let carryoverAskedKey = "carryoverAsked"

    var today: String { Capture.dayTitle(Date()) }

    /// The journal's days that have a daily note, from the listed notes (the Today view lists only those).
    var journalDays: [String: (id: String, counts: Daily.Counts)] {
        guard sidebar == .today else { return [:] }
        var days: [String: (id: String, counts: Daily.Counts)] = [:]
        for note in notes where days[note.title] == nil {
            if let day = Daily.day(of: note.body) { days[day] = (note.id, Daily.counts(in: note.body)) }
        }
        return days
    }

    func openToday() {
        defaults.set(true, forKey: Self.carryoverAskedKey)
        carryoverPrompt = nil
        guard let result = try? store.openToday(template: dailyTemplate), let note = result.note else { return }
        if result.created || result.moved > 0 { sync.noteChanged() }
        // A day that is only its template is thrown away if left alone, like a new note (ADR-010).
        if result.created && result.moved == 0 { untouchedNote = (note.id, note.body) }
        journalMonth = String(note.title.prefix(7))
        show(.today, selecting: note.id)
        focusRequest = note.id
    }

    /// Opens the daily note of `day`; today is made if missing, other days only open when they exist.
    func openDay(_ day: String) {
        if day == today { return openToday() }
        guard let id = journalDays[day]?.id else { return }
        journalMonth = String(day.prefix(7))
        selectedNoteID = id
    }

    /// The nearest day with a note before (-1) or after (+1) the open one, today counting as one.
    func openAdjacentDay(_ offset: Int) {
        guard sidebar == .today else { return openToday() }
        var days = Set(journalDays.keys)
        days.insert(today)
        let sorted = days.sorted()
        let current = selectedNote.flatMap { Daily.day(of: $0.body) } ?? today
        let candidates =
            offset < 0 ? sorted.filter { $0 < current }.suffix(1) : sorted.filter { $0 > current }.prefix(1)
        if let day = candidates.first { openDay(day) }
    }

    func shiftJournalMonth(_ offset: Int) {
        let parts = journalMonth.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return }
        let index = parts[0] * 12 + (parts[1] - 1) + offset
        journalMonth = String(format: "%04d-%02d", index / 12, index % 12 + 1)
    }

    /// Carries open tasks into today when there are any; asks once before the first automatic run.
    func carryOverIfNeeded() {
        guard !carryoverDeferred, carryoverPrompt == nil else { return }
        guard defaults.bool(forKey: Self.carryoverAskedKey) else {
            let pending = (try? store.pendingCarryover()) ?? 0
            if pending > 0 { carryoverPrompt = pending } else { defaults.set(true, forKey: Self.carryoverAskedKey) }
            return
        }
        guard let result = try? store.openToday(template: dailyTemplate, create: false), result.moved > 0 else {
            return
        }
        sync.noteChanged()
    }

    func answerCarryoverPrompt(bringIn: Bool) {
        carryoverPrompt = nil
        if bringIn { openToday() } else { carryoverDeferred = true }
    }

    /// Runs carryover now and again after each local midnight.
    func watchDays() {
        dayWatcher?.cancel()
        carryOverIfNeeded()
        dayWatcher = Task { [weak self] in
            while !Task.isCancelled {
                let calendar = Calendar.current
                let midnight = calendar.startOfDay(for: Date().addingTimeInterval(86_400))
                try? await Task.sleep(for: .seconds(max(1, midnight.timeIntervalSinceNow + 1)))
                guard !Task.isCancelled, let self else { return }
                self.journalMonth = String(self.today.prefix(7))
                self.restartObservers()
                self.carryOverIfNeeded()
            }
        }
    }
}
