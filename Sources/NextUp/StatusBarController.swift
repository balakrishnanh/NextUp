import AppKit
import Combine
import Foundation
import NextUpCore

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu: NSMenu
    private let calendarManager: CalendarManager
    private let preferences: Preferences
    private let settingsController: SettingsWindowController
    private let timeFormatter: DateFormatter

    private var cancellables = Set<AnyCancellable>()
    private var minuteTimer: Timer?
    private var alignmentTimer: Timer?
    private var currentSchedule = DaySchedule()

    init(
        calendarManager: CalendarManager,
        preferences: Preferences,
        settingsController: SettingsWindowController
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()
        self.calendarManager = calendarManager
        self.preferences = preferences
        self.settingsController = settingsController
        self.timeFormatter = EventFormatter.makeTimeFormatter()

        super.init()

        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.font = NSFont.menuBarFont(ofSize: 0)
        }

        bindUpdates()
        scheduleMinuteAlignedUpdates()
        updateStatusBar()
    }

    deinit {
        alignmentTimer?.invalidate()
        minuteTimer?.invalidate()
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let now = Date()

        switch calendarManager.authorizationState {
        case .notDetermined:
            let requestItem = NSMenuItem(
                title: "Grant Calendar Access…",
                action: #selector(requestCalendarAccess),
                keyEquivalent: ""
            )
            requestItem.target = self
            menu.addItem(requestItem)
        case .denied:
            let deniedItem = NSMenuItem(
                title: "Calendar Access Denied — Open System Settings…",
                action: #selector(openPrivacySettings),
                keyEquivalent: ""
            )
            deniedItem.target = self
            menu.addItem(deniedItem)
        case .authorized:
            populateScheduleItems(into: menu, now: now)
        }

        menu.addItem(.separator())

        let openCalendarItem = NSMenuItem(
            title: preferences.defaultCalendarApp.displayName,
            action: #selector(openDefaultCalendarApp),
            keyEquivalent: "1"
        )
        openCalendarItem.target = self
        menu.addItem(openCalendarItem)

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit NextUp",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - Menu Population

    private func populateScheduleItems(into menu: NSMenu, now: Date) {
        let schedule = EventFormatter.buildSchedule(
            events: calendarManager.events,
            now: now,
            hideDeclined: preferences.hideDeclinedEvents
        )
        currentSchedule = schedule

        if schedule.isEmpty {
            let emptyItem = NSMenuItem(title: "No upcoming events", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
            return
        }

        if let primaryOngoing = schedule.ongoing.first {
            addSectionHeader(EventFormatter.endingHeader(for: primaryOngoing, now: now), to: menu)
            for event in schedule.ongoing {
                let title = EventFormatter.formatOngoingRow(event: event, timeFormatter: timeFormatter)
                menu.addItem(makeEventMenuItem(title: title, event: event))
            }
        }

        if !schedule.todayAllDay.isEmpty || !schedule.todayUpcoming.isEmpty {
            addSectionHeader("Today", to: menu)
            for event in schedule.todayAllDay {
                let title = EventFormatter.formatUpcomingRow(event: event, timeFormatter: timeFormatter)
                menu.addItem(makeEventMenuItem(title: title, event: event))
            }
            for event in schedule.todayUpcoming {
                let title = EventFormatter.formatUpcomingRow(event: event, timeFormatter: timeFormatter)
                menu.addItem(makeEventMenuItem(title: title, event: event))
            }
        }

        if !schedule.tomorrowAllDay.isEmpty || !schedule.tomorrowTimed.isEmpty {
            addSectionHeader("Tomorrow", to: menu)
            for event in schedule.tomorrowAllDay {
                let title = EventFormatter.formatUpcomingRow(event: event, timeFormatter: timeFormatter)
                menu.addItem(makeEventMenuItem(title: title, event: event))
            }
            for event in schedule.tomorrowTimed {
                let title = EventFormatter.formatUpcomingRow(event: event, timeFormatter: timeFormatter)
                menu.addItem(makeEventMenuItem(title: title, event: event))
            }
        }
    }

    private func addSectionHeader(_ title: String, to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
    }

    private func makeEventMenuItem(title: String, event: CalendarEventItem) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(handleEventClick(_:)), keyEquivalent: "")
        item.target = self
        item.image = ColorBarIcon.makeBar(color: event.calendarColor, width: 6, height: 13)
        item.representedObject = event.startDate
        return item
    }

    // MARK: - Status Bar Updates

    private func updateStatusBar() {
        guard let button = statusItem.button else { return }
        let now = Date()

        guard calendarManager.authorizationState == .authorized else {
            button.image = ColorBarIcon.fallbackCalendarIcon()
            button.title = ""
            button.toolTip = "NextUp — Calendar access needed"
            return
        }

        let schedule = EventFormatter.buildSchedule(
            events: calendarManager.events,
            now: now,
            hideDeclined: preferences.hideDeclinedEvents
        )
        currentSchedule = schedule

        let display = EventFormatter.menuBarDisplay(
            schedule: schedule,
            now: now,
            maxTitleLength: preferences.maxMenuBarTitleLength
        )

        switch display {
        case .event(let text, _):
            button.image = ColorBarIcon.makeMenuBarPill()
            button.title = " \(text)"
            button.toolTip = text
        case .iconOnly:
            button.image = ColorBarIcon.fallbackCalendarIcon()
            button.title = ""
            button.toolTip = "NextUp — No more events today"
        }
    }

    private func bindUpdates() {
        calendarManager.$events
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusBar()
            }
            .store(in: &cancellables)

        calendarManager.$authorizationState
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusBar()
            }
            .store(in: &cancellables)

        preferences.$hideDeclinedEvents
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusBar()
            }
            .store(in: &cancellables)

        preferences.$maxMenuBarTitleLength
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateStatusBar()
            }
            .store(in: &cancellables)
    }

    private func scheduleMinuteAlignedUpdates() {
        alignmentTimer?.invalidate()
        minuteTimer?.invalidate()

        let now = Date()
        let nextMinute = ceil(now.timeIntervalSince1970 / 60.0) * 60.0 + 0.5
        let delay = max(0.5, nextMinute - now.timeIntervalSince1970)

        alignmentTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateStatusBar()
                let timer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.updateStatusBar()
                    }
                }
                timer.tolerance = 2.0
                self.minuteTimer = timer
            }
        }
        alignmentTimer?.tolerance = 1.0
    }

    // MARK: - Actions

    @objc private func handleEventClick(_ sender: NSMenuItem) {
        let date = (sender.representedObject as? Date) ?? Date()
        openCalendar(at: date)
    }

    @objc private func openDefaultCalendarApp() {
        openCalendar(at: nil)
    }

    private func openCalendar(at date: Date?) {
        switch preferences.defaultCalendarApp {
        case .apple:
            if let date {
                let url = URL(string: "calshow:\(date.timeIntervalSinceReferenceDate)")!
                NSWorkspace.shared.open(url)
            } else if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
                NSWorkspace.shared.openApplication(at: appURL, configuration: .init())
            } else {
                NSWorkspace.shared.open(URL(string: "calshow:")!)
            }

        case .notion:
            if let notionURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.cron.electron") {
                NSWorkspace.shared.openApplication(at: notionURL, configuration: .init())
            } else {
                let fallbackPath = URL(fileURLWithPath: "/Applications/Notion Calendar.app")
                if FileManager.default.fileExists(atPath: fallbackPath.path) {
                    NSWorkspace.shared.openApplication(at: fallbackPath, configuration: .init())
                } else {
                    NSWorkspace.shared.open(URL(string: "https://calendar.notion.so")!)
                }
            }

        case .googleWeb:
            if let date {
                let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
                if let y = comps.year, let m = comps.month, let d = comps.day {
                    let url = URL(string: "https://calendar.google.com/calendar/u/0/r/day/\(y)/\(m)/\(d)")!
                    NSWorkspace.shared.open(url)
                    return
                }
            }
            NSWorkspace.shared.open(URL(string: "https://calendar.google.com/calendar/u/0/r")!)
        }
    }

    @objc private func openSettings() {
        settingsController.show()
    }

    @objc private func requestCalendarAccess() {
        Task {
            await calendarManager.requestAccessIfNeeded()
        }
    }

    @objc private func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
