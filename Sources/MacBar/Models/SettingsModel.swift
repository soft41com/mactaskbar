import Foundation
import SwiftUI
import AppKit

// MARK: - Taskbar Enums (1-to-1 Windows 11 24H2/25H2 Options)

enum TaskbarPosition: String, Codable, CaseIterable, Identifiable {
    case bottom = "Bottom"
    case top = "Top"
    case left = "Left"
    case right = "Right"

    var id: String { rawValue }
    var isVertical: Bool { self == .left || self == .right }
}

enum TaskbarAlignment: String, Codable, CaseIterable, Identifiable {
    case center = "Center"
    case left = "Left"

    var id: String { rawValue }
}

enum TaskbarSize: String, Codable, CaseIterable, Identifiable {
    case compact = "Compact (Small)"
    case normal = "Normal"
    case large = "Large"

    var id: String { rawValue }

    var barThickness: CGFloat {
        switch self {
        case .compact: return 40
        case .normal: return 48
        case .large: return 56
        }
    }

    var iconSize: CGFloat {
        switch self {
        case .compact: return 20
        case .normal: return 24
        case .large: return 28
        }
    }

    var buttonSize: CGFloat {
        switch self {
        case .compact: return 34
        case .normal: return 40
        case .large: return 46
        }
    }
}

enum SearchBarStyle: String, Codable, CaseIterable, Identifiable {
    case searchBox = "Search box"
    case iconAndLabel = "Search icon and label"
    case iconOnly = "Search icon only"
    case hidden = "Hide"

    var id: String { rawValue }
}

enum CombineButtonsMode: String, Codable, CaseIterable, Identifiable {
    case always = "Always"
    case whenFull = "When taskbar is full"
    case never = "Never"

    var id: String { rawValue }
}

enum MultiMonitorButtonMode: String, Codable, CaseIterable, Identifiable {
    case allTaskbars = "All taskbars"
    case mainAndWhereOpen = "Main taskbar and taskbar where window is open"
    case whereOpenOnly = "Taskbar where window is open"

    var id: String { rawValue }
}

enum AllAppsLayoutStyle: String, Codable, CaseIterable, Identifiable {
    case category = "Category"
    case grid = "Grid"
    case list = "List"

    var id: String { rawValue }
}

enum StartMenuSize: String, Codable, CaseIterable, Identifiable {
    case small = "Small"
    case normal = "Default"
    case large = "Large"

    var id: String { rawValue }

    var dimensions: CGSize {
        switch self {
        case .small: return CGSize(width: 560, height: 600)
        case .normal: return CGSize(width: 640, height: 680)
        case .large: return CGSize(width: 740, height: 740)
        }
    }
}

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }
}

enum QuickSettingTileID: String, Codable, CaseIterable, Identifiable {
    case wifi = "wifi"
    case bluetooth = "bluetooth"
    case focusDND = "focusDND"
    case darkMode = "darkMode"
    case batterySaver = "batterySaver"
    case keepAwake = "keepAwake"
    case screenshot = "screenshot"
    case lockScreen = "lockScreen"
    case accessibility = "accessibility"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi: return "Wi-Fi"
        case .bluetooth: return "Bluetooth"
        case .focusDND: return "Do Not Disturb"
        case .darkMode: return "Dark Mode"
        case .batterySaver: return "Battery Info"
        case .keepAwake: return "Keep Awake"
        case .screenshot: return "Snipping Tool"
        case .lockScreen: return "Lock Screen"
        case .accessibility: return "Accessibility"
        }
    }

    var symbolName: String {
        switch self {
        case .wifi: return "wifi"
        case .bluetooth: return "dot.radiowaves.left.and.right"
        case .focusDND: return "moon.fill"
        case .darkMode: return "circle.lefthalf.filled"
        case .batterySaver: return "leaf.fill"
        case .keepAwake: return "cup.and.saucer.fill"
        case .screenshot: return "scissors"
        case .lockScreen: return "lock.fill"
        case .accessibility: return "accessibility"
        }
    }
}

