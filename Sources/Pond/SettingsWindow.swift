import AppKit
import EventKit
import ServiceManagement
import SwiftUI

/// Made when it opens and gone when it closes, so that it costs nothing in between.
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let state: SettingsState
    private let closed: () -> Void

    init(app: App, closed: @escaping () -> Void) {
        self.closed = closed
        state = SettingsState(app: app)
        window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: app.settings, state: state)))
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

    func readMac() { state.readMac() }

    func windowWillClose(_ notification: Notification) { closed() }

    /// The window grows downward when More opens, so it moves up if it would leave the screen.
    func windowDidResize(_ notification: Notification) {
        guard let screen = window.screen?.visibleFrame, window.frame.minY < screen.minY else { return }
        window.setFrameOrigin(NSPoint(x: window.frame.minX, y: min(screen.minY, screen.maxY - window.frame.height)))
    }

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
    var isChangingTown = false
    var townProblem: String?
    var isSearching = false
    var showsMore = false
    var calendarAccess = EKAuthorizationStatus.notDetermined
    var login = SMAppService.Status.notRegistered
    var loginProblem: String?
    var displayCount = 1
    /// The height the screen leaves below the title bar and the preview.
    var formRoom = 0.0

    init(app: App) {
        self.app = app
        readMac()
    }

    /// All of it can also change outside of the window.
    func readMac() {
        calendarAccess = app.meetings.access
        login = SMAppService.mainApp.status
        displayCount = NSScreen.screens.count
        formRoom = (NSScreen.main?.visibleFrame.height ?? 800) - SettingsView.previewHeight - 40
    }

    var nextMeeting: Date? { app.meetings.next(after: .now) }

    func allowCalendar() {
        if calendarAccess == .notDetermined { app.meetings.requestAccess() } else { open("x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") }
    }

    func setLogin(_ isOn: Bool) {
        loginProblem = nil
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            // A refusal by macOS also ends here, but then the status says more than the error.
            if SMAppService.mainApp.status != .requiresApproval { loginProblem = error.localizedDescription }
        }
        readMac()
    }

    var canSearch: Bool { !isSearching && !trimmedTown.isEmpty }
    private var trimmedTown: String { town.trimmingCharacters(in: .whitespaces) }

    func search() {
        guard canSearch else { return }
        isSearching = true
        townProblem = nil
        Task {
            townProblem = await app.setTown(trimmedTown)
            isSearching = false
            if townProblem == nil { stopChangingTown() }
        }
    }

    func stopChangingTown() {
        isChangingTown = false
        town = ""
        townProblem = nil
    }

    func open(_ address: String) { NSWorkspace.shared.open(URL(string: address)!) }
}

