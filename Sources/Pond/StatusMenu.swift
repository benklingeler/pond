import AppKit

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
            command("Kick the ball") { app.kickBall() },
            .separator(),
            command("Battery saver", checked: app.settings.isSaving) { app.settings.isSaving.toggle() },
            command("Pause", checked: app.isPaused) { app.togglePause() },
            .separator(),
            command("Settings…", key: ",") { app.showSettings() },
            command("Quit Pond", key: "q") { NSApp.terminate(nil) },
        ]
    }

    private func command(_ title: String, checked: Bool = false, key: String = "", run: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(chosen), keyEquivalent: key)
        item.target = self
        item.representedObject = Command(run: run)
        item.state = checked ? .on : .off
        return item
    }

    @objc private func chosen(_ item: NSMenuItem) { (item.representedObject as? Command)?.run() }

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
