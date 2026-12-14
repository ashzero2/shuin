import Foundation
import ShuinCore
import ShuinStore

extension AppModel {
    static let welcomeShownKey = "welcomeShown"

    var cameFromSeal: Bool { defaults.bool(forKey: SealMigration.cameFromSealKey) }

    func finishWelcome(settingUpSync: Bool) {
        defaults.set(true, forKey: Self.welcomeShownKey)
        showingWelcome = false
        guard settingUpSync else { return addWelcomeNotes() }
        // A sheet presented while the welcome sheet is still closing is dropped, so wait for it.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            sync.presentSignIn()
        }
    }

    /// Only an empty library that is not syncing gets them; a second device would otherwise upload duplicates.
    func addWelcomeNotes() {
        guard sync.credentials == nil, (try? store.hasNotes()) == false else { return }
        let now = Date()
        let notes = WelcomeNotes.bodies.enumerated().map { index, body in
            let at = now.addingTimeInterval(-Double(index))
            return Note(body: body, pinned: index == 0, createdAt: at, updatedAt: at)
        }
        guard (try? store.insert(notes)) != nil else { return }
        selectSidebar(.all)
        pendingSelectionID = notes.first?.id
        sync.noteChanged()
    }
}