/// Unlike the button style of macOS, it also shows what is on while another window is active.
private struct ChipStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .padding(.horizontal, 9).padding(.vertical, 4)
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .background(configuration.isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

struct SettingsView: View {
    static let previewHeight = 196.0
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    @Bindable var settings: Settings
    @Bindable var state: SettingsState
    @FocusState private var isTownFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SettingsPreview(settings: settings, meeting: { state.nextMeeting }, setTown: changeTown)
                .frame(height: Self.previewHeight)
            Form {
                Section { town }
                Section { look }
                Section("Show in the pond") { info }
                Section {
                    moreButton
                    if state.showsMore { more }
                } footer: {
                    if state.showsMore, let version = Self.version { Text("Pond \(version)").font(.caption).foregroundStyle(.secondary) }
                }
            }
            .formStyle(.grouped)
            // As high as its rows, but on a small screen it scrolls below the pond while More is open.
            .frame(height: scrollHeight)
            .fixedSize(horizontal: false, vertical: scrollHeight == nil)
        }
        .frame(width: 460)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in state.readMac() }
    }

    /// With every row and message open the form needs a little less than 950 points.
    private var scrollHeight: CGFloat? { state.showsMore && state.formRoom < 950 ? state.formRoom : nil }

    // MARK: Town

    @ViewBuilder private var town: some View {
        if let town = settings.town, !state.isChangingTown {
            LabeledContent {
                HStack {
                    Text(town.label)
                    Button("Change", action: changeTown)
                }
            } label: {
                Text("Town")
                if settings.needsWeather, case .unknown = settings.weatherState(now: .now) {
                    Text("No weather right now. Pond asks again every few minutes.")
                }
            }
        } else {
            LabeledContent {
                HStack {
                    TextField("Town", text: $state.town, prompt: Text("Berlin"))
                        .labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.leading).frame(width: 130).focused($isTownFocused).disabled(
                            state.isSearching
                        ).onSubmit(state.search)
                    if state.isSearching {
                        ProgressView().controlSize(.small).accessibilityLabel("Searching")
                    } else {
                        Button("Set", action: state.search).disabled(!state.canSearch)
                        if settings.town != nil { Button("Cancel", action: state.stopChangingTown) }
                    }
                }
            } label: {
                Text("Town")
                if let problem = state.townProblem {
                    Text(problem).foregroundStyle(.red)
                } else {
                    Text("For the weather and the sun. The name goes to Open-Meteo.com.")
                }
            }
        }
    }

    private func changeTown() {
        state.isChangingTown = true
        // The field is there only after the next update.
        Task { isTownFocused = true }
    }

    // MARK: Look

    @ViewBuilder private var look: some View {
        choice("Ducks", $settings.duckCount, Array(1...DuckKind.flock.count)) { "\($0)" }
        Toggle("Ball", isOn: $settings.hasBall)
        choice("Time of day", $settings.skyMode, Settings.SkyMode.allCases, \.label)
        choice("Weather", $settings.skyWeather, Settings.SkyWeather.allCases, \.rawValue)
        choice("Colors", $settings.tint, Settings.Tint.allCases, \.rawValue)
    }

    private func choice<Value: Hashable>(_ title: String, _ value: Binding<Value>, _ all: [Value], _ label: @escaping (Value) -> String) -> some View {
        Picker(title, selection: value) {
            ForEach(all, id: \.self) { Text(label($0)) }
        }
        .pickerStyle(.segmented)
    }

    // MARK: Info line

    @ViewBuilder private var info: some View {
        HStack {
            ForEach(Settings.Info.allCases, id: \.self) { Toggle($0.rawValue, isOn: shows($0)).toggleStyle(ChipStyle()) }
        }
        if settings.shows(.meeting), state.calendarAccess != .fullAccess {
            LabeledContent {
                Button(state.calendarAccess == .notDetermined ? "Allow" : "Open System Settings", action: state.allowCalendar)
            } label: {
                Text("Pond may not read your calendar")
                Text("It shows only when the next meeting starts.")
            }
        }
    }

    private func shows(_ info: Settings.Info) -> Binding<Bool> {
        Binding(get: { settings.shows(info) }, set: { if $0 { settings.hidden.remove(info) } else { settings.hidden.insert(info) } })
    }

    // MARK: More

    /// A `DisclosureGroup` would squeeze its rows together in this form.
    private var moreButton: some View {
        Button {
            state.showsMore.toggle()
        } label: {
            HStack {
                Text("More")
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary).rotationEffect(.degrees(state.showsMore ? 90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(state.showsMore ? "Open" : "Closed")
    }

    @ViewBuilder private var more: some View {
        choice("Hours", $settings.hourCycle, Settings.HourCycle.allCases) { "\($0.rawValue)" }
        choice("Temperature", $settings.temperatureUnit, Settings.TemperatureUnit.allCases, \.rawValue)
        choice("Pixels", $settings.pixelSize, Settings.PixelSize.allCases, \.label)
        if state.displayCount > 1 {
            Picker("Show on", selection: $settings.displays) {
                ForEach(Settings.Displays.allCases, id: \.self) { Text($0.rawValue) }
            }
        }
        Picker(selection: $settings.saver) {
            ForEach(Settings.Saver.allCases, id: \.self) { Text($0.rawValue) }
        } label: {
            Text("Battery saver")
            Text("The pond stands still.")
        }
        login
        LabeledContent {
            Button("Open System Settings") { state.open("x-apple.systempreferences:com.apple.Wallpaper-Settings.extension") }
        } label: {
            Text("Screen saver")
            Text("Choose Pond under Screen Saver, Other.")
        }
        LabeledContent("Weather data") { Link("Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!) }
    }

    @ViewBuilder private var login: some View {
        Toggle(isOn: Binding(get: { state.login == .enabled }, set: state.setLogin)) {
            Text("Start at login")
            if let problem = state.loginProblem { Text(problem).foregroundStyle(.red) }
        }
        if state.login == .requiresApproval {
            LabeledContent("macOS blocks this. Turn Pond on under Login Items.") {
                Button("Open System Settings", action: SMAppService.openSystemSettingsLoginItems)
            }
        }
    }
}
