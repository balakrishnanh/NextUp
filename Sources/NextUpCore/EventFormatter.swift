import Foundation

/// Pure scheduling, filtering, and string formatting for menu bar and dropdown rows.
public enum EventFormatter {

    public static func makeTimeFormatter(locale: Locale = .current, timeZone: TimeZone = .current) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }

    /// Buckets events into ongoing, today's remaining, and tomorrow's events.
    public static func buildSchedule(
        events: [CalendarEventItem],
        now: Date,
        calendar: Calendar = .current,
        hideDeclined: Bool = true
    ) -> DaySchedule {
        let startOfToday = calendar.startOfDay(for: now)
        guard
            let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday),
            let startOfDayAfterTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday)
        else {
            return DaySchedule()
        }

        let visibleEvents = events.filter { event in
            if event.isCanceled { return false }
            if hideDeclined && event.isDeclined { return false }
            return true
        }

        var ongoing: [CalendarEventItem] = []
        var todayAllDay: [CalendarEventItem] = []
        var todayUpcoming: [CalendarEventItem] = []
        var tomorrowAllDay: [CalendarEventItem] = []
        var tomorrowTimed: [CalendarEventItem] = []

        for event in visibleEvents {
            if event.isAllDay {
                if event.startDate < startOfTomorrow && event.endDate > startOfToday {
                    todayAllDay.append(event)
                }
                if event.startDate < startOfDayAfterTomorrow && event.endDate > startOfTomorrow {
                    tomorrowAllDay.append(event)
                }
                continue
            }

            if event.startDate <= now && event.endDate > now {
                ongoing.append(event)
            } else if event.startDate > now && event.startDate < startOfTomorrow {
                todayUpcoming.append(event)
            } else if event.startDate >= startOfTomorrow && event.startDate < startOfDayAfterTomorrow {
                tomorrowTimed.append(event)
            }
        }

        // Prefer shorter ongoing events so background blocks don't hide specific classes/meetings.
        ongoing.sort { lhs, rhs in
            let lhsDuration = lhs.endDate.timeIntervalSince(lhs.startDate)
            let rhsDuration = rhs.endDate.timeIntervalSince(rhs.startDate)
            if lhsDuration != rhsDuration {
                return lhsDuration < rhsDuration
            }
            if lhs.startDate != rhs.startDate {
                return lhs.startDate < rhs.startDate
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        let sortByStartThenTitle: (CalendarEventItem, CalendarEventItem) -> Bool = { lhs, rhs in
            if lhs.startDate != rhs.startDate {
                return lhs.startDate < rhs.startDate
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        todayAllDay.sort(by: sortByStartThenTitle)
        todayUpcoming.sort(by: sortByStartThenTitle)
        tomorrowAllDay.sort(by: sortByStartThenTitle)
        tomorrowTimed.sort(by: sortByStartThenTitle)

        return DaySchedule(
            ongoing: ongoing,
            todayAllDay: todayAllDay,
            todayUpcoming: todayUpcoming,
            tomorrowAllDay: tomorrowAllDay,
            tomorrowTimed: tomorrowTimed
        )
    }

    /// Computes the Notion-Calendar-style status bar display.
    public static func menuBarDisplay(
        schedule: DaySchedule,
        now: Date,
        maxTitleLength: Int = 25,
        nowWindow: TimeInterval = 5 * 60
    ) -> MenuBarDisplay {
        if let active = schedule.ongoing.first {
            let title = truncate(normalizedTitle(active.title), maxLength: maxTitleLength)
            let elapsed = now.timeIntervalSince(active.startDate)
            let suffix = elapsed < nowWindow
                ? "now"
                : formatRelativeRemaining(from: now, to: active.endDate)
            return .event(text: "\(title) · \(suffix)", color: active.calendarColor)
        }

        if let next = schedule.todayUpcoming.first {
            let title = truncate(normalizedTitle(next.title), maxLength: maxTitleLength)
            let relative = formatRelativeStart(from: now, to: next.startDate)
            return .event(text: "\(title) · \(relative)", color: next.calendarColor)
        }

        return .iconOnly
    }

    /// Formats the countdown header above ongoing events (e.g. "Ending in 42 min").
    public static func endingHeader(for event: CalendarEventItem, now: Date) -> String {
        let remainingSeconds = event.endDate.timeIntervalSince(now)
        if remainingSeconds < 60 {
            return "Ending in <1 min"
        }
        let mins = max(1, Int(ceil(remainingSeconds / 60.0)))
        if mins < 60 {
            return "Ending in \(mins) min"
        }
        let hours = mins / 60
        let remMins = mins % 60
        if remMins == 0 {
            return "Ending in \(hours) hr"
        }
        return "Ending in \(hours) hr \(remMins) min"
    }

    /// Formats an ongoing event row with start time, title, and optional inline location.
    public static func formatOngoingRow(
        event: CalendarEventItem,
        timeFormatter: DateFormatter,
        maxLength: Int = 75
    ) -> String {
        let timeStr = timeFormatter.string(from: event.startDate)
        let title = normalizedTitle(event.title)
        let cleanedLocation = cleanLocation(event.location)
        let raw: String
        if let cleanedLocation {
            raw = "\(timeStr) · \(title) · \(cleanedLocation)"
        } else {
            raw = "\(timeStr) · \(title)"
        }
        return truncate(raw, maxLength: maxLength)
    }

    /// Formats an upcoming or all-day event row for Today / Tomorrow sections.
    public static func formatUpcomingRow(
        event: CalendarEventItem,
        timeFormatter: DateFormatter,
        maxLength: Int = 60
    ) -> String {
        let title = normalizedTitle(event.title)
        let raw: String
        if event.isAllDay {
            raw = "All-day · \(title)"
        } else {
            let timeStr = timeFormatter.string(from: event.startDate)
            raw = "\(timeStr) · \(title)"
        }
        return truncate(raw, maxLength: maxLength)
    }

    /// Formats relative time until event start ("in 15m", "in 1h", "in 2h 10m").
    public static func formatRelativeStart(from now: Date, to startDate: Date) -> String {
        let interval = max(1, startDate.timeIntervalSince(now))
        let mins = max(1, Int(ceil(interval / 60.0)))
        if mins < 60 {
            return "in \(mins)m"
        }
        let hours = mins / 60
        let remMins = mins % 60
        if remMins == 0 {
            return "in \(hours)h"
        }
        return "in \(hours)h \(remMins)m"
    }

    /// Formats relative time remaining until event end ("42m left", "1h left", "1h 30m left").
    public static func formatRelativeRemaining(from now: Date, to endDate: Date) -> String {
        let interval = max(1, endDate.timeIntervalSince(now))
        let mins = max(1, Int(ceil(interval / 60.0)))
        if mins < 60 {
            return "\(mins)m left"
        }
        let hours = mins / 60
        let remMins = mins % 60
        if remMins == 0 {
            return "\(hours)h left"
        }
        return "\(hours)h \(remMins)m left"
    }

    /// Truncates text to `maxLength` characters with an ellipsis if needed.
    public static func truncate(_ text: String, maxLength: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard maxLength > 1, trimmed.count > maxLength else {
            return trimmed
        }
        let prefix = trimmed.prefix(maxLength - 1).trimmingCharacters(in: .whitespaces)
        return "\(prefix)…"
    }

    private static func normalizedTitle(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Event" : trimmed
    }

    private static func cleanLocation(_ location: String?) -> String? {
        guard let location else { return nil }
        let singleLine = location
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return singleLine.isEmpty ? nil : singleLine
    }
}
