import Foundation
import XCTest
@testable import NextUpCore

final class EventFormatterTests: XCTestCase {
    private var calendar: Calendar!
    private var timeFormatter: DateFormatter!

    override func setUp() {
        super.setUp()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        timeFormatter = EventFormatter.makeTimeFormatter(
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: calendar.timeZone
        )
    }

    private func makeDate(year: Int = 2026, month: Int = 12, day: Int = 9, hour: Int, minute: Int) -> Date {
        let comps = DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return comps.date!
    }

    func testOngoingEventMenuBarAndRowFormatting() {
        let now = makeDate(hour: 10, minute: 18)
        let chem = CalendarEventItem(
            id: "1",
            title: "CHEM 111 Lecture",
            startDate: makeDate(hour: 10, minute: 10),
            endDate: makeDate(hour: 11, minute: 0),
            location: "Integrated Sciences Bldg 135"
        )
        let math = CalendarEventItem(
            id: "2",
            title: "MATH 411 Lecture",
            startDate: makeDate(hour: 11, minute: 15),
            endDate: makeDate(hour: 12, minute: 30)
        )

        let schedule = EventFormatter.buildSchedule(events: [chem, math], now: now, calendar: calendar)
        XCTAssertEqual(schedule.ongoing.map(\.id), ["1"])
        XCTAssertEqual(schedule.todayUpcoming.map(\.id), ["2"])

        let display = EventFormatter.menuBarDisplay(schedule: schedule, now: now, maxTitleLength: 25)
        XCTAssertEqual(display, .event(text: "CHEM 111 Lecture · 42m left", color: .defaultBlue))
        XCTAssertEqual(EventFormatter.endingHeader(for: chem, now: now), "Ending in 42 min")
        let expectedTime = timeFormatter.string(from: chem.startDate)
        XCTAssertEqual(
            EventFormatter.formatOngoingRow(event: chem, timeFormatter: timeFormatter),
            "\(expectedTime) · CHEM 111 Lecture · Integrated Sciences Bldg 135"
        )
    }

