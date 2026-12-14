import AppKit
import ShuinCore
import ShuinEditor
import SwiftUI

// MARK: - Appearance
struct AppearanceSettings: View {
    @Environment(AppModel.self) private var model
    @Binding var tab: SettingsTab

    var body: some View {
        @Bindable var model = model
        SettingsPane {
            SettingsSection("Appearance") {
                SettingsThemePicker(appearance: $model.appearance, theme: model.theme)
            }
            SettingsFooter("System follows your Mac.")

            SettingsSection("Theme") {
                SettingsThemeGrid(selection: $model.themeID)
                SettingsRow(
                    title: "Accent colour",
                    detail: model.customAccent == nil ? "The theme's own." : "Yours, in every theme.",
                    showsDivider: false
                ) {
                    HStack(spacing: Space.s) {
                        if model.customAccent != nil {
                            SettingsButton("Use Theme's") { model.customAccent = nil }
                        }
                        ColorPicker(
                            "Accent colour",
                            selection: Binding(
                                get: { Color(nsColor: AppTheme.surfaces.accent) },
                                set: { model.setCustomAccent(NSColor($0)) }),
                            supportsOpacity: false
                        )
                        .labelsHidden()
                    }
                }
            }
            SettingsFooter("Themes and accent are set per device, not synced.")

            SettingsSection("Reading") {
                SettingsRow(
                    title: "Editor type",
                    detail: "\(model.editorSettings.font.displayName) · \(Int(model.editorSettings.size)) pt",
                    showsDivider: false
                ) {
                    SettingsButton("Change…") { tab = .editor }
                        .accessibilityHint("Opens Editor settings")
                }
            }
            SettingsFooter("Typography is set per device, not synced.")

            SettingsSection("Preview") {
                SettingsWell { SettingsWindowPreview() }
            }
        }
    }
}

// MARK: - Editor

struct EditorSettingsPane: View {
    @Environment(AppModel.self) private var model

    /// Hidden system families start with a dot (".SF NS"); skip them.
    private static let families: [String] = NSFontManager.shared.availableFontFamilies
        .filter { !$0.hasPrefix(".") }
        .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

    private func binding<T>(_ keyPath: WritableKeyPath<EditorSettings, T>) -> Binding<T> {
        Binding(
            get: { model.editorSettings[keyPath: keyPath] },
            set: { model.editorSettings[keyPath: keyPath] = $0 })
    }

    private func setSize(_ size: CGFloat) {
        model.editorSettings.size = min(28, max(12, size))
    }

