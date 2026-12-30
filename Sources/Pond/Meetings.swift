import EventKit
import Foundation

/// Reads start times from the calendars of the Mac. Titles stay out of the wallpaper on purpose.
final class Meetings: NSObject {
    private let store = EKEventStore()
    private var events: [(start: Date, end: Date)] = []
    private var loaded = Date.distantPast
    var onChange: () -> Void = {}

    var access: EKAuthorizationStatus { EKEventStore.authorizationStatus(for: .event) }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(storeChanged), name: .EKEventStoreChanged, object: store)
    }

    func requestAccess() {
        store.requestFullAccessToEvents { @Sendable [weak self] _, _ in
            Task { @MainActor in self?.reload() }
        }
    }

    /// The meeting that starts next, or started less than five minutes ago.
    func next(after now: Date) -> Date? {
        if now.timeIntervalSince(loaded) > 900 { load(now) }
        return events.first { $0.start > now.addingTimeInterval(-300) }?.start
    }

    private func reload() {
        store.reset()
        loaded = .distantPast
        onChange()
    }

    @objc nonisolated private func storeChanged() {
        Task { @MainActor in
            loaded = .distantPast
            onChange()
        }
    }

    private func load(_ now: Date) {
        loaded = now
        guard access == .fullAccess else { return events = [] }
        let range = store.predicateForEvents(withStart: now.addingTimeInterval(-300), end: now.addingTimeInterval(12 * 3600), calendars: nil)
        events = store.events(matching: range)
            .filter { event in
                !event.isAllDay && event.status != .canceled
                    && event.attendees?.first(where: \.isCurrentUser)?.participantStatus != .declined
            }
            .map { ($0.startDate, $0.endDate) }
            .sorted { $0.0 < $1.0 }
    }
}