enum WidgetCardID: String, Codable, CaseIterable, Identifiable {
    case weather = "weather"
    case systemMonitor = "systemMonitor"
    case calendar = "calendar"
    case todo = "todo"
    case notes = "notes"
    case worldClock = "worldClock"
    case quickFolders = "quickFolders"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weather: return "Weather"
        case .systemMonitor: return "System Monitor"
        case .calendar: return "Calendar"
        case .todo: return "To Do"
        case .notes: return "Sticky Notes"
        case .worldClock: return "World Clock"
        case .quickFolders: return "Quick Access"
        }
    }
}

struct AccentColorOption: Identifiable, Hashable {
    let id: String
    let name: String
    let hex: String

    var color: Color { Color(hex: hex) }

    static let presets: [AccentColorOption] = [
        AccentColorOption(id: "winBlue", name: "Windows Blue", hex: "#0078D4"),
        AccentColorOption(id: "skyBlue", name: "Sky Fluent", hex: "#60CDFF"),
        AccentColorOption(id: "iris", name: "Iris Purple", hex: "#744DA9"),
        AccentColorOption(id: "teal", name: "Ocean Teal", hex: "#038387"),
        AccentColorOption(id: "emerald", name: "Mint Emerald", hex: "#10893E"),
        AccentColorOption(id: "rose", name: "Fluent Rose", hex: "#E3008C"),
        AccentColorOption(id: "coral", name: "Warm Coral", hex: "#E74856"),
        AccentColorOption(id: "amber", name: "Gold Amber", hex: "#FFB900"),
        AccentColorOption(id: "slate", name: "Storm Slate", hex: "#68768A")
    ]
}

// MARK: - Persisted Settings Struct

struct MacBarSettingsData: Codable {
    // Taskbar items
    var searchStyle: SearchBarStyle = .searchBox
    var showTaskView: Bool = true
    var showWidgets: Bool = true

    // System tray
    var showTrayOverflow: Bool = true
    var showInputIndicator: Bool = true
    var showQuickSettings: Bool = true
    var showClockSeconds: Bool = false
    var use24HourClock: Bool = true
    var showDesktopSliver: Bool = true
    var showNotificationCount: Bool = true

    // Taskbar behaviors
    var position: TaskbarPosition = .bottom
    var alignment: TaskbarAlignment = .center
    var size: TaskbarSize = .normal
    var autoHide: Bool = false
    var combineButtons: CombineButtonsMode = .always
    var showBadges: Bool = true
    var showFlashOnAttention: Bool = true
    var enableHoverPreviews: Bool = true
    var showOnAllDisplays: Bool = true
    var multiMonitorMode: MultiMonitorButtonMode = .allTaskbars
    var taskViewUsesNativeMissionControl: Bool = false

    // Start Menu (Win 11 25H2)
    var showStartPinned: Bool = true
    var showStartRecommended: Bool = true
    var showStartAllApps: Bool = true
    var allAppsLayout: AllAppsLayoutStyle = .category
    var startMenuSize: StartMenuSize = .normal
    var showUserProfileInStart: Bool = true
    var showQuickFoldersInStart: Bool = true
    var trackRecentFiles: Bool = true

    // Personalization
    var themeMode: ThemeMode = .system
    var accentColorHex: String = "#0078D4"
    var showAccentOnTaskbar: Bool = false
    var transparencyIntensity: Double = 0.85

    // Pinned items (bundle identifiers or app paths)
    var pinnedTaskbarApps: [String] = [
        "com.apple.finder",
        "com.apple.Safari",
        "com.apple.Terminal",
        "com.apple.Notes",
        "com.apple.systempreferences"
    ]
    var pinnedStartApps: [String] = [
        "com.apple.finder",
        "com.apple.Safari",
        "com.apple.mail",
        "com.apple.iCal",
        "com.apple.Notes",
        "com.apple.Terminal",
        "com.apple.systempreferences",
        "com.apple.ActivityMonitor",
        "com.apple.calculator",
        "com.apple.Photos",
        "com.apple.Music",
        "com.apple.AppStore"
    ]

    // Quick Settings customization
    var activeQuickTiles: [QuickSettingTileID] = [
        .wifi, .bluetooth, .focusDND, .darkMode, .keepAwake, .screenshot
    ]