    func testUpcomingEventRelativeTimeFormatting() {
        let now = makeDate(hour: 11, minute: 0)
        let soon = CalendarEventItem(
            id: "1",
            title: "MATH 411 Lecture",
            startDate: makeDate(hour: 11, minute: 15),
            endDate: makeDate(hour: 12, minute: 0)
        )
        let later = CalendarEventItem(
            id: "2",
            title: "CS328 Lecture",
            startDate: makeDate(hour: 13, minute: 10),
            endDate: makeDate(hour: 14, minute: 25)
        )
        let exactHour = CalendarEventItem(
            id: "3",
            title: "Exact Hour",
            startDate: makeDate(hour: 12, minute: 0),
            endDate: makeDate(hour: 13, minute: 0)
        )

        let scheduleSoon = EventFormatter.buildSchedule(events: [soon], now: now, calendar: calendar)
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: scheduleSoon, now: now),
            .event(text: "MATH 411 Lecture · in 15m", color: .defaultBlue)
        )

        let scheduleLater = EventFormatter.buildSchedule(events: [later], now: now, calendar: calendar)
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: scheduleLater, now: now),
            .event(text: "CS328 Lecture · in 2h 10m", color: .defaultBlue)
        )

        let scheduleHour = EventFormatter.buildSchedule(events: [exactHour], now: now, calendar: calendar)
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: scheduleHour, now: now),
            .event(text: "Exact Hour · in 1h", color: .defaultBlue)
        )
    }

    func testNoMoreTimedEventsTodayShowsIconOnlyEvenWithAllDayAndTomorrow() {
        let now = makeDate(hour: 21, minute: 0)
        let allDayToday = CalendarEventItem(
            id: "allday",
            title: "Ch 9, 10 Quiz",
            startDate: makeDate(day: 9, hour: 0, minute: 0),
            endDate: makeDate(day: 10, hour: 0, minute: 0),
            isAllDay: true
        )
        let tomorrowClass = CalendarEventItem(
            id: "tmr",
            title: "CS589 Lecture",
            startDate: makeDate(day: 10, hour: 10, minute: 0),
            endDate: makeDate(day: 10, hour: 11, minute: 15)
        )

        let schedule = EventFormatter.buildSchedule(
            events: [allDayToday, tomorrowClass],
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(schedule.todayAllDay.map(\.id), ["allday"])
        XCTAssertTrue(schedule.tomorrowAllDay.isEmpty)
        XCTAssertEqual(schedule.tomorrowTimed.map(\.id), ["tmr"])
        XCTAssertEqual(EventFormatter.menuBarDisplay(schedule: schedule, now: now), .iconOnly)
    }

    func testOverlappingOngoingEventsPreferShortestDuration() {
        let now = makeDate(hour: 10, minute: 30)
        let longBlock = CalendarEventItem(
            id: "long",
            title: "Study Block",
            startDate: makeDate(hour: 9, minute: 0),
            endDate: makeDate(hour: 12, minute: 0)
        )
        let shortMeeting = CalendarEventItem(
            id: "short",
            title: "Standup",
            startDate: makeDate(hour: 10, minute: 15),
            endDate: makeDate(hour: 10, minute: 45)
        )

        let schedule = EventFormatter.buildSchedule(events: [longBlock, shortMeeting], now: now, calendar: calendar)
        XCTAssertEqual(schedule.ongoing.map(\.id), ["short", "long"])
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: schedule, now: now),
            .event(text: "Standup · 15m left", color: .defaultBlue)
        )
    }

    func testOngoingEventNowWindowAndRemainingTimeFormatting() {
        let event = CalendarEventItem(
            id: "1",
            title: "CHEM 111 Lecture",
            startDate: makeDate(hour: 10, minute: 0),
            endDate: makeDate(hour: 10, minute: 50)
        )
        let schedule = EventFormatter.buildSchedule(
            events: [event],
            now: makeDate(hour: 10, minute: 0),
            calendar: calendar
        )

        // At event start (0 min elapsed) -> now
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: schedule, now: makeDate(hour: 10, minute: 0)),
            .event(text: "CHEM 111 Lecture · now", color: .defaultBlue)
        )

        // Within window (4 min elapsed) -> now
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: schedule, now: makeDate(hour: 10, minute: 4)),
            .event(text: "CHEM 111 Lecture · now", color: .defaultBlue)
        )

        // At boundary (5 min elapsed) -> 45m left
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: schedule, now: makeDate(hour: 10, minute: 5)),
            .event(text: "CHEM 111 Lecture · 45m left", color: .defaultBlue)
        )

        // < 1 min remaining (30s before end) -> 1m left
        let thirtySecondsBeforeEnd = makeDate(hour: 10, minute: 49).addingTimeInterval(30)
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: schedule, now: thirtySecondsBeforeEnd),
            .event(text: "CHEM 111 Lecture · 1m left", color: .defaultBlue)
        )

        // Exact hour remaining (60 min left) -> 1h left
        let twoHourEvent = CalendarEventItem(
            id: "2",
            title: "Workshop",
            startDate: makeDate(hour: 10, minute: 0),
            endDate: makeDate(hour: 12, minute: 0)
        )
        let twoHourSchedule = EventFormatter.buildSchedule(
            events: [twoHourEvent],
            now: makeDate(hour: 11, minute: 0),
            calendar: calendar
        )
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: twoHourSchedule, now: makeDate(hour: 11, minute: 0)),
            .event(text: "Workshop · 1h left", color: .defaultBlue)
        )

        // Multi-hour + minutes remaining (90 min left) -> 1h 30m left
        XCTAssertEqual(
            EventFormatter.menuBarDisplay(schedule: twoHourSchedule, now: makeDate(hour: 10, minute: 30)),
            .event(text: "Workshop · 1h 30m left", color: .defaultBlue)
        )
    }

    func testDeclinedAndCanceledEventsFiltering() {
        let now = makeDate(hour: 10, minute: 0)
        let declined = CalendarEventItem(
            id: "dec",
            title: "Optional Sync",
            startDate: makeDate(hour: 11, minute: 0),
            endDate: makeDate(hour: 11, minute: 30),
            isDeclined: true
        )
        let canceled = CalendarEventItem(
            id: "can",
            title: "Canceled Sync",
            startDate: makeDate(hour: 11, minute: 0),
            endDate: makeDate(hour: 11, minute: 30),
            isCanceled: true
        )

        let hidden = EventFormatter.buildSchedule(
            events: [declined, canceled],
            now: now,
            calendar: calendar,
            hideDeclined: true
        )
        XCTAssertTrue(hidden.isEmpty)

        let shown = EventFormatter.buildSchedule(
            events: [declined, canceled],
            now: now,
            calendar: calendar,
            hideDeclined: false
        )
        XCTAssertEqual(shown.todayUpcoming.map(\.id), ["dec"])
    }

    func testTitleTruncation() {
        let truncated = EventFormatter.truncate("Very Long Computer Science Seminar Title", maxLength: 20)
        XCTAssertEqual(truncated, "Very Long Computer…")
        XCTAssertLessThanOrEqual(truncated.count, 20)
    }
}
