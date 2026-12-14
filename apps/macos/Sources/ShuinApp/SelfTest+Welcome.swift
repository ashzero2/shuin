import Foundation
import ShuinStore

extension SelfTest {
    static func welcome(_ main: AppModel) async {
        step("welcome")
        expect(!main.showingWelcome, "demo runs skip the welcome unless asked")

        let suite = "app.shuin.welcome-check"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        func fresh(_ notes: [Note] = []) -> (AppModel, NoteStore)? {
            defaults.removePersistentDomain(forName: suite)
            guard let store = try? NoteStore.inMemory(), (try? store.insert(notes)) != nil else { return nil }
            return (AppModel(store: store, credentials: MemoryCredentialStore(), defaults: defaults), store)
        }
        func counts(_ store: NoteStore) -> SidebarCounts { (try? store.counts()) ?? SidebarCounts() }

        guard let (model, store) = fresh() else { return expect(false, "an in-memory library opens") }
        expect(model.showingWelcome, "a new Mac shows the welcome")
        model.finishWelcome(settingUpSync: false)
        expect(
            !model.showingWelcome && defaults.bool(forKey: AppModel.welcomeShownKey), "Start Writing closes it for good"
        )
        expect(
            counts(store).all == 3 && counts(store).pinned == 1, "an empty library gets three welcome notes, one pinned"
        )
        expect(
            await eventually { model.selectedNote?.title == "Welcome to Shuin" }, "the pinned welcome note opens")
        let again = AppModel(store: store, credentials: MemoryCredentialStore(), defaults: defaults)
        expect(!again.showingWelcome, "the welcome shows once per Mac")
        again.showingWelcome = true
        again.finishWelcome(settingUpSync: false)
        expect(counts(store).all == 3, "reopening it from the Help menu adds no second set")

        guard let (upgraded, kept) = fresh([Note(body: "# Mine\nkeep me")]) else { return }
        expect(upgraded.showingWelcome, "a library that already has notes sees the welcome too")
        upgraded.finishWelcome(settingUpSync: false)
        expect(counts(kept).all == 1, "but gets no welcome notes")

        guard let (syncing, empty) = fresh() else { return }
        syncing.finishWelcome(settingUpSync: true)
        expect(counts(empty).all == 0, "Set Up Sync adds no notes, so a second device uploads no duplicates")
        expect(await eventually { syncing.sync.showingSignIn }, "Set Up Sync opens sign-in")
        syncing.sync.cancelSignIn()

        defaults.removePersistentDomain(forName: suite)
        SealMigration.carryOver(
            oldDefaults: nil, into: defaults, oldCredentials: MemoryCredentialStore(), into: MemoryCredentialStore())
        expect(!defaults.bool(forKey: SealMigration.cameFromSealKey), "a new install is not told Seal is now Shuin")
        defaults.removePersistentDomain(forName: suite)
        SealMigration.carryOver(
            oldDefaults: ["theme": "paper"], into: defaults, oldCredentials: MemoryCredentialStore(),
            into: MemoryCredentialStore())
        expect(defaults.bool(forKey: SealMigration.cameFromSealKey), "a carried-over Seal install is remembered")
    }
}
