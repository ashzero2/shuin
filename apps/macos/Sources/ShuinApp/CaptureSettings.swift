import AppKit
import Carbon.HIToolbox
import ShuinCore
import ShuinStore

/// Quick capture, per Mac: where captured text goes, the global shortcut, and the menu bar item.
struct CaptureSettings: Equatable {
    enum Destination: String, CaseIterable, Identifiable {
        case inbox, daily, note

        var id: String { rawValue }
        var label: String {
            switch self {
            case .inbox: "Inbox"
            case .daily: "Daily note"
            case .note: "New note"
            }
        }
    }

    enum Shortcut: String, CaseIterable, Identifiable {
        case controlOptionN, controlOptionSpace, optionCommandN, off

        var id: String { rawValue }
        var label: String {
            switch self {
            case .controlOptionN: "⌃⌥N"
            case .controlOptionSpace: "⌃⌥Space"
            case .optionCommandN: "⌥⌘N"
            case .off: "Off"
            }
        }
        /// Carbon key code and modifiers, for RegisterEventHotKey.
        var key: (code: UInt32, modifiers: UInt32)? {
            switch self {
            case .controlOptionN: (UInt32(kVK_ANSI_N), UInt32(controlKey | optionKey))
            case .controlOptionSpace: (UInt32(kVK_Space), UInt32(controlKey | optionKey))
            case .optionCommandN: (UInt32(kVK_ANSI_N), UInt32(optionKey | cmdKey))
            case .off: nil
            }
        }
    }

    var destination = Destination.inbox
    /// For `.note`; empty or invalid means untagged.
    var tag = ""
    var shortcut = Shortcut.controlOptionN
    var showsMenuBarItem = false

    func target(_ destination: Destination? = nil) -> CaptureDestination {
        switch destination ?? self.destination {
        case .inbox: .inbox
        case .daily: .daily
        case .note: .note(tag: TagEdit.normalizedName(tag))
        }
    }

    /// "Inbox", "Daily note", "New note in #work".
    func describe(_ destination: Destination? = nil) -> String {
        let d = destination ?? self.destination
        if d == .note, let tag = TagEdit.normalizedName(tag) { return "New note in " + TagEdit.writtenForm(tag) }
        return d.label
    }

    private enum Keys {
        static let destination = "captureDestination", tag = "captureTag"
        static let shortcut = "captureShortcut", menuBar = "captureMenuBarItem"
    }

    static func saved(_ d: UserDefaults) -> CaptureSettings {
        var s = CaptureSettings()
        s.destination = d.string(forKey: Keys.destination).flatMap(Destination.init(rawValue:)) ?? s.destination
        s.tag = d.string(forKey: Keys.tag) ?? ""
        s.shortcut = d.string(forKey: Keys.shortcut).flatMap(Shortcut.init(rawValue:)) ?? s.shortcut
        s.showsMenuBarItem = d.bool(forKey: Keys.menuBar)
        return s
    }

    func save(_ d: UserDefaults) {
        d.set(destination.rawValue, forKey: Keys.destination)
        d.set(tag, forKey: Keys.tag)
        d.set(shortcut.rawValue, forKey: Keys.shortcut)
        d.set(showsMenuBarItem, forKey: Keys.menuBar)
    }
}
