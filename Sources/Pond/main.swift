import AppKit

if let options = Snapshot(arguments: CommandLine.arguments) {
    options.write()
} else {
    let app = App()
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.delegate = app
    withExtendedLifetime(app) { NSApplication.shared.run() }
}
