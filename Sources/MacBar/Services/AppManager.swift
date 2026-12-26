import Foundation
import AppKit
import Combine

@MainActor
final class AppManager: ObservableObject {
    static let shared = AppManager()

    @Published var installedApps: [InstalledApp] = []
    @Published var runningApps: [NSRunningApplication] = []
    @Published var activeBundleID: String = ""
    @Published var recentFiles: [RecentFileItem] = []
    @Published var recentlyLaunchedBundleIDs: [String] = []
    @Published var spotlightResults: [RecentFileItem] = []

    private var spotlightProcess: Process?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        refreshRunningApps()
        scanInstalledApps()
        refreshRecentFiles()
        observeWorkspace()
    }

    private func observeWorkspace() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        let notifications: [NSNotification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification
        ]

        for name in notifications {
            wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                Task { @MainActor in
                    guard let self = self else { return }
                    if name == NSWorkspace.didLaunchApplicationNotification,
                       let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                       let bid = app.bundleIdentifier,
                       bid != Bundle.main.bundleIdentifier {
                        self.recordRecentLaunch(bid)
                    }
                    self.refreshRunningApps()
                    WindowTracker.shared.refreshWindows()
                }
            }
        }
    }

    func refreshRunningApps() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications.filter { app in
            app.activationPolicy == .regular &&
            app.processIdentifier != myPID &&
            !(app.bundleIdentifier?.isEmpty ?? true)
        }
        self.runningApps = apps
        if let front = NSWorkspace.shared.frontmostApplication,
           front.processIdentifier != myPID,
           let bid = front.bundleIdentifier {
            self.activeBundleID = bid
        }
    }

    private func recordRecentLaunch(_ bundleID: String) {
        recentlyLaunchedBundleIDs.removeAll { $0 == bundleID }
        recentlyLaunchedBundleIDs.insert(bundleID, at: 0)
        if recentlyLaunchedBundleIDs.count > 12 {
            recentlyLaunchedBundleIDs = Array(recentlyLaunchedBundleIDs.prefix(12))
        }
    }

    // MARK: - Build Taskbar Items (Respecting Combine Mode & Pinning)

    func taskbarItems(
        settings: MacBarSettingsData,
        windowsByBundle: [String: [WindowInfoModel]],
        screenFrame: CGRect? = nil,
        isPrimaryScreen: Bool = true
    ) -> [TaskbarAppItem] {
        var result: [TaskbarAppItem] = []
        let runningByBundle = Dictionary(grouping: runningApps, by: { $0.bundleIdentifier ?? "" })

        // Determine effective combine mode
        let totalWindowCount = runningApps.reduce(0) { acc, app in
            let bid = app.bundleIdentifier ?? ""
            return acc + max(1, windowsByBundle[bid]?.count ?? 0)
        }
        let shouldUncombine: Bool
        switch settings.combineButtons {
        case .always:
            shouldUncombine = false
        case .never:
            shouldUncombine = true
        case .whenFull:
            shouldUncombine = totalWindowCount <= 7
        }

        // Helper to filter windows by multi-monitor setting
        func windowsForScreen(bundleID: String) -> [WindowInfoModel] {
            let all = windowsByBundle[bundleID] ?? []
            guard let sFrame = screenFrame, settings.showOnAllDisplays else { return all }
            switch settings.multiMonitorMode {
            case .allTaskbars:
                return all
            case .mainAndWhereOpen:
                if isPrimaryScreen { return all }
                return all.filter { $0.bounds.intersects(sFrame) }
            case .whereOpenOnly:
                return all.filter { $0.bounds.intersects(sFrame) }
            }
        }

        var handledBundles = Set<String>()

        // 1. Pinned apps first (in pinned order)
        for bid in settings.pinnedTaskbarApps {
            handledBundles.insert(bid)
            let running = runningByBundle[bid]?.first
            let installed = installedApp(for: bid)
            let appURL = running?.bundleURL ?? installed?.url ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid)
            let appName = running?.localizedName ?? installed?.name ?? bid.components(separatedBy: ".").last ?? bid
            let wins = windowsForScreen(bundleID: bid)

            if !isPrimaryScreen && settings.multiMonitorMode == .whereOpenOnly && wins.isEmpty {
                continue
            }

            if let running = running, shouldUncombine && !wins.isEmpty {
                let activeWinID = WindowTracker.shared.activeWindowID
                for w in wins {
                    let isWinActive = (activeBundleID == bid) && (activeWinID == nil || activeWinID == w.id) && !w.isMinimized && !running.isHidden
                    result.append(TaskbarAppItem(
                        id: "\(bid)#\(w.id)",
                        bundleIdentifier: bid,
                        name: appName,
                        appURL: appURL,
                        pid: running.processIdentifier,
                        isPinned: true,
                        isRunning: true,
                        isActive: isWinActive,
                        isHidden: running.isHidden || w.isMinimized,
                        windowCount: wins.count,
                        windowTitle: w.title.isEmpty ? appName : w.title,
                        specificWindowID: w.id,
                        badgeCount: 0,
                        needsAttention: false
                    ))
                }
            } else {
                result.append(TaskbarAppItem(
                    id: bid,
                    bundleIdentifier: bid,
                    name: appName,
                    appURL: appURL,
                    pid: running?.processIdentifier,
                    isPinned: true,
                    isRunning: running != nil,
                    isActive: activeBundleID == bid && running != nil,
                    isHidden: running?.isHidden ?? false,
                    windowCount: running != nil ? max(1, wins.count) : 0,
                    windowTitle: shouldUncombine && running != nil ? (wins.first?.title ?? appName) : nil,
                    specificWindowID: nil,
                    badgeCount: 0,
                    needsAttention: false
                ))
            }
        }

        // 2. Unpinned running apps
        for app in runningApps {
            guard let bid = app.bundleIdentifier, !handledBundles.contains(bid) else { continue }
            handledBundles.insert(bid)
            let wins = windowsForScreen(bundleID: bid)
            if !isPrimaryScreen && settings.multiMonitorMode != .allTaskbars && wins.isEmpty {
                continue
            }

            let appName = app.localizedName ?? bid
            if shouldUncombine && !wins.isEmpty {
                let activeWinID = WindowTracker.shared.activeWindowID
                for w in wins {
                    let isWinActive = (activeBundleID == bid) && (activeWinID == nil || activeWinID == w.id) && !w.isMinimized && !app.isHidden
                    result.append(TaskbarAppItem(
                        id: "\(bid)#\(w.id)",
                        bundleIdentifier: bid,
                        name: appName,
                        appURL: app.bundleURL,
                        pid: app.processIdentifier,
                        isPinned: false,
                        isRunning: true,
                        isActive: isWinActive,
                        isHidden: app.isHidden || w.isMinimized,
                        windowCount: wins.count,
                        windowTitle: w.title.isEmpty ? appName : w.title,
                        specificWindowID: w.id,
                        badgeCount: 0,
                        needsAttention: false
                    ))
                }
            } else {
                result.append(TaskbarAppItem(
                    id: bid,
                    bundleIdentifier: bid,
                    name: appName,
                    appURL: app.bundleURL,
                    pid: app.processIdentifier,
                    isPinned: false,
                    isRunning: true,
                    isActive: activeBundleID == bid,
                    isHidden: app.isHidden,
                    windowCount: max(1, wins.count),
                    windowTitle: shouldUncombine ? (wins.first?.title ?? appName) : nil,
                    specificWindowID: nil,
                    badgeCount: 0,
                    needsAttention: false
                ))
            }
        }

        return result
    }

    func installedApp(for bundleID: String) -> InstalledApp? {
        if let found = installedApps.first(where: { $0.bundleIdentifier == bundleID }) {
            return found
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let bundle = Bundle(url: url)
            let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            return InstalledApp(
                id: bundleID,
                name: name,
                bundleIdentifier: bundleID,
                url: url,
                category: Self.classifyApp(bundleID: bundleID, name: name, url: url),
                version: bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            )
        }
        return nil
    }

    // MARK: - Scan Installed macOS Applications

    func scanInstalledApps() {
        Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var searchDirs: [URL] = [
                URL(fileURLWithPath: "/Applications"),
                URL(fileURLWithPath: "/System/Applications"),
                URL(fileURLWithPath: "/System/Applications/Utilities"),
                URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"),
                fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
            ]

            // Add subfolders inside /Applications (1 level deep)
            if let topItems = try? fm.contentsOfDirectory(at: URL(fileURLWithPath: "/Applications"), includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
                for item in topItems where item.pathExtension != "app" {
                    var isDir: ObjCBool = false
                    if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                        searchDirs.append(item)
                    }
                }
            }

            var seenBundleIDs = Set<String>()
            var apps: [InstalledApp] = []

            func addApp(at url: URL) {
                guard url.pathExtension == "app" else { return }
                let bundle = Bundle(url: url)
                let bid = bundle?.bundleIdentifier ?? url.path
                guard !seenBundleIDs.contains(bid) else { return }
                seenBundleIDs.insert(bid)

                let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? url.deletingPathExtension().lastPathComponent
                let version = bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                let category = AppManager.classifyApp(bundleID: bid, name: name, url: url)

                apps.append(InstalledApp(
                    id: bid,
                    name: name,
                    bundleIdentifier: bid,
                    url: url,
                    category: category,
                    version: version
                ))
            }

            for dir in searchDirs {
                if dir.pathExtension == "app" {
                    addApp(at: dir)
                    continue
                }
                guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
                for item in items where item.pathExtension == "app" {
                    addApp(at: item)
                }
            }

            apps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            let finalApps = apps
            await MainActor.run {
                self.installedApps = finalApps
            }
        }
    }

    nonisolated static func classifyApp(bundleID: String, name: String, url: URL) -> AppCategory {
        let lower = (bundleID + " " + name).lowercased()
        let path = url.path.lowercased()

        if path.contains("/utilities/") || lower.contains("terminal") || lower.contains("activity") || lower.contains("disk utility") || lower.contains("console") || lower.contains("calculator") || lower.contains("screenshot") || lower.contains("keychain") || lower.contains("archive") {
            return .utilities
        }
        if lower.contains("xcode") || lower.contains("vscode") || lower.contains("code") || lower.contains("cursor") || lower.contains("jetbrains") || lower.contains("docker") || lower.contains("iterm") || lower.contains("warp") || lower.contains("github") || lower.contains("postman") || lower.contains("sublime") || lower.contains("simulator") || lower.contains("android") || lower.contains("antigravity") {
            return .developer
        }
        if lower.contains("safari") || lower.contains("chrome") || lower.contains("firefox") || lower.contains("edge") || lower.contains("arc") || lower.contains("brave") || lower.contains("mail") || lower.contains("slack") || lower.contains("discord") || lower.contains("teams") || lower.contains("zoom") || lower.contains("messages") || lower.contains("facetime") || lower.contains("whatsapp") || lower.contains("telegram") {
            return .internet
        }
        if lower.contains("notes") || lower.contains("pages") || lower.contains("numbers") || lower.contains("keynote") || lower.contains("word") || lower.contains("excel") || lower.contains("powerpoint") || lower.contains("notion") || lower.contains("obsidian") || lower.contains("calendar") || lower.contains("ical") || lower.contains("reminders") || lower.contains("freeform") || lower.contains("preview") || lower.contains("contacts") {
            return .productivity
        }
        if lower.contains("photos") || lower.contains("music") || lower.contains("spotify") || lower.contains("figma") || lower.contains("photoshop") || lower.contains("illustrator") || lower.contains("blender") || lower.contains("garageband") || lower.contains("logic") || lower.contains("final cut") || lower.contains("imovie") || lower.contains("quicktime") || lower.contains("vlc") || lower.contains("tv") || lower.contains("podcasts") || lower.contains("books") || lower.contains("steam") {
            return .creativity
        }
        if lower.contains("finder") || lower.contains("systempreferences") || lower.contains("systemsettings") || lower.contains("appstore") || lower.contains("time machine") || lower.contains("siri") || lower.contains("launchpad") || lower.contains("mission control") || lower.contains("font book") {
            return .system
        }
        return .other
    }

    // MARK: - App Actions (Click, Launch, Toggle Minimize, Quit, End Task, File Drop)

    func handleTaskbarAppClick(_ item: TaskbarAppItem, shiftPressed: Bool = false) {
        if shiftPressed {
            openNewWindow(for: item.bundleIdentifier, appURL: item.appURL)
            return
        }

        // If uncombined mode targets a specific window
        if let wid = item.specificWindowID, let pid = item.pid {
            let tracker = WindowTracker.shared
            if activeBundleID == item.bundleIdentifier && tracker.activeWindowID == wid && !item.isHidden {
                // Windows 11 behavior: clicking the ALREADY-active specific window minimizes ONLY that window
                tracker.minimizeWindow(windowID: wid, pid: pid)
            } else {
                // Bring THIS exact window to the front and activate it!
                tracker.focusWindow(windowID: wid, pid: pid)
            }
            return
        }

        if let pid = item.pid, let running = NSRunningApplication(processIdentifier: pid) {
            if activeBundleID == item.bundleIdentifier && !running.isHidden {
                // Windows 11 behavior: clicking active taskbar icon minimizes/hides it
                if item.bundleIdentifier == "com.apple.finder" {
                    WindowTracker.shared.minimizeAllWindows(for: pid)
                } else {
                    running.hide()
                }
            } else {
                // Restore & activate
                WindowTracker.shared.unminimizeWindows(for: pid)
                running.unhide()
                running.activate(options: [.activateAllWindows])
                // If app has no open windows (like Finder), reopen it
                if let url = item.appURL {
                    let wins = WindowTracker.shared.windows(for: item.bundleIdentifier)
                    if wins.isEmpty {
                        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                    }
                }
            }
        } else {
            launchApp(bundleID: item.bundleIdentifier, url: item.appURL)
        }
    }

    func launchApp(bundleID: String, url: URL? = nil) {
        let targetURL = url ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        guard let appURL = targetURL else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        recordRecentLaunch(bundleID)
    }

    func openNewWindow(for bundleID: String, appURL: URL? = nil) {
        if bundleID == "com.apple.finder" {
            let script = NSAppleScript(source: "tell application \"Finder\" to make new Finder window\ntell application \"Finder\" to activate")
            script?.executeAndReturnError(nil)
            return
        }
        if bundleID == "com.apple.Terminal" {
            let script = NSAppleScript(source: "tell application \"Terminal\" to do script \"\"\ntell application \"Terminal\" to activate")
            script?.executeAndReturnError(nil)
            return
        }
        if let url = appURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            config.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: config)
        }
    }

    func openFiles(_ fileURLs: [URL], withApp bundleID: String, appURL: URL?) {
        guard !fileURLs.isEmpty else { return }
        if let targetApp = appURL ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.open(fileURLs, withApplicationAt: targetApp, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    func quitApp(bundleID: String) {
        if let running = runningApps.first(where: { $0.bundleIdentifier == bundleID }) {
            running.terminate()
        }
    }

    func forceQuitApp(bundleID: String) {
        if let running = runningApps.first(where: { $0.bundleIdentifier == bundleID }) {
            running.forceTerminate()
        }
    }

    func hideApp(bundleID: String) {
        if let running = runningApps.first(where: { $0.bundleIdentifier == bundleID }) {
            running.hide()
        }
    }

    func revealInFinder(url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    // MARK: - Recent Files Scanning (Start Menu Recommended)

    func refreshRecentFiles() {
        guard SettingsStore.shared.data.trackRecentFiles else {
            recentFiles = []
            return
        }
        Task.detached(priority: .utility) {
            let fm = FileManager.default
            let home = fm.homeDirectoryForCurrentUser
            let folders = [
                home.appendingPathComponent("Desktop"),
                home.appendingPathComponent("Documents"),
                home.appendingPathComponent("Downloads")
            ]

            var collected: [RecentFileItem] = []
            for folder in folders {
                guard let items = try? fm.contentsOfDirectory(
                    at: folder,
                    includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }

                for url in items {
                    let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey])
                    let date = vals?.contentModificationDate ?? Date.distantPast
                    let isDir = vals?.isDirectory ?? false
                    collected.append(RecentFileItem(
                        id: url.path,
                        name: url.lastPathComponent,
                        url: url,
                        modifiedDate: date,
                        isDirectory: isDir
                    ))
                }
            }

            collected.sort { $0.modifiedDate > $1.modifiedDate }
            let top = Array(collected.prefix(16))
            await MainActor.run {
                self.recentFiles = top
            }
        }
    }

    // MARK: - Spotlight File Search (`mdfind`)

    func searchSpotlight(query: String) {
        spotlightProcess?.terminate()
        spotlightProcess = nil

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            spotlightResults = []
            return
        }

        let safeQuery = trimmed.replacingOccurrences(of: "\"", with: "")
        let home = FileManager.default.homeDirectoryForCurrentUser.path

        Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
            proc.arguments = ["-onlyin", home, "kMDItemFSName == '*\(safeQuery)*'cd"]
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = Pipe()

            await MainActor.run {
                self.spotlightProcess = proc
            }

            do {
                try proc.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                guard let output = String(data: data, encoding: .utf8) else { return }
                let lines = output.split(separator: "\n").prefix(20)
                let fm = FileManager.default
                var found: [RecentFileItem] = []
                for line in lines {
                    let path = String(line)
                    if path.contains("/Library/") || path.contains("/.") { continue }
                    let url = URL(fileURLWithPath: path)
                    var isDir: ObjCBool = false
                    guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }
                    let attrs = try? fm.attributesOfItem(atPath: path)
                    let modDate = (attrs?[.modificationDate] as? Date) ?? Date()
                    found.append(RecentFileItem(
                        id: path,
                        name: url.lastPathComponent,
                        url: url,
                        modifiedDate: modDate,
                        isDirectory: isDir.boolValue
                    ))
                }
                let finalFound = found
                await MainActor.run {
                    self.spotlightResults = finalFound
                }
            } catch {
                // Ignore cancelled search
            }
        }
    }

    // MARK: - Quick Math Evaluator (Windows 11 Search Calculator)

    func evaluateMathExpression(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return nil }
        let allowed = CharacterSet(charactersIn: "0123456789+-*/().% ")
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        guard trimmed.contains(where: { "+-*/".contains($0) }) else { return nil }
        guard trimmed.contains(where: { $0.isNumber }) else { return nil }

        // Avoid trailing operator crash in NSExpression
        let lastChar = trimmed.last ?? " "
        if "+-*/(".contains(lastChar) { return nil }

        let expr = NSExpression(format: trimmed)
        if let num = expr.expressionValue(with: nil, context: nil) as? NSNumber {
            let d = num.doubleValue
            if d.isFinite {
                if d.truncatingRemainder(dividingBy: 1) == 0 && abs(d) < 1e12 {
                    return String(format: "%.0f", d)
                }
                return String(format: "%.4g", d)
            }
        }
        return nil
    }
}
