import ShuinCore
import ShuinStore
import SwiftUI

/// The Today view's list column (ADR-011): a month calendar over the daily notes, newest day first.
struct JournalView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let days = model.journalDays
        VStack(spacing: 0) {
            JournalCalendar(days: days)
            Rectangle().fill(Color.hairline).frame(height: 1)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.notes) { note in
                            JournalRow(note: note, counts: days[note.title]?.counts ?? Daily.counts(in: note.body))
                                .id(note.id)
                        }
                    }
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.s)
                }
                .onChange(of: model.selectedNoteID) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
        .accessibilityLabel("Journal")
    }
}

struct JournalCalendar: View {
    @Environment(\.shuinColors) private var palette
    @Environment(AppModel.self) private var model
    let days: [String: (id: String, counts: Daily.Counts)]

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        let month = monthStart
        VStack(spacing: Space.xs) {
            HStack(spacing: 2) {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                stepButton("chevron.left", help: "Previous Month") { model.shiftJournalMonth(-1) }
                Button("Today") { model.openToday() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .help("Today (⌘T)")
                stepButton("chevron.right", help: "Next Month") { model.shiftJournalMonth(1) }
            }
            .padding(.horizontal, Space.xs)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                }
                ForEach(gridDays(from: month), id: \.self) { date in
                    cell(date, inMonth: calendar.isDate(date, equalTo: month, toGranularity: .month))
                }
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.top, Space.xs)
        .padding(.bottom, Space.s)
    }

    private func cell(_ date: Date, inMonth: Bool) -> some View {
        let day = Capture.dayTitle(date)
        let entry = days[day]
        let isToday = day == model.today
        let selected = entry != nil && entry?.id == model.selectedNoteID
        return VStack(spacing: 2) {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 12, weight: isToday ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(
                    selected
                        ? AnyShapeStyle(palette.list)
                        : isToday
                            ? AnyShapeStyle(palette.accent)
                            : day > model.today ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
            HStack(spacing: 3) {
                if let entry {
                    Circle().fill(selected ? palette.list.opacity(0.8) : Color.secondary.opacity(0.5))
                    if entry.counts.migrated > 0 { Circle().fill(selected ? palette.list : palette.accent) }
                }
            }
            .frame(height: 4)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 32)
        .background(selected ? Color.primary : .clear, in: RoundedRectangle(cornerRadius: 7))
        .opacity(inMonth ? 1 : 0.35)
        .contentShape(Rectangle())
        .onTapGesture { model.openDay(day) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(date, entry: entry, isToday: isToday))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func stepButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                .frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private var monthStart: Date {
        let parts = model.journalMonth.split(separator: "-").compactMap { Int($0) }
        let components = DateComponents(year: parts.first, month: parts.count > 1 ? parts[1] : 1, day: 1)
        return calendar.date(from: components) ?? calendar.startOfDay(for: Date())
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// Six weeks from the start of the week holding the 1st, so the grid never changes height.
    private func gridDays(from month: Date) -> [Date] {
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        guard let start = calendar.date(byAdding: .day, value: -lead, to: month) else { return [] }
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func accessibilityLabel(_ date: Date, entry: (id: String, counts: Daily.Counts)?, isToday: Bool) -> String {
        var parts = [date.formatted(date: .complete, time: .omitted)]
        if isToday { parts.append("today") }
        if let entry { parts.append(JournalRow.summary(entry.counts)) }
        return parts.joined(separator: ", ")
    }
}

struct JournalRow: View {
    @Environment(\.shuinColors) private var palette
    @Environment(AppModel.self) private var model
    let note: Note
    let counts: Daily.Counts

    var body: some View {
        let selected = note.id == model.selectedNoteID
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(Self.dayName(note.title, today: model.today))
                    .font(.system(size: TypeScale.noteTitle, weight: .semibold))
                Spacer()
                Text(Self.shortDate(note.title)).font(.system(size: TypeScale.noteDate)).foregroundStyle(.tertiary)
            }
            summary.font(.system(size: TypeScale.noteDate))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.m)
        .padding(.vertical, 10)
        .background(selected ? Color.selectionFill : .clear, in: RoundedRectangle(cornerRadius: Radius.card))
        .contentShape(Rectangle())
        .onTapGesture { model.selectedNoteID = note.id }
        .contextMenu { NoteContextMenu(note: note) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.dayName(note.title, today: model.today)). \(Self.summary(counts))")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var summary: Text {
        var parts: [Text] = []
        if counts.done > 0 { parts.append(Text("\(counts.done) done").foregroundColor(.secondary)) }
        if counts.open > 0 { parts.append(Text("\(counts.open) open").foregroundColor(.secondary)) }
        if counts.migrated > 0 { parts.append(Text("\(counts.migrated) slipped").foregroundColor(palette.accent)) }
        guard var text = parts.first else { return Text("No tasks").foregroundColor(.secondary) }
        for part in parts.dropFirst() { text = Text("\(text)\(Text(" · ").foregroundColor(.secondary))\(part)") }
        return text
    }

    static func summary(_ c: Daily.Counts) -> String {
        var parts: [String] = []
        if c.done > 0 { parts.append("\(c.done) done") }
        if c.open > 0 { parts.append("\(c.open) open") }
        if c.migrated > 0 { parts.append("\(c.migrated) slipped") }
        return parts.isEmpty ? "No tasks" : parts.joined(separator: ", ")
    }

    static func date(_ day: String) -> Date? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// "Today", "Yesterday", or "Fri 11 Dec".
    static func dayName(_ day: String, today: String) -> String {
        guard let date = date(day) else { return day }
        if day == today { return "Today" }
        if let t = Self.date(today), Calendar.current.date(byAdding: .day, value: -1, to: t) == date {
            return "Yesterday"
        }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    static func shortDate(_ day: String) -> String {
        guard let date = date(day) else { return "" }
        return date.formatted(.dateTime.day().month(.twoDigits))
    }
}
