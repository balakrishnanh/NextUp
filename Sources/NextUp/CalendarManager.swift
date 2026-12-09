import AppKit
import Combine
import EventKit
import Foundation
import NextUpCore

struct CalendarInfo: Identifiable, Hashable {
    let id: String
    let title: String
    let color: CalendarRGBAColor
}

struct CalendarSourceGroup: Identifiable, Hashable {
    let id: String
    let sourceTitle: String
    let calendars: [CalendarInfo]
}

enum CalendarAuthState: Equatable {
    case authorized
    case denied
    case notDetermined
}

@MainActor
final class CalendarManager: ObservableObject {
    @Published private(set) var authorizationState: CalendarAuthState = .notDetermined
    @Published private(set) var calendarGroups: [CalendarSourceGroup] = []
    @Published private(set) var events: [CalendarEventItem] = []

    private let store = EKEventStore()
    private let preferences: Preferences
    private var cancellables = Set<AnyCancellable>()

    init(preferences: Preferences) {
        self.preferences = preferences
        observeNotifications()
        updateAuthorizationState()
    }

    func start() {
        Task {
            await requestAccessIfNeeded()
        }
    }

    func requestAccessIfNeeded() async {
        updateAuthorizationState()
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined {
            do {
                _ = try await store.requestFullAccessToEvents()
            } catch {
                // Keep state synced below if the user cancels or system denies access.
            }
            updateAuthorizationState()
        }

        if authorizationState == .authorized {
            refresh()
        }
    }

    func refresh() {
        updateAuthorizationState()
        guard authorizationState == .authorized else {
            calendarGroups = []
            events = []
            return
        }

        let allCalendars = store.calendars(for: .event)
        calendarGroups = buildCalendarGroups(from: allCalendars)

        let enabledCalendars = allCalendars.filter {
            preferences.isCalendarEnabled($0.calendarIdentifier)
        }
        guard !enabledCalendars.isEmpty else {
            events = []
            return
        }

        let cal = Calendar.current
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)
        let queryStart = cal.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
        let queryEnd = cal.date(byAdding: .day, value: 3, to: startOfToday) ?? now.addingTimeInterval(3 * 86_400)

        let predicate = store.predicateForEvents(
            withStart: queryStart,
            end: queryEnd,
            calendars: enabledCalendars
        )
        let ekEvents = store.events(matching: predicate)

        events = ekEvents.map { ekEvent in
            let isDeclined = ekEvent.attendees?.first(where: { $0.isCurrentUser })?.participantStatus == .declined
            let identifier = ekEvent.eventIdentifier ?? "\(ekEvent.calendarItemIdentifier)-\(ekEvent.startDate.timeIntervalSince1970)"
            return CalendarEventItem(
                id: identifier,
                title: ekEvent.title ?? "Untitled Event",
                startDate: ekEvent.startDate,
                endDate: ekEvent.endDate,
                isAllDay: ekEvent.isAllDay,
                location: ekEvent.location,
                calendarID: ekEvent.calendar.calendarIdentifier,
                calendarColor: rgbaColor(from: ekEvent.calendar.cgColor),
                isDeclined: isDeclined,
                isCanceled: ekEvent.status == .canceled
            )
        }
    }

    private func updateAuthorizationState() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            authorizationState = .authorized
        case .notDetermined:
            authorizationState = .notDetermined
        case .denied, .restricted, .writeOnly:
            authorizationState = .denied
        @unknown default:
            authorizationState = .denied
        }
    }

    private func buildCalendarGroups(from calendars: [EKCalendar]) -> [CalendarSourceGroup] {
        var grouped: [String: (title: String, items: [CalendarInfo])] = [:]
        for cal in calendars {
            let sourceID = cal.source?.sourceIdentifier ?? "other"
            let sourceTitle = cal.source?.title.isEmpty == false ? cal.source.title : "Other"
            let info = CalendarInfo(
                id: cal.calendarIdentifier,
                title: cal.title,
                color: rgbaColor(from: cal.cgColor)
            )
            if var existing = grouped[sourceID] {
                existing.items.append(info)
                grouped[sourceID] = existing
            } else {
                grouped[sourceID] = (title: sourceTitle, items: [info])
            }
        }

        return grouped
            .map { key, value in
                let sortedCalendars = value.items.sorted {
                    $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
                return CalendarSourceGroup(
                    id: key,
                    sourceTitle: value.title,
                    calendars: sortedCalendars
                )
            }
            .sorted {
                $0.sourceTitle.localizedCaseInsensitiveCompare($1.sourceTitle) == .orderedAscending
            }
    }

    private func rgbaColor(from cgColor: CGColor?) -> CalendarRGBAColor {
        guard
            let cgColor,
            let srgb = cgColor.converted(
                to: CGColorSpace(name: CGColorSpace.sRGB)!,
                intent: .defaultIntent,
                options: nil
            ),
            let components = srgb.components,
            components.count >= 3
        else {
            return .defaultBlue
        }
        let alpha = components.count >= 4 ? Double(components[3]) : 1.0
        return CalendarRGBAColor(
            red: Double(components[0]),
            green: Double(components[1]),
            blue: Double(components[2]),
            alpha: alpha
        )
    }

    private func observeNotifications() {
        NotificationCenter.default.publisher(for: .EKEventStoreChanged, object: store)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refresh()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refresh()
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refresh()
            }
            .store(in: &cancellables)

        preferences.$excludedCalendarIDs
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refresh()
            }
            .store(in: &cancellables)
    }
}
