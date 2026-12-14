import AppKit

extension Drive {
    /// A new note inside a tag, then the capture panel in both appearances and with a tag field.
    static func capture(_ model: AppModel) async {
        let saved = model.appearance
        func capture(_ name: String, _ target: NSWindow?) {
            guard let target else { return }
            shot += 1
            AppRuntime.captureWindow(target, to: "\(dir)/\(String(format: "%02d", shot))-\(name).png")
        }
        await pause(1.5)  // the window fades in at launch
        model.selectSidebar(.tag("work"))
        await pause(0.6)
        model.newNote()
        await pause(1.0)
        capture("capture-new-note-in-tag", window)

        let panel = AppRuntime.capture
        let text = "Call the plumber about the #home boiler\n- [ ] get two quotes\n- [ ] ask about **Friday**"
        for (appearance, destination) in [(Appearance.light, CaptureSettings.Destination.inbox), (.dark, .note)] {
            model.appearance = appearance
            panel.show(text)
            panel.destination = destination
            if destination == .note { panel.tag = "home/repairs" }
            await pause(1.0)
            capture("capture-panel-\(appearance.rawValue)", NSApp.windows.first { $0 is CapturePanel })
            panel.close()
            panel.draft = ""
            panel.editor.load("")
        }
        panel.show()
        await pause(0.8)
        capture("capture-panel-empty", NSApp.windows.first { $0 is CapturePanel })
        panel.close()
        model.appearance = saved
    }
}
