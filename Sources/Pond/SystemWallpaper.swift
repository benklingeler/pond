import AppKit

/// macOS tints the menu bar to match its own wallpaper, not the window of Pond above it, and shows that wallpaper on the
/// lock screen. So while Pond runs, the system wallpaper is a still picture of the pond, light by day and dark at night.
/// Quitting puts the earlier pictures back.
/// macOS lets an app do this only for the space that is showing, so it is repeated when the space changes.
/// macOS does not notice a new picture while a window covers it, see `App.clearMenuBar`.
enum SystemWallpaper {
    /// What the still picture shows. Each look has a file of its own, because macOS keeps the old picture for a known name.
    struct Look {
        var isLight = true
        var isFrozen = false
        var tint = Settings.Tint.slight
        var pixelSize = Settings.PixelSize.medium
        var duckCount = DuckKind.flock.count
    }

    private static let store = UserDefaults.standard
    private static let key = "earlierWallpapers"
    private static let folder = URL.applicationSupportDirectory.appending(path: "Pond", directoryHint: .isDirectory)

    static func cover(_ screens: [NSScreen], look: Look) {
        for screen in screens {
            guard let picture = file(look, for: screen) else { continue }
            let current = NSWorkspace.shared.desktopImageURL(for: screen)
            guard current?.standardizedFileURL != picture.standardizedFileURL else { continue }
            if let current, !isFromPond(current) { remember(current, for: screen) }
            try? NSWorkspace.shared.setDesktopImageURL(picture, for: screen, options: [:])
        }
    }

    /// For screens without a pond. A picture that is not from Pond stays.
    static func uncover(_ screens: [NSScreen]) {
        restore(screens.filter { NSWorkspace.shared.desktopImageURL(for: $0).map(isFromPond) ?? false })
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

    /// The pond without clock and weather, which would be out of date on the lock screen. `width` and `height` are in
    /// pixels of the screen, `scale` is how many of them make a point.
    static func still(_ look: Look, width: Int, height: Int, scale: Int) -> CGImage? {
        let pixel = look.pixelSize.rawValue * scale
        let scene = PondScene(width: (width + pixel - 1) / pixel, height: (height + pixel - 1) / pixel, leftEdge: 0)
        let settings = Settings(values: [:])
        settings.skyMode = look.isLight ? .day : .night
        // Strong colors make the day sky too dark for a light menu bar, see `Tones.daySky`.
        settings.tint = look.tint == .gray ? .gray : .slight
        settings.hasBall = false
        scene.apply(settings, now: .now)
        scene.setFrozen(look.isFrozen)
        scene.fillPond(with: (0..<look.duckCount).map { _ in DuckCare() })
        // Left and right of the middle, where the lock screen has the password field, and not on the frog.
        for (index, duck) in scene.ducks.enumerated() {
            let share = (Double(index) + 0.5) / Double(look.duckCount)
            duck.x = Double(scene.width) * (share < 0.5 ? 0.12 + share * 0.5 : 0.49 + share * 0.24)
        }
        scene.step(1 / PondScene.framesPerSecond)

        guard let pond = scene.render().image(isOpaque: true),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)
        else { return nil }
        context.interpolationQuality = .none
        let full = (width: scene.width * pixel, height: scene.height * pixel)
        context.draw(pond, in: CGRect(x: 0, y: height - full.height, width: full.width, height: full.height))
        return context.makeImage()
    }

    private static func file(_ look: Look, for screen: NSScreen) -> URL? {
        let scale = Int(screen.backingScaleFactor.rounded()), width = Int(screen.frame.width) * scale, height = Int(screen.frame.height) * scale
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let words = [
            "pond", version, look.isLight ? "day" : "night", look.isFrozen ? "ice" : "water", look.tint == .gray ? "gray" : "color",
            "\(look.duckCount)", "\(look.pixelSize.rawValue * scale)", "\(width)x\(height)",
        ]
        let file = folder.appending(path: words.joined(separator: "-") + ".png")
        if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { return file }
        guard let picture = still(look, width: width, height: height, scale: scale),
            let data = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])
        else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            return file
        } catch {
            return nil
        }
    }

    private static func isFromPond(_ picture: URL) -> Bool {
        picture.deletingLastPathComponent().standardizedFileURL.path() == folder.standardizedFileURL.path()
    }

    private static func remember(_ url: URL, for screen: NSScreen) {
        var earlier = store.dictionary(forKey: key) ?? [:]
        earlier[screen.localizedName] = url.path(percentEncoded: false)
        store.set(earlier, forKey: key)
    }
}