    // Widgets customization
    var enabledWidgets: [WidgetCardID] = [
        .weather, .systemMonitor, .todo, .notes, .worldClock, .quickFolders
    ]
    var weatherCity: String = "Istanbul"
    var weatherLatitude: Double = 41.0082
    var weatherLongitude: Double = 28.9784
    var useCelsius: Bool = true
    var widgetsExpanded: Bool = false
    var stickyNoteText: String = "Welcome to MacBar!\n• Right-click the Start button for Win+X Quick Menu\n• Right-click any taskbar app for Jump Lists\n• Hover running apps for live window previews"
    var todoItems: [TodoItem] = [
        TodoItem(title: "Explore Windows 11 Taskbar settings", isCompleted: false),
        TodoItem(title: "Try Focus Sessions in Calendar flyout", isCompleted: false),
        TodoItem(title: "Pin your favorite macOS apps", isCompleted: false)
    ]
    var worldClocks: [WorldClockItem] = [
        WorldClockItem(city: "New York", timezoneID: "America/New_York"),
        WorldClockItem(city: "London", timezoneID: "Europe/London"),
        WorldClockItem(city: "Tokyo", timezoneID: "Asia/Tokyo")
    ]

    // macOS integration
    var enableGlobalHotkeys: Bool = true
    var focusDurationMinutes: Int = 30
}

// MARK: - Settings Observable Store

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var data: MacBarSettingsData {
        didSet {
            save()
            NotificationCenter.default.post(name: .macBarSettingsChanged, object: nil)
        }
    }

    private let fileURL: URL

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("MacBar", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("settings.json")

        if let raw = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(MacBarSettingsData.self, from: raw) {
            self.data = decoded
        } else {
            self.data = MacBarSettingsData()
        }
    }

    func save() {
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: fileURL, options: .atomic)
        }
    }

    func resetToDefaults() {
        data = MacBarSettingsData()
    }

    var accentColor: Color {
        Color(hex: data.accentColorHex)
    }

    var resolvedColorScheme: ColorScheme? {
        switch data.themeMode {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    var isDarkModeActive: Bool {
        switch data.themeMode {
        case .dark: return true
        case .light: return false
        case .system:
            let match = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua
        }
    }

    func togglePinTaskbar(_ bundleID: String) {
        if let idx = data.pinnedTaskbarApps.firstIndex(of: bundleID) {
            data.pinnedTaskbarApps.remove(at: idx)
        } else {
            data.pinnedTaskbarApps.append(bundleID)
        }
    }

    func isPinnedToTaskbar(_ bundleID: String) -> Bool {
        data.pinnedTaskbarApps.contains(bundleID)
    }

    func togglePinStart(_ bundleID: String) {
        if let idx = data.pinnedStartApps.firstIndex(of: bundleID) {
            data.pinnedStartApps.remove(at: idx)
        } else {
            data.pinnedStartApps.append(bundleID)
        }
    }

    func isPinnedToStart(_ bundleID: String) -> Bool {
        data.pinnedStartApps.contains(bundleID)
    }

    func movePinnedTaskbarApp(from source: IndexSet, to destination: Int) {
        data.pinnedTaskbarApps.move(fromOffsets: source, toOffset: destination)
    }

    func reorderPinnedTaskbar(draggedID: String, targetID: String) {
        guard draggedID != targetID,
              let fromIdx = data.pinnedTaskbarApps.firstIndex(of: draggedID),
              let toIdx = data.pinnedTaskbarApps.firstIndex(of: targetID) else { return }
        let item = data.pinnedTaskbarApps.remove(at: fromIdx)
        data.pinnedTaskbarApps.insert(item, at: toIdx)
    }
}

extension Notification.Name {
    static let macBarSettingsChanged = Notification.Name("MacBarSettingsChanged")
    static let macBarToggleFlyout = Notification.Name("MacBarToggleFlyout")
    static let macBarCloseAllFlyouts = Notification.Name("MacBarCloseAllFlyouts")
    static let macBarOpenSettings = Notification.Name("MacBarOpenSettings")
    static let macBarOpenRunDialog = Notification.Name("MacBarOpenRunDialog")
    static let macBarOpenTaskView = Notification.Name("MacBarOpenTaskView")
}

// MARK: - Color Hex Helper

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (0, 120, 212)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
