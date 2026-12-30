import AppKit

/// macOS tints the menu bar to match its own wallpaper, not the window of Pond above it. So while Pond runs, the system
/// wallpaper is a plain picture, light by day and dark at night. Quitting puts the earlier pictures back.
/// macOS lets an app do this only for the space that is showing, so it is repeated when the space changes.
/// macOS does not notice a new picture while a window covers it, see `App.clearMenuBar`.
enum SystemWallpaper {
    private static let store = UserDefaults.standard
    private static let key = "earlierWallpapers"
    private static let folder = URL.applicationSupportDirectory.appending(path: "Pond", directoryHint: .isDirectory)

    static func cover(_ screens: [NSScreen], isLight: Bool) {
        guard let picture = plainPicture(isLight ? Tones.daySky : Tones.nightSky) else { return }
        for screen in screens {
            let current = NSWorkspace.shared.desktopImageURL(for: screen)
            guard current?.standardizedFileURL != picture.standardizedFileURL else { continue }
            if let current, !isPlain(current) { remember(current, for: screen) }
            try? NSWorkspace.shared.setDesktopImageURL(picture, for: screen, options: [:])
        }
    }

    /// For screens without a pond. A picture that is not from Pond stays.
    static func uncover(_ screens: [NSScreen]) {
        restore(screens.filter { NSWorkspace.shared.desktopImageURL(for: $0).map(isPlain) ?? false })
    }

    static func restore(_ screens: [NSScreen] = NSScreen.screens) {
        let earlier = store.dictionary(forKey: key) as? [String: String] ?? [:]
        for screen in screens {
            guard let path = earlier[screen.localizedName], FileManager.default.fileExists(atPath: path) else { continue }
            try? NSWorkspace.shared.setDesktopImageURL(
                URL(filePath: path), for: screen,
                options: [
                    .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true,
                ])
        }
    }

    private static func isPlain(_ picture: URL) -> Bool {
        picture.deletingLastPathComponent().standardizedFileURL.path() == folder.standardizedFileURL.path()
    }

    private static func remember(_ url: URL, for screen: NSScreen) {
        var earlier = store.dictionary(forKey: key) ?? [:]
        earlier[screen.localizedName] = url.path(percentEncoded: false)
        store.set(earlier, forKey: key)
    }

    private static func plainPicture(_ color: UInt32) -> URL? {
        let file = folder.appending(path: "sky-\(String(color, radix: 16)).png")
        if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { return file }
        var canvas = Canvas(width: 256, height: 256)
        canvas.clear(rgb(color))
        guard let data = canvas.image().flatMap({ NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }) else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
            return file
        } catch {
            return nil
        }
    }
}
