# Pond

An animated pixel wallpaper with a menu bar item, and a screen saver, for macOS. Swift with AppKit and SwiftUI, without packages and without an Xcode project.

## Commands

| Command | Does |
| --- | --- |
| `scripts/setup.sh` | Turns on the Git hooks and looks for the tools |
| `scripts/build.sh` | Builds `.build/Pond.app` and `.build/Pond.saver` |
| `scripts/install.sh` | Also replaces the installed Pond and its screen saver, and starts it |
| `scripts/test.sh` | Builds, draws two pictures and runs the screen saver for a moment. Opens no window |
| `scripts/check.sh` | Format, documents, scripts, build and tests. Has to pass before a commit |
| `scripts/format.sh` | Formats the Swift files |
| `scripts/media.sh` | Draws icon, banner and README pictures. Opens no window, needs ffmpeg |
| `scripts/prepare-release.sh` | Prepares a release on a branch, see [RUNBOOK.md](RUNBOOK.md) |

## Structure

- `Sources/Pond/Shared`: everything that the app and the screen saver share. `PondScene.swift` holds the pond, `Tones.swift` its colors, `SkyLight.swift` sun and moon, `Settings.swift` what is saved.
- `Sources/Pond`: only the app. `App.swift` has timers, clicks and weather, `Wallpaper.swift` the window below the icons, `SystemWallpaper.swift` the still picture behind it, which the lock screen shows, `SettingsWindow.swift` the window for what `Settings.swift` saves.
- `Sources/PondSaver`: the screen saver. `scripts/build-saver.sh` calls the compiler for it, because the package manager can't make such a bundle.
- `demo`: draws pictures with the code in `Sources/Pond/Shared`. `SpeedRun.swift` is the day in 30 seconds, `Stills.swift` the sheets, `Brand.swift` icon and banner. [BRAND.md](BRAND.md) has the rules.
- `Tests/smoke.swift`: the smoke test.

## Rules

- To look at a change, draw it: `.build/release/Pond --snapshot out.png night rain`. The words are listed in `Sources/Pond/Snapshot.swift`.
- Saved settings have to keep working. A new key needs a default, and the screen saver has to cope with it.
- The build has to work without Git and without network, and with only the Command Line Tools, because Homebrew runs it on the source archive of a tag. So no macros that need all of Xcode, such as `@State`.
- Text and documents use American spelling, such as color.
- Commits follow Conventional Commits, because changelog and version come from them.
- Never edit by hand: released parts of `CHANGELOG.md`, the versions in the two `Info.plist` files, and the pictures in `brand` and `docs/media`.

## Traps

- Starting the app replaces the system wallpaper of the Mac. Tests must not do it, and `pkill Pond` leaves the still picture behind. Only **Quit Pond** puts the old one back.
- `scripts/install.sh` replaces the Pond that is running on this Mac.
- macOS runs screen savers as arm64e, so the bundle needs both arm64 and arm64e.
- The screen saver lives in a sandbox and reads the settings of the app from its file. It writes nothing.
- The day sky must not get darker than `0xC2CDD5`, or macOS keeps the dark menu bar.
- Stars, clouds and ducks start at random places, so `scripts/media.sh` draws other pictures each time. Commit them only if something had to change.

## Done means

`scripts/check.sh` passes, a visible change was looked at in a picture, and the documents still match.
