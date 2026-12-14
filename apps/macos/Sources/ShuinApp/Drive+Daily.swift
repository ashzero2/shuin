import AppKit
import ShuinCore

extension Drive {
    /// Today, yesterday (with migrated tasks) and the template setting, light and dark.
    static func daily(_ model: AppModel) async {
        func capture(_ name: String) {
            shot += 1
            AppRuntime.captureWindow(window, to: "\(dir)/\(String(format: "%02d", shot))-\(name).png")
        }
        let saved = model.appearance
        for appearance in [Appearance.light, .dark] {
            model.appearance = appearance
            model.openToday()
            await pause(1.0)
            window.makeFirstResponder(nil)
            await pause(0.4)
            capture("daily-today-\(appearance.rawValue)")
            model.openAdjacentDay(-1)
            await pause(0.8)
            capture("daily-yesterday-\(appearance.rawValue)")
        }
        model.appearance = saved
        model.selectSidebar(.all)
        await pause(0.4)
    }
}
