import AppKit
import ServiceManagement

/// The duck in the menu bar. The menu is built each time it opens, so it always shows the current state.
final class StatusMenu: NSObject, NSMenuDelegate {
    private final class Command {
        let run: () -> Void
        init(run: @escaping () -> Void) { self.run = run }
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private unowned let app: App

    /// Whether macOS draws the menu bar for a dark wallpaper. Otherwise a light fade lies behind it.
    var isMenuBarDark: Bool { item.button?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) != .aqua }

    init(app: App) {
        self.app = app
        super.init()
        item.button?.image = Self.icon()
        item.button?.setAccessibilityLabel("Pond")
        item.menu = NSMenu()
        item.menu?.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let app = app
        menu.items = [
            command("Feed the ducks") { app.feedDucks() },
            submenu("Ducks", (1...DuckKind.flock.count).map { count in
                command("\(count)", checked: app.duckCount == count) { app.setDuckCount(count) }
            }),
            .separator(),
            .sectionHeader(title: "Battery saver"),
        ]
        menu.items += Settings.Saver.allCases.map { saver in
            command(saver.rawValue, checked: app.settings.saver == saver) { app.setSaver(saver) }
        }
        menu.items += [
            .separator(),
            submenu("Show", Settings.Info.allCases.map { info in
                command(info.rawValue, checked: app.settings.shows(info)) { app.toggle(info) }
            }),
            command(app.settings.town.map { "Town: \($0.label)" } ?? "Set town") { app.askForTown() },
        ]
        if app.settings.shows(.meeting), app.meetings.access != .fullAccess {
            menu.addItem(command("Allow calendar access") { [meetings = app.meetings] in
                if meetings.access == .notDetermined { return meetings.requestAccess() }
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
            })
        }
        menu.items += [
            .separator(),
            command("Pause", checked: app.isPaused) { app.togglePause() },
            command("Start at login", checked: SMAppService.mainApp.status == .enabled) { app.toggleLogin() },
            command("Weather data by Open-Meteo.com") { NSWorkspace.shared.open(URL(string: "https://open-meteo.com/")!) },
            .separator(),
            command("Quit Pond") { NSApp.terminate(nil) },
        ]
    }

    private func command(_ title: String, checked: Bool = false, run: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(chosen), keyEquivalent: "")
        item.target = self
        item.representedObject = Command(run: run)
        item.state = checked ? .on : .off
        return item
    }

    @objc private func chosen(_ item: NSMenuItem) { (item.representedObject as? Command)?.run() }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu()
        menu.items = items
        parent.submenu = menu
        return parent
    }

    private static func icon() -> NSImage {
        var canvas = Canvas(width: 16, height: 16)
        let ink = rgb(0), colors: [Character: Pixel] = ["h": ink, "n": ink, "o": ink, "w": ink, "b": ink]
        canvas.sprite(DuckKind.mallard.body, x: 0, y: 8, colors: colors)
        canvas.sprite(DuckKind.mallard.head, x: 9, y: 3, colors: colors)
        let image = canvas.image().map { NSImage(cgImage: $0, size: NSSize(width: 16, height: 16)) } ?? NSImage()
        image.isTemplate = true
        return image
    }
}
