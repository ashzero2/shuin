import AppKit
import ShuinCore
import ShuinEditor
import ShuinStore
import SwiftUI

/// The capture panel, its global shortcut and the menu bar item. Saving goes through `AppModel.capture`.
@MainActor
@Observable
final class QuickCapture {
    var draft = ""
    var destination = CaptureSettings.Destination.inbox
    var tag = ""
    private(set) var shortcutTaken = false
    private(set) var lastSaved: String?

    @ObservationIgnored let model: AppModel
    @ObservationIgnored let editor = EditorController()
    @ObservationIgnored private var panel: CapturePanel?
    @ObservationIgnored private var statusItem: NSStatusItem?
    @ObservationIgnored private lazy var hotKey = GlobalHotKey { [weak self] in self?.toggle() }

    init(model: AppModel) {
        self.model = model
        editor.onTextChange = { [weak self] text in self?.draft = text }
        model.onCaptureSettingsChange = { [weak self] in self?.applySettings() }
        applySettings()
    }

    var settings: CaptureSettings {
        var s = model.captureSettings
        s.destination = destination
        s.tag = tag
        return s
    }

    var isShown: Bool { panel?.isVisible ?? false }

    func applySettings() {
        let s = model.captureSettings
        if let key = s.shortcut.key {
            shortcutTaken = !hotKey.register(code: key.code, modifiers: key.modifiers)
        } else {
            hotKey.unregister()
            shortcutTaken = false
        }
        if s.showsMenuBarItem, statusItem == nil {
            statusItem = makeStatusItem()
        } else if !s.showsMenuBarItem, let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
        statusItem?.menu = statusMenu()
    }

    func toggle() { isShown ? close() : show() }

    /// `text` is added to whatever is already drafted; an unsaved draft survives closing the panel.
    func show(_ text: String? = nil) {
        if let text, let cleaned = Capture.cleaned(text) {
            draft = draft.isEmpty ? cleaned : draft + "\n\n" + cleaned
        }
        if !isShown {
            destination = model.captureSettings.destination
            tag = model.captureSettings.tag
        }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        var compact = model.editorSettings
        compact.size = min(compact.size, 14)  // the title line is about twice this; the panel is small
        editor.apply(settings: compact)
        editor.apply(theme: model.theme, accent: model.customAccent)
        if editor.textView.string != draft { editor.load(draft) }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            let size = panel.frame.size
            panel.setFrameOrigin(
                NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - visible.height * 0.28 - size.height))
        }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(editor.textView)
        editor.textView.setSelectedRange(NSRange(location: (draft as NSString).length, length: 0))
    }

    func save() {
        guard model.capture(draft, to: settings.target()) != nil else { return close() }
        lastSaved = settings.describe()
        draft = ""
        editor.load("")
        close()
    }

    func close() { panel?.orderOut(nil) }

    // MARK: URLs and Services

    /// `shuin://capture?text=…&to=inbox|daily|note&tag=…` saves at once (for Shortcuts); without text it
    /// opens the panel. `shuin://new` opens a new note. Returns whether the URL was understood.
    @discardableResult
    func open(_ url: URL) -> Bool {
        guard url.scheme == "shuin", let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }
        func value(_ name: String) -> String? { parts.queryItems?.first { $0.name == name }?.value }
        switch url.host {
        case "new":
            showMainWindow()
            model.newNote()
            return true
        case "capture":
            var s = model.captureSettings
            if let to = value("to").flatMap(CaptureSettings.Destination.init(rawValue:)) { s.destination = to }
            if let tag = value("tag") { s.tag = tag }
            guard let text = value("text"), Capture.cleaned(text) != nil else {
                show()
                destination = s.destination
                tag = s.tag
                return true
            }
            model.capture(text, to: s.target())
            return true
        default:
            return false
        }
    }

    // MARK: Building

    private func makePanel() -> CapturePanel {
        let panel = CapturePanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 250),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered,
            defer: false)
        panel.title = "Quick Capture"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(button)?.isHidden = true
        }
        panel.onSave = { [weak self] in self?.save() }
        let root = Themed { QuickCaptureView() }.environment(model).environment(self)
        panel.contentView = NSHostingView(rootView: root)
        panel.setContentSize(NSSize(width: 560, height: 250))
        return panel
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.and.pencil", accessibilityDescription: "Shuin")
        return item
    }

    private func statusMenu() -> NSMenu {
        let menu = NSMenu()
        let capture = MenuAction("Quick Capture…") { [weak self] in self?.show() }
        if let (key, mask) = menuShortcut(model.captureSettings.shortcut) {
            capture.keyEquivalent = key
            capture.keyEquivalentModifierMask = mask
        }
        menu.addItem(capture)
        menu.addItem(MenuAction("New Note") { [weak self] in _ = self?.open(URL(string: "shuin://new")!) })
        menu.addItem(.separator())
        menu.addItem(MenuAction("Open Shuin") { [weak self] in self?.showMainWindow() })
        menu.addItem(MenuAction("Quit Shuin") { NSApp.terminate(nil) })
        return menu
    }

    private func menuShortcut(_ s: CaptureSettings.Shortcut) -> (String, NSEvent.ModifierFlags)? {
        switch s {
        case .controlOptionN: ("n", [.control, .option])
        case .controlOptionSpace: (" ", [.control, .option])
        case .optionCommandN: ("n", [.option, .command])
        case .off: nil
        }
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        AppRuntime.showMainWindow()
    }
}

/// Takes keys without activating Shuin, so the app you were in stays in front once you save.
final class CapturePanel: NSPanel {
    var onSave: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.keyCode == 36 || event.keyCode == 76 {  // Return, keypad Enter
            onSave?()
            return true
        }
        if flags == .command, event.charactersIgnoringModifiers == "w" {
            orderOut(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// An NSMenuItem that runs a closure.
final class MenuAction: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { run() }
}

/// Receives "Capture to Shuin" from the Services menu of any app.
final class CaptureService: NSObject {
    @objc func captureText(
        _ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        guard let text = pasteboard.string(forType: .string) else { return }
        MainActor.assumeIsolated { AppRuntime.capture.show(text) }
    }
}
