import Combine
import Foundation
import ServiceManagement

enum DefaultCalendarApp: String, CaseIterable, Identifiable {
    case apple
    case notion
    case googleWeb

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .apple: return "Apple Calendar"
        case .notion: return "Notion Calendar"
        case .googleWeb: return "Google Calendar"
        }
    }

    var pickerLabel: String {
        switch self {
        case .apple: return "Apple Calendar"
        case .notion: return "Notion Calendar"
        case .googleWeb: return "Google Calendar (Web)"
        }
    }
}

@MainActor
final class Preferences: ObservableObject {
    private enum Keys {
        static let excludedCalendarIDs = "excludedCalendarIDs"
        static let defaultCalendarApp = "defaultCalendarApp"
        static let hideDeclinedEvents = "hideDeclinedEvents"
        static let maxMenuBarTitleLength = "maxMenuBarTitleLength"
    }

    private let defaults: UserDefaults

    @Published var excludedCalendarIDs: Set<String> {
        didSet {
            defaults.set(Array(excludedCalendarIDs), forKey: Keys.excludedCalendarIDs)
        }
    }

    @Published var defaultCalendarApp: DefaultCalendarApp {
        didSet {
            defaults.set(defaultCalendarApp.rawValue, forKey: Keys.defaultCalendarApp)
        }
    }

    @Published var hideDeclinedEvents: Bool {
        didSet {
            defaults.set(hideDeclinedEvents, forKey: Keys.hideDeclinedEvents)
        }
    }

    @Published var maxMenuBarTitleLength: Int {
        didSet {
            let clamped = min(max(maxMenuBarTitleLength, 15), 45)
            if clamped != maxMenuBarTitleLength {
                maxMenuBarTitleLength = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.maxMenuBarTitleLength)
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            guard !isSyncingLaunchAtLogin else { return }
            updateLaunchAtLogin(enabled: launchAtLogin)
        }
    }

    @Published var launchAtLoginError: String?

    private var isSyncingLaunchAtLogin = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedExcluded = defaults.stringArray(forKey: Keys.excludedCalendarIDs) ?? []
        self.excludedCalendarIDs = Set(storedExcluded)

        if let rawApp = defaults.string(forKey: Keys.defaultCalendarApp),
           let app = DefaultCalendarApp(rawValue: rawApp) {
            self.defaultCalendarApp = app
        } else {
            self.defaultCalendarApp = .apple
        }

        if defaults.object(forKey: Keys.hideDeclinedEvents) != nil {
            self.hideDeclinedEvents = defaults.bool(forKey: Keys.hideDeclinedEvents)
        } else {
            self.hideDeclinedEvents = true
        }

        let storedMaxLen = defaults.integer(forKey: Keys.maxMenuBarTitleLength)
        self.maxMenuBarTitleLength = storedMaxLen > 0 ? min(max(storedMaxLen, 15), 45) : 25

        let status = SMAppService.mainApp.status
        self.launchAtLogin = (status == .enabled || status == .requiresApproval)
    }

    func isCalendarEnabled(_ calendarID: String) -> Bool {
        !excludedCalendarIDs.contains(calendarID)
    }

    func setCalendarEnabled(_ enabled: Bool, for calendarID: String) {
        if enabled {
            excludedCalendarIDs.remove(calendarID)
        } else {
            excludedCalendarIDs.insert(calendarID)
        }
    }

    func refreshLaunchAtLoginStatus() {
        isSyncingLaunchAtLogin = true
        defer { isSyncingLaunchAtLogin = false }
        let status = SMAppService.mainApp.status
        launchAtLogin = (status == .enabled || status == .requiresApproval)
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        launchAtLoginError = nil
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled || SMAppService.mainApp.status == .requiresApproval {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            launchAtLoginError = "Run NextUp from /Applications to enable Launch at Login."
            isSyncingLaunchAtLogin = true
            let status = SMAppService.mainApp.status
            launchAtLogin = (status == .enabled || status == .requiresApproval)
            isSyncingLaunchAtLogin = false
        }
    }
}
