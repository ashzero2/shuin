import AppKit
import ShuinCore
import ShuinStore

extension Drive {
    /// The welcome sheet in both appearances and as an upgrader sees it, then each welcome note.
    static func welcome(_ model: AppModel) async {
        let saved = model.appearance
        func capture(_ name: String, _ target: NSWindow?) {
            guard let target else { return }
            shot += 1
            AppRuntime.captureWindow(target, to: "\(dir)/\(String(format: "%02d", shot))-\(name).png")
        }
        func showSheet(_ name: String) async {
            model.showingWelcome = true
            await pause(1.2)
            capture(name, window.attachedSheet)
            model.showingWelcome = false
            await pause(0.8)
        }
        for appearance in [Appearance.light, .dark] {
            model.appearance = appearance
            await showSheet("welcome-\(appearance.rawValue)")
        }
        model.appearance = .light
        model.defaults.set(true, forKey: SealMigration.cameFromSealKey)
        await showSheet("welcome-from-seal")
        model.defaults.removeObject(forKey: SealMigration.cameFromSealKey)

        let now = Date()
        let notes = WelcomeNotes.bodies.enumerated().map { index, body in
            Note(body: body, pinned: index == 0, createdAt: now, updatedAt: now.addingTimeInterval(-Double(index)))
        }
        try? model.store.insert(notes)
        model.selectSidebar(.all)
        for (index, note) in notes.enumerated() {
            await pause(0.6)
            model.selectedNoteID = note.id
            await pause(0.8)
            capture("welcome-note-\(index + 1)", window)
        }
        model.appearance = saved
    }
}
