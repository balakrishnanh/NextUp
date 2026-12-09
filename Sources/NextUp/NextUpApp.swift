import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var preferences: Preferences?
    private var calendarManager: CalendarManager?
    private var settingsController: SettingsWindowController?
    private var statusBarController: StatusBarController?

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let prefs = Preferences()
        let manager = CalendarManager(preferences: prefs)
        let settings = SettingsWindowController(preferences: prefs, calendarManager: manager)
        let status = StatusBarController(
            calendarManager: manager,
            preferences: prefs,
            settingsController: settings
        )

        self.preferences = prefs
        self.calendarManager = manager
        self.settingsController = settings
        self.statusBarController = status

        manager.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
