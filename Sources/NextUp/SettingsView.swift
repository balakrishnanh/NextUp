import AppKit
import NextUpCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var calendarManager: CalendarManager

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at Login", isOn: $preferences.launchAtLogin)

                if let error = preferences.launchAtLoginError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Picker("Open events in", selection: $preferences.defaultCalendarApp) {
                    ForEach(DefaultCalendarApp.allCases) { app in
                        Text(app.pickerLabel).tag(app)
                    }
                }

                Toggle("Hide declined events", isOn: $preferences.hideDeclinedEvents)

                Stepper(
                    "Max menu bar title length: \(preferences.maxMenuBarTitleLength) chars",
                    value: $preferences.maxMenuBarTitleLength,
                    in: 15...45,
                    step: 1
                )
            }

            Section("Calendars") {
                if calendarManager.authorizationState != .authorized {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Calendar access is required to list your calendars.")
                            .foregroundStyle(.secondary)
                        Button("Open Calendar Privacy Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } else if calendarManager.calendarGroups.isEmpty {
                    Text("No calendars found. Add an account in System Settings → Internet Accounts.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(calendarManager.calendarGroups) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.sourceTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            ForEach(group.calendars) { calendar in
                                Toggle(
                                    isOn: Binding(
                                        get: { preferences.isCalendarEnabled(calendar.id) },
                                        set: { preferences.setCalendarEnabled($0, for: calendar.id) }
                                    )
                                ) {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(
                                                Color(
                                                    red: calendar.color.red,
                                                    green: calendar.color.green,
                                                    blue: calendar.color.blue,
                                                    opacity: max(0.85, calendar.color.alpha)
                                                )
                                            )
                                            .frame(width: 9, height: 9)
                                        Text(calendar.title)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 480)
        .onAppear {
            preferences.refreshLaunchAtLoginStatus()
            calendarManager.refresh()
        }
    }
}

@MainActor
final class SettingsWindowController {
    private let preferences: Preferences
    private let calendarManager: CalendarManager
    private var window: NSWindow?

    init(preferences: Preferences, calendarManager: CalendarManager) {
        self.preferences = preferences
        self.calendarManager = calendarManager
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = SettingsView(preferences: preferences, calendarManager: calendarManager)
        let hostingController = NSHostingController(rootView: rootView)

        let window = NSWindow(contentViewController: hostingController)
        window.title = "NextUp Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()

        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
