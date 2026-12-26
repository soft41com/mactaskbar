import Foundation
import AppKit

// MARK: - App Categories (Windows 11 25H2 Start Menu Category View)

enum AppCategory: String, CaseIterable, Identifiable {
    case productivity = "Productivity"
    case internet = "Internet & Social"
    case developer = "Developer Tools"
    case creativity = "Creativity & Media"
    case utilities = "Utilities & Tools"
    case system = "System"
    case other = "Other Apps"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .productivity: return "doc.text.fill"
        case .internet: return "globe"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .creativity: return "paintbrush.fill"
        case .utilities: return "wrench.and.screwdriver.fill"
        case .system: return "gearshape.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }
}

// MARK: - Installed macOS App

struct InstalledApp: Identifiable, Hashable {
    let id: String // bundleIdentifier or path
    let name: String
    let bundleIdentifier: String
    let url: URL
    let category: AppCategory
    let version: String?

    var icon: NSImage {
        IconCache.shared.icon(for: url)
    }

    static func == (lhs: InstalledApp, rhs: InstalledApp) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - Running Window Snapshot

struct WindowInfoModel: Identifiable, Equatable {
    let id: CGWindowID
    let ownerPID: pid_t
    let ownerName: String
    let bundleIdentifier: String
    let title: String
    let bounds: CGRect
    let isMinimized: Bool
    let isOnScreen: Bool
    let axIndex: Int
    var thumbnail: NSImage?

    static func == (lhs: WindowInfoModel, rhs: WindowInfoModel) -> Bool {
        lhs.id == rhs.id &&
        lhs.title == rhs.title &&
        lhs.bounds == rhs.bounds &&
        lhs.isMinimized == rhs.isMinimized &&
        lhs.isOnScreen == rhs.isOnScreen
    }
}

// MARK: - Taskbar Entry (Pinned or Running App)

struct TaskbarAppItem: Identifiable, Equatable {
    let id: String // bundleID or bundleID#windowID when uncombined
    let bundleIdentifier: String
    let name: String
    let appURL: URL?
    let pid: pid_t?
    let isPinned: Bool
    let isRunning: Bool
    let isActive: Bool
    let isHidden: Bool
    let windowCount: Int
    let windowTitle: String? // used in Never-combine mode
    let specificWindowID: CGWindowID? // used in Never-combine mode
    let badgeCount: Int
    let needsAttention: Bool

    var icon: NSImage {
        if let url = appURL {
            return IconCache.shared.icon(for: url)
        }
        if let pid = pid,
           let running = NSRunningApplication(processIdentifier: pid),
           let icon = running.icon {
            return icon
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }
}

// MARK: - Recent File (Start Menu Recommended)

struct RecentFileItem: Identifiable, Hashable {
    let id: String
    let name: String
    let url: URL
    let modifiedDate: Date
    let isDirectory: Bool

    var icon: NSImage {
        IconCache.shared.icon(for: url)
    }

    var relativeTimeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: modifiedDate, relativeTo: Date())
    }
}

// MARK: - Notification Center & Widgets Data

struct MacBarNotification: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var appName: String
    var symbolName: String
    var title: String
    var body: String
    var timestamp: Date = Date()
    var isRead: Bool = false
}

struct TodoItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var isCompleted: Bool = false
}

struct WorldClockItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var city: String
    var timezoneID: String
}

struct WeatherInfo: Equatable {
    var city: String
    var temperatureC: Double
    var highC: Double
    var lowC: Double
    var conditionText: String
    var symbolName: String
    var windKmh: Double
    var humidity: Int
    var updatedAt: Date

    func formattedTemp(useCelsius: Bool) -> String {
        let val = useCelsius ? temperatureC : (temperatureC * 9 / 5 + 32)
        return "\(Int(round(val)))°"
    }

    func formattedHighLow(useCelsius: Bool) -> String {
        let h = useCelsius ? highC : (highC * 9 / 5 + 32)
        let l = useCelsius ? lowC : (lowC * 9 / 5 + 32)
        return "H:\(Int(round(h)))° L:\(Int(round(l)))°"
    }
}

struct AudioOutputDevice: Identifiable, Equatable {
    let id: UInt32
    let name: String
    let isDefault: Bool
}

struct InputSourceModel: Identifiable, Equatable {
    let id: String
    let localizedName: String
    let shortCode: String
    let isSelected: Bool
}

// MARK: - Thread-safe Icon Cache

final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 400
    }

    func icon(for url: URL) -> NSImage {
        let key = url.path as NSString
        if let existing = cache.object(forKey: key) {
            return existing
        }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        img.size = NSSize(width: 64, height: 64)
        cache.setObject(img, forKey: key)
        return img
    }
}