    var body: some View {
        SettingsPane {
            SettingsSection("Typography") {
                SettingsRow(title: "Font") {
                    Picker("Font", selection: binding(\.font)) {
                        Text("Source Sans 3").tag(EditorFont.sourceSans)
                        Text("System (SF Pro)").tag(EditorFont.system)
                        Text("New York").tag(EditorFont.serif)
                        Text("SF Mono").tag(EditorFont.monospaced)
                        Divider()
                        ForEach(Self.families, id: \.self) { name in
                            Text(name).tag(EditorFont.family(name))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 210)
                }

                SettingsRow(title: "Text size") {
                    HStack(spacing: 8) {
                        SettingsStepperButton(systemName: "minus", help: "Smaller text") {
                            setSize(model.editorSettings.size - 1)
                        }
                        Slider(
                            value: Binding(
                                get: { model.editorSettings.size },
                                set: { model.editorSettings.size = min(28, max(12, $0.rounded())) }),
                            in: 12...28
                        )
                        .tint(Color.primary)
                        .frame(width: 128)
                        SettingsStepperButton(systemName: "plus", help: "Larger text") {
                            setSize(model.editorSettings.size + 1)
                        }
                        Text("\(Int(model.editorSettings.size)) pt")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }

                SettingsRow(title: "Line spacing") {
                    SettingsSegmented(
                        options: LineSpacing.allCases.map { SettingsChoice(value: $0, label: $0.label) },
                        selection: binding(\.lineSpacing))
                }

                SettingsRow(title: "Line width", detail: "The column of text, not the window.", showsDivider: false) {
                    HStack(spacing: 7) {
                        Text("Narrow")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                        Slider(value: binding(\.lineWidth), in: 480...1200)
                            .tint(Color.primary)
                            .frame(width: 124)
                        Text("Wide")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            SettingsSection("Behaviour") {
                SettingsToggleRow(title: "Check spelling while typing", isOn: binding(\.checksSpelling))
                SettingsToggleRow(
                    title: "Smart quotes and dashes",
                    detail: "Can change Markdown links and code.",
                    isOn: binding(\.smartPunctuation))
                SettingsToggleRow(
                    title: "Show tag icons in notes",
                    detail: "Replaces the # in a tag with its icon from the sidebar.",
                    isOn: binding(\.showsTagIcons),
                    showsDivider: false)
            }

            HStack {
                Spacer()
                SettingsButton("Restore Defaults") {
                    model.editorSettings = EditorSettings()
                }
                .disabled(model.editorSettings == EditorSettings())
                .opacity(model.editorSettings == EditorSettings() ? 0.45 : 1)
            }

            SettingsSection("Preview") {
                SettingsWell {
                    SettingsTypeSpecimen(settings: model.editorSettings, theme: model.theme, accent: model.customAccent)
                }
                .frame(height: 166)
                .accessibilityHidden(true)
            }
            SettingsFooter("Drawn by the same editor you type in, at the current settings.")
        }
    }
}

struct CaptureSettingsSection: View {
    @Environment(AppModel.self) private var model

    private func binding<T>(_ keyPath: WritableKeyPath<CaptureSettings, T>) -> Binding<T> {
        Binding(
            get: { model.captureSettings[keyPath: keyPath] },
            set: { model.captureSettings[keyPath: keyPath] = $0 })
    }

    var body: some View {
        let s = model.captureSettings
        SettingsSection("Quick Capture") {
            SettingsRow(
                title: "Shortcut",
                detail: AppRuntime.capture.shortcutTaken
                    ? "Another app uses this shortcut. Pick a different one." : "Opens the capture panel from any app."
            ) {
                Picker("Shortcut", selection: binding(\.shortcut)) {
                    ForEach(CaptureSettings.Shortcut.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .frame(width: 210)
            }
            SettingsRow(title: "Save to") {
                SettingsSegmented(
                    options: CaptureSettings.Destination.allCases.map { SettingsChoice(value: $0, label: $0.label) },
                    selection: binding(\.destination))
            }
            if s.destination == .note {
                SettingsRow(
                    title: "Tag",
                    detail: !s.tag.isEmpty && TagEdit.normalizedName(s.tag) == nil
                        ? "Not a valid tag, so notes are saved untagged." : "Optional. Added below what you capture."
                ) {
                    TextField("", text: binding(\.tag), prompt: Text("e.g. ideas"))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 210)
                }
            }
            SettingsToggleRow(
                title: "Show in menu bar", detail: "Capture and new notes from the menu bar.",
                isOn: binding(\.showsMenuBarItem), showsDivider: false)
        }
        SettingsFooter(
            "Daily note adds to today's note tagged #daily. Shortcuts and scripts can capture with "
                + "shuin://capture?text=…, and any app's Services menu has Capture to Shuin.")
        DailyTemplateSection()
    }
}

struct DailyTemplateSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SettingsSection("Daily Note Template") {
            TextEditor(text: Binding(get: { model.dailyTemplate }, set: { model.dailyTemplate = $0 }))
                .font(.system(size: 12.5, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 120)
                .background(Color.fieldFill, in: RoundedRectangle(cornerRadius: Radius.field))
                .padding(.vertical, 10)
                .accessibilityLabel("Daily note template")
        }
        SettingsFooter(
            "Starts each day's note, below its date title. {{carryover}} is where open todos from earlier days "
                + "go (at the top without it); {{weekday}} and {{date}} are filled in. #daily is added for you.")
    }
}

// MARK: - Sync

struct SyncSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let sync = model.sync
        @Bindable var bindable = sync
        SettingsPane {
            if let account = sync.credentials {
                SettingsSection("Account") {
                    SettingsValueRow(
                        title: "Server", value: account.server.host ?? account.server.absoluteString)
                    SettingsValueRow(title: "Account", value: account.username)
                    SettingsValueRow(title: "Status", value: sync.statusText, showsDivider: false)
                }
                SettingsFooter("Notes stay on this Mac. Syncing copies them to the server you run.")

                SettingsSection("This Mac") {
                    SettingsToggleRow(
                        title: "Pause sync",
                        detail: "Edits stay here and sync when you resume.",
                        isOn: $bindable.isPaused)
                    SettingsRow(
                        title: "Sync now",
                        detail: "Fetch changes and send yours.",
                        showsDivider: false
                    ) {
                        SettingsButton("Sync Now") { sync.syncNow() }
                            .disabled(sync.isPaused || sync.phase == .syncing)
                            .opacity(sync.isPaused || sync.phase == .syncing ? 0.45 : 1)
                    }
                }

                SettingsSection("Session") {
                    SettingsRow(title: "Sign out", detail: "Your notes stay on this Mac.", showsDivider: false) {
                        SettingsButton("Sign Out…", destructive: true) { confirmSignOut(sync) }
                    }
                }
            } else {
                SettingsSection("Sync") {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(
                            "Shuin syncs with a server you run. Sign in to keep this Mac and your other devices in step."
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Spacer()
                            SettingsButton("Sign In…") {
                                AppRuntime.showMainWindow()
                                sync.presentSignIn()
                            }
                        }
                    }
                    .padding(.vertical, 10)
                }
                SettingsSection("What syncs") {
                    VStack(alignment: .leading, spacing: 10) {
                        syncPoint("Notes, tags and to-dos")
                        syncPoint("Edits made offline, when you reconnect")
                        syncPoint("Nothing else — no analytics, no account data")
                    }
                    .padding(.vertical, 8)
                }
                SettingsFooter("Your notes stay on this Mac until you sign in. Nothing leaves it without you.")
            }
        }
    }

    private func syncPoint(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
    }

    private func confirmSignOut(_ sync: SyncController) {
        let alert = NSAlert()
        alert.messageText = "Sign out of \(sync.credentials?.server.host ?? "this server")?"
        alert.informativeText =
            "Your notes stay on this Mac. Changes that haven't synced will upload when you sign back in."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Sign Out")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            Task { await sync.signOut() }
        }
    }
}

// MARK: - Data

struct DataSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SettingsPane {
            SettingsSection("Trash") {
                SettingsRow(title: "Empty Trash", showsDivider: false) {
                    SettingsSegmented(
                        options: TrashRetention.allCases.map { SettingsChoice(value: $0, label: $0.label) },
                        selection: $model.trashRetention)
                }
            }
            SettingsFooter("Notes in Trash are deleted for good, on every device you sync.")

            SettingsSection("Export") {
                SettingsRow(
                    title: "Export all notes",
                    detail: "One Markdown file per note.",
                    showsDivider: false
                ) {
                    SettingsButton("Export…", action: export)
                }
            }
            SettingsFooter(model.exportMessage ?? "A .zip of plain Markdown files, readable in any editor.")

            SettingsSection("Storage") {
                SettingsValueRow(
                    title: "Notes database",
                    value: "This Mac",
                    detail: "A local file in Application Support/Shuin, included in Time Machine backups.",
                    showsDivider: false)
            }
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Shuin Notes \(Date().formatted(.iso8601.year().month().day())).zip"
        panel.allowedContentTypes = [.zip]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let count = try model.exportNotes(to: url)
            model.exportMessage = count == 1 ? "Exported 1 note." : "Exported \(count) notes."
        } catch {
            model.exportMessage = "Couldn't export: \(error.localizedDescription)"
        }
    }
}

extension EditorFont {
    var displayName: String {
        switch self {
        case .sourceSans: "Source Sans 3"
        case .system: "System"
        case .serif: "New York"
        case .monospaced: "SF Mono"
        case .family(let name): name
        }
    }
}
