import Foundation

/// Lightweight RGBA color representation independent of AppKit/CoreGraphics.
public struct CalendarRGBAColor: Sendable, Equatable, Hashable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public static let defaultBlue = CalendarRGBAColor(red: 0.22, green: 0.52, blue: 0.96, alpha: 1.0)
}

/// Pure representation of a calendar event used by scheduling and formatting logic.
public struct CalendarEventItem: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let location: String?
    public let calendarID: String
    public let calendarColor: CalendarRGBAColor
    public let isDeclined: Bool
    public let isCanceled: Bool

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        location: String? = nil,
        calendarID: String = "default",
        calendarColor: CalendarRGBAColor = .defaultBlue,
        isDeclined: Bool = false,
        isCanceled: Bool = false
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.location = location
        self.calendarID = calendarID
        self.calendarColor = calendarColor
        self.isDeclined = isDeclined
        self.isCanceled = isCanceled
    }
}

/// Events bucketed into the menu bar dropdown sections.
public struct DaySchedule: Sendable, Equatable {
    public let ongoing: [CalendarEventItem]
    public let todayAllDay: [CalendarEventItem]
    public let todayUpcoming: [CalendarEventItem]
    public let tomorrowAllDay: [CalendarEventItem]
    public let tomorrowTimed: [CalendarEventItem]

    public init(
        ongoing: [CalendarEventItem] = [],
        todayAllDay: [CalendarEventItem] = [],
        todayUpcoming: [CalendarEventItem] = [],
        tomorrowAllDay: [CalendarEventItem] = [],
        tomorrowTimed: [CalendarEventItem] = []
    ) {
        self.ongoing = ongoing
        self.todayAllDay = todayAllDay
        self.todayUpcoming = todayUpcoming
        self.tomorrowAllDay = tomorrowAllDay
        self.tomorrowTimed = tomorrowTimed
    }

    public var isEmpty: Bool {
        ongoing.isEmpty
            && todayAllDay.isEmpty
            && todayUpcoming.isEmpty
            && tomorrowAllDay.isEmpty
            && tomorrowTimed.isEmpty
    }
}

/// Output state for the menu bar status item.
public enum MenuBarDisplay: Sendable, Equatable {
    case event(text: String, color: CalendarRGBAColor)
    case iconOnly
}
