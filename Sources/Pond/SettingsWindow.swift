import AppKit
import EventKit
import ServiceManagement
import SwiftUI

/// Made when it opens and gone when it closes, so that it costs nothing in between.
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let closed: () -> Void

    init(app: App, closed: @escaping () -> Void) {
        self.closed = closed
        window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(app: app)))
        super.init()
        window.title = "Pond Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { closed() }

    /// Without a main menu, the usual shortcuts would not work in the window.
    static func shortcuts() -> NSMenu {
        let edit = NSMenu(title: "Edit"), window = NSMenu(title: "Window"), main = NSMenu()
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        for menu in [NSMenu(title: "Pond"), edit, window] {
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }
}

/// What the window knows besides the settings. An object instead of `@State`, which needs all of Xcode to build.
@Observable
final class SettingsState {
    private let app: App
    var town = ""
    private(set) var townProblem: String?
    private(set) var isSearching = false
    private(set) var calendarAccess = EKAuthorizationStatus.notDetermined
    private(set) var startsAtLogin = false
    private(set) var loginProblem: String?

    init(app: App) {
        self.app = app
        readMac()
    }

    /// Both can also change in System Settings.
    func readMac() {
        calendarAccess = app.meetings.access
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }

    func allowCalendar() {
        if calendarAccess == .notDetermined { app.meetings.requestAccess() } else { open("x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") }
    }

    func setLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginProblem = nil
        } catch {
            loginProblem = error.localizedDescription
        }
        readMac()
    }

    var canSearch: Bool { !isSearching && !trimmedTown.isEmpty }
    private var trimmedTown: String { town.trimmingCharacters(in: .whitespaces) }

    func search() {
        guard canSearch else { return }
        isSearching = true
        Task {
            townProblem = await app.setTown(trimmedTown)
            if townProblem == nil { town = "" }
            isSearching = false
        }
    }

    func open(_ address: String) { NSWorkspace.shared.open(URL(string: address)!) }
}

struct SettingsView: View {
    @Bindable private var settings: Settings
    @Bindable private var state: SettingsState

    init(app: App, settings: Settings? = nil) {
        self.settings = settings ?? app.settings
        state = SettingsState(app: app)
    }

    var body: some View {
        Form {
            Section("Pond") {
                Picker("Ducks", selection: $settings.duckCount) {
                    ForEach(1...DuckKind.flock.count, id: \.self) { Text("\($0)") }
                }
                .pickerStyle(.segmented)
                Toggle("Ball in the water", isOn: $settings.hasBall)
                Picker("Pixels", selection: $settings.pixelSize) {
                    ForEach(Settings.PixelSize.allCases, id: \.self) { Text($0.label) }
                }
                .pickerStyle(.segmented)
            }
            Section("Sky and colors") {
                Picker("Day and night", selection: $settings.skyMode) {
                    ForEach(Settings.SkyMode.allCases, id: \.self) { Text($0.rawValue) }
                }
                Picker("Colors", selection: $settings.tint) {
                    ForEach(Settings.Tint.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Toggle("Clouds, rain and snow like outside", isOn: $settings.showsWeatherInSky)
                town
            }
            Section("Info line") {
                ForEach(Settings.Info.allCases, id: \.self) { info in
                    Toggle(info.rawValue, isOn: shows(info))
                    if info == .meeting, settings.shows(.meeting), state.calendarAccess != .fullAccess {
                        LabeledContent("Pond may not read your calendar yet") { Button("Allow", action: state.allowCalendar) }
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Energy") {
                Toggle(isOn: $settings.isSaving) {
                    Text("Battery saver")
                    Text("The pond stands still. A click on the battery in the wallpaper does the same.")
                }
                Toggle("Turn on without the charger", isOn: $settings.savesOnBattery)
            }
            Section("Mac") {
                Toggle(isOn: Binding(get: { state.startsAtLogin }, set: state.setLogin)) {
                    Text("Start at login")
                    if let problem = state.loginProblem { Text(problem).foregroundStyle(.red) }
                }
                LabeledContent {
                    Button("Open System Settings") { state.open("x-apple.systempreferences:com.apple.Wallpaper-Settings.extension") }
                } label: {
                    Text("Screen saver")
                    Text("Choose Pond under Screen Saver, Other.")
                }
                LabeledContent("Weather data") { Link("Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .frame(minHeight: 640)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in state.readMac() }
    }

    private var town: some View {
        LabeledContent {
            HStack {
                TextField("Town", text: $state.town, prompt: Text("Berlin")).labelsHidden().frame(width: 140).onSubmit(state.search)
                Button(state.isSearching ? "Searching" : "Set", action: state.search).disabled(!state.canSearch)
            }
        } label: {
            Text("Town")
            if let problem = state.townProblem {
                Text(problem).foregroundStyle(.red)
            } else {
                Text(settings.town?.label ?? "For the weather and the sun. The name goes to Open-Meteo.com.")
            }
        }
    }

    private func shows(_ info: Settings.Info) -> Binding<Bool> {
        Binding(get: { settings.shows(info) }, set: { if $0 { settings.hidden.remove(info) } else { settings.hidden.insert(info) } })
    }
}
