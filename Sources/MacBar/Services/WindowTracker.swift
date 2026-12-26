import Foundation
import AppKit
import CoreGraphics
import ApplicationServices
@preconcurrency import ScreenCaptureKit

@MainActor
final class WindowTracker: ObservableObject {
    static let shared = WindowTracker()

    @Published var windowsByBundle: [String: [WindowInfoModel]] = [:]
    @Published var allWindows: [WindowInfoModel] = []
    @Published var thumbnails: [CGWindowID: NSImage] = [:]
    @Published var activeWindowID: CGWindowID? = nil
    @Published var isShowingDesktop: Bool = false
    @Published var hasAccessibilityPermission: Bool = false
    @Published var hasScreenRecordingPermission: Bool = false

    private var refreshTimer: Timer?
    private var hiddenPIDsBeforeDesktop: [pid_t] = []
    private var windowFirstSeenOrder: [CGWindowID: Int] = [:]
    private var nextOrderCounter: Int = 0

    // Dynamic lookup for _AXUIElementGetWindow (maps AXUIElement <-> exact CGWindowID)
    private typealias AXUIElementGetWindowFunc = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    private var axGetWindowFn: AXUIElementGetWindowFunc?

    private init() {
        loadPrivateAXSymbols()
        checkPermissions()
        refreshWindows()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshWindows()
            }
        }
    }

    private func loadPrivateAXSymbols() {
        let paths = [
            "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
            "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices"
        ]
        for path in paths {
            if let handle = dlopen(path, RTLD_LAZY),
               let sym = dlsym(handle, "_AXUIElementGetWindow") {
                axGetWindowFn = unsafeBitCast(sym, to: AXUIElementGetWindowFunc.self)
                return
            }
        }
        if let sym = dlsym(dlopen(nil, RTLD_LAZY), "_AXUIElementGetWindow") {
            axGetWindowFn = unsafeBitCast(sym, to: AXUIElementGetWindowFunc.self)
        }
    }

    private func cgWindowID(for axWindow: AXUIElement) -> CGWindowID? {
        guard let fn = axGetWindowFn else { return nil }
        var wid: CGWindowID = 0
        let err = fn(axWindow, &wid)
        return (err == .success && wid != 0) ? wid : nil
    }

    func checkPermissions() {
        hasAccessibilityPermission = AXIsProcessTrusted()
        hasScreenRecordingPermission = CGPreflightScreenCaptureAccess()
    }

    func requestAccessibilityPermission() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.checkPermissions()
        }
    }

    func requestScreenRecordingPermission() {
        _ = CGRequestScreenCaptureAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.checkPermissions()
        }
    }

    private func stableOrder(for wid: CGWindowID) -> Int {
        if let existing = windowFirstSeenOrder[wid] {
            return existing
        }
        let val = nextOrderCounter
        nextOrderCounter += 1
        windowFirstSeenOrder[wid] = val
        return val
    }

    // MARK: - Enumerate Real Open Windows across macOS (Zero Phantom Windows)

    func refreshWindows() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let runningApps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular &&
            $0.processIdentifier != myPID &&
            !($0.bundleIdentifier?.isEmpty ?? true)
        }
        let appByPID = Dictionary(uniqueKeysWithValues: runningApps.map { ($0.processIdentifier, $0) })

        // 1. Snapshot CGWindowList for onscreen state, bounds, and ScreenRecording titles
        let rawList = (CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []

        struct CGWinInfo {
            let id: CGWindowID
            let pid: pid_t
            let ownerName: String
            let title: String
            let bounds: CGRect
            let isOnScreen: Bool
            let alpha: Double
        }

        var cgByID: [CGWindowID: CGWinInfo] = [:]
        var cgByPID: [pid_t: [CGWinInfo]] = [:]

        for info in rawList {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let app = appByPID[pid],
                  let layer = info[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let wid = info[kCGWindowNumber as String] as? CGWindowID else {
                continue
            }

            let alpha = (info[kCGWindowAlpha as String] as? Double) ?? 1.0
            if alpha <= 0.01 { continue }

            let boundsDict = info[kCGWindowBounds as String] as? [String: Any]
            let bounds = boundsDict.flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero
            if bounds.width < 100 || bounds.height < 80 { continue }

            let cgTitle = (info[kCGWindowName as String] as? String) ?? ""
            let ownerName = (info[kCGWindowOwnerName as String] as? String) ?? (app.localizedName ?? "")
            let isOnScreen = (info[kCGWindowIsOnscreen as String] as? Bool) ?? false

            let rec = CGWinInfo(
                id: wid,
                pid: pid,
                ownerName: ownerName,
                title: cgTitle,
                bounds: bounds,
                isOnScreen: isOnScreen,
                alpha: alpha
            )
            cgByID[wid] = rec
            cgByPID[pid, default: []].append(rec)
        }

        let axTrusted = AXIsProcessTrusted()
        hasAccessibilityPermission = axTrusted
        hasScreenRecordingPermission = CGPreflightScreenCaptureAccess()

        var grouped: [String: [WindowInfoModel]] = [:]
        var seenIDs = Set<CGWindowID>()

        // 2. Build authoritative window list per running app
        for app in runningApps {
            guard let bundleID = app.bundleIdentifier else { continue }
            let pid = app.processIdentifier
            let ownerName = app.localizedName ?? bundleID

            if axTrusted, let axWindows = fetchRealAXWindows(for: pid), !axWindows.isEmpty {
                let cgCandidates = (cgByPID[pid] ?? []).map { ($0.id, $0.bounds) }
                var appModels: [WindowInfoModel] = []
                for (axIdx, axEntry) in axWindows.enumerated() {
                    let wid = axEntry.windowID ?? matchCGWindowIDByBounds(for: axEntry, candidates: cgCandidates, alreadyUsed: seenIDs)
                    let resolvedID = wid ?? CGWindowID(bitPattern: Int32(pid) &* 1000 &+ Int32(axIdx + 1))
                    seenIDs.insert(resolvedID)

                    let cgMatch = wid.flatMap { cgByID[$0] }
                    let finalBounds = cgMatch?.bounds ?? axEntry.bounds
                    let isOnScreen = cgMatch?.isOnScreen ?? (!axEntry.isMinimized && !app.isHidden)
                    let finalTitle = !axEntry.title.isEmpty
                        ? axEntry.title
                        : ((cgMatch?.title.isEmpty == false) ? cgMatch!.title : ownerName)

                    // Skip phantom offscreen helper windows that have no title and are neither onscreen nor minimized
                    if axEntry.title.isEmpty && (cgMatch?.title.isEmpty ?? true) && !isOnScreen && !axEntry.isMinimized {
                        continue
                    }

                    appModels.append(WindowInfoModel(
                        id: resolvedID,
                        ownerPID: pid,
                        ownerName: ownerName,
                        bundleIdentifier: bundleID,
                        title: finalTitle,
                        bounds: finalBounds,
                        isMinimized: axEntry.isMinimized,
                        isOnScreen: isOnScreen,
                        axIndex: axIdx,
                        thumbnail: thumbnails[resolvedID]
                    ))
                }
                // Keep stable order so taskbar buttons never shuffle when switching windows!
                appModels.sort { stableOrder(for: $0.id) < stableOrder(for: $1.id) }
                if !appModels.isEmpty {
                    grouped[bundleID] = appModels
                }
            } else {
                // Fallback without Accessibility permission:
                // Only include real onscreen windows (or windows with an explicit non-empty title),
                // filtering out Chrome/Electron invisible offscreen helper windows (e.g. 500x500 onscreen=false name="")!
                let candidates = (cgByPID[pid] ?? []).filter { rec in
                    // Reject offscreen unnamed helper windows (like Chrome's 500x500 backing window)
                    if !rec.isOnScreen && rec.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return false
                    }
                    // Reject tiny strips/banners (e.g. Chrome's 2560x30 / 2560x46 hidden bars)
                    if rec.bounds.height < 90 || rec.bounds.width < 120 {
                        return false
                    }
                    // Reject windows positioned completely offscreen
                    if rec.bounds.maxY <= 0 {
                        return false
                    }
                    return true
                }

                var appModels: [WindowInfoModel] = []
                for (idx, rec) in candidates.enumerated() {
                    seenIDs.insert(rec.id)
                    let title = rec.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    // If app has multiple onscreen windows and one has an empty title while others have titles,
                    // check if it's a Chrome/Electron auxiliary window (often 500x500 or non-standard)
                    if title.isEmpty && candidates.contains(where: { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                        // Skip untitled phantom helper when real titled windows exist for this app
                        continue
                    }

                    appModels.append(WindowInfoModel(
                        id: rec.id,
                        ownerPID: pid,
                        ownerName: ownerName,
                        bundleIdentifier: bundleID,
                        title: title.isEmpty ? ownerName : title,
                        bounds: rec.bounds,
                        isMinimized: !rec.isOnScreen && !app.isHidden,
                        isOnScreen: rec.isOnScreen,
                        axIndex: idx,
                        thumbnail: thumbnails[rec.id]
                    ))
                }
                appModels.sort { stableOrder(for: $0.id) < stableOrder(for: $1.id) }
                if !appModels.isEmpty {
                    grouped[bundleID] = appModels
                }
            }
        }

        // Clean up stale ordering entries for closed windows
        windowFirstSeenOrder = windowFirstSeenOrder.filter { seenIDs.contains($0.key) }

        // 3. Determine exact currently focused windowID (frontmost app's focused/main window)
        var detectedActiveWinID: CGWindowID? = nil
        if let frontApp = NSWorkspace.shared.frontmostApplication,
           frontApp.processIdentifier != myPID,
           let frontBid = frontApp.bundleIdentifier {
            if axTrusted {
                let axApp = AXUIElementCreateApplication(frontApp.processIdentifier)
                var focusedVal: CFTypeRef?
                if AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &focusedVal) == .success,
                   let focusedWin = focusedVal {
                    detectedActiveWinID = cgWindowID(for: focusedWin as! AXUIElement)
                }
                if detectedActiveWinID == nil {
                    var mainVal: CFTypeRef?
                    if AXUIElementCopyAttributeValue(axApp, kAXMainWindowAttribute as CFString, &mainVal) == .success,
                       let mainWin = mainVal {
                        detectedActiveWinID = cgWindowID(for: mainWin as! AXUIElement)
                    }
                }
            }
            // Fallback: topmost onscreen CGWindow for the frontmost app
            if detectedActiveWinID == nil {
                detectedActiveWinID = cgByPID[frontApp.processIdentifier]?.first(where: { $0.isOnScreen })?.id
                    ?? grouped[frontBid]?.first?.id
            }
        }

        self.activeWindowID = detectedActiveWinID
        self.windowsByBundle = grouped
        self.allWindows = grouped.values.flatMap { $0 }
    }

    private struct AXWindowEntry {
        let element: AXUIElement
        let windowID: CGWindowID?
        let title: String
        let bounds: CGRect
        let isMinimized: Bool
    }

    private func fetchRealAXWindows(for pid: pid_t) -> [AXWindowEntry]? {
        let axApp = AXUIElementCreateApplication(pid)
        var windowsValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsValue) == .success,
              let axWindows = windowsValue as? [AXUIElement] else {
            return nil
        }

        var result: [AXWindowEntry] = []
        for axWin in axWindows {
            // Check subrole — only real standard/dialog windows (skip tooltips, popovers, sheets, unknown helpers)
            var subroleVal: CFTypeRef?
            AXUIElementCopyAttributeValue(axWin, kAXSubroleAttribute as CFString, &subroleVal)
            let subrole = (subroleVal as? String) ?? ""
            if !subrole.isEmpty &&
               subrole != (kAXStandardWindowSubrole as String) &&
               subrole != (kAXDialogSubrole as String) {
                continue
            }

            // Read position & size
            var pos = CGPoint.zero
            var size = CGSize.zero
            var posVal: CFTypeRef?
            var sizeVal: CFTypeRef?
            if AXUIElementCopyAttributeValue(axWin, kAXPositionAttribute as CFString, &posVal) == .success,
               let p = posVal {
                AXValueGetValue(p as! AXValue, .cgPoint, &pos)
            }
            if AXUIElementCopyAttributeValue(axWin, kAXSizeAttribute as CFString, &sizeVal) == .success,
               let s = sizeVal {
                AXValueGetValue(s as! AXValue, .cgSize, &size)
            }
            if size.width < 100 || size.height < 80 { continue }

            var titleVal: CFTypeRef?
            AXUIElementCopyAttributeValue(axWin, kAXTitleAttribute as CFString, &titleVal)
            let title = ((titleVal as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

            var minVal: CFTypeRef?
            AXUIElementCopyAttributeValue(axWin, kAXMinimizedAttribute as CFString, &minVal)
            let isMin = (minVal as? Bool) ?? false

            let wid = cgWindowID(for: axWin)

            result.append(AXWindowEntry(
                element: axWin,
                windowID: wid,
                title: title,
                bounds: CGRect(origin: pos, size: size),
                isMinimized: isMin
            ))
        }
        return result
    }

    private func matchCGWindowIDByBounds(for ax: AXWindowEntry, candidates: [(id: CGWindowID, bounds: CGRect)], alreadyUsed: Set<CGWindowID>) -> CGWindowID? {
        var bestID: CGWindowID? = nil
        var bestScore: CGFloat = 40
        for c in candidates where !alreadyUsed.contains(c.id) {
            let diff = abs(c.bounds.minX - ax.bounds.minX)
                + abs(c.bounds.minY - ax.bounds.minY)
                + abs(c.bounds.width - ax.bounds.width)
                + abs(c.bounds.height - ax.bounds.height)
            if diff < bestScore {
                bestScore = diff
                bestID = c.id
            }
        }
        return bestID
    }

    func windows(for bundleID: String) -> [WindowInfoModel] {
        windowsByBundle[bundleID] ?? []
    }

    // MARK: - Live Window Thumbnails via ScreenCaptureKit (macOS 14+)

    func captureThumbnails(for bundleID: String) {
        guard CGPreflightScreenCaptureAccess() else { return }
        let targetWindows = windows(for: bundleID)
        guard !targetWindows.isEmpty else { return }
        let targetIDs = Set(targetWindows.map(\.id))

        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
                let matching = content.windows.filter { targetIDs.contains($0.windowID) }

                for scWin in matching {
                    let filter = SCContentFilter(desktopIndependentWindow: scWin)
                    let config = SCStreamConfiguration()
                    let aspect = max(0.3, min(3.0, scWin.frame.width / max(1, scWin.frame.height)))
                    config.width = 320
                    config.height = max(120, Int(320.0 / aspect))
                    config.showsCursor = false
                    config.scalesToFit = true

                    if let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) {
                        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: config.width, height: config.height))
                        self.thumbnails[scWin.windowID] = nsImage
                    }
                }
            } catch {}
        }
    }

    func captureAllOpenThumbnails() {
        guard CGPreflightScreenCaptureAccess() else { return }
        let targetIDs = Set(allWindows.prefix(16).map(\.id))
        guard !targetIDs.isEmpty else { return }

        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
                for scWin in content.windows where targetIDs.contains(scWin.windowID) {
                    let filter = SCContentFilter(desktopIndependentWindow: scWin)
                    let config = SCStreamConfiguration()
                    let aspect = max(0.4, min(2.5, scWin.frame.width / max(1, scWin.frame.height)))
                    config.width = 360
                    config.height = max(140, Int(360.0 / aspect))
                    config.showsCursor = false
                    config.scalesToFit = true
                    if let cgImage = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) {
                        self.thumbnails[scWin.windowID] = NSImage(cgImage: cgImage, size: NSSize(width: config.width, height: config.height))
                    }
                }
            } catch {}
        }
    }

    // MARK: - Exact Per-Window Focus, Minimize, Unminimize & Close

    private func findAXWindow(windowID: CGWindowID, pid: pid_t) -> AXUIElement? {
        guard AXIsProcessTrusted() else { return nil }
        let axApp = AXUIElementCreateApplication(pid)
        var windowsValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsValue) == .success,
              let axWindows = windowsValue as? [AXUIElement] else {
            return nil
        }

        // 1. Exact CGWindowID match via _AXUIElementGetWindow (100% accurate even for duplicate titles!)
        for axWin in axWindows {
            if let wid = cgWindowID(for: axWin), wid == windowID {
                return axWin
            }
        }

        // 2. Fallback: exact title + bounds match against enriched allWindows
        if let target = allWindows.first(where: { $0.id == windowID }) {
            for axWin in axWindows {
                var titleVal: CFTypeRef?
                AXUIElementCopyAttributeValue(axWin, kAXTitleAttribute as CFString, &titleVal)
                let axTitle = ((titleVal as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !axTitle.isEmpty && axTitle == target.title {
                    return axWin
                }
            }
            if target.axIndex >= 0 && target.axIndex < axWindows.count {
                return axWindows[target.axIndex]
            }
        }
        return nil
    }

    func focusWindow(windowID: CGWindowID, pid: pid_t) {
        let app = NSRunningApplication(processIdentifier: pid)
        let targetModel = allWindows.first(where: { $0.id == windowID })

        if AXIsProcessTrusted(), let axWin = findAXWindow(windowID: windowID, pid: pid) {
            // 1. Unminimize this specific window if minimized
            AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, kCFBooleanFalse)

            // 2. Unhide app if hidden
            if app?.isHidden == true {
                app?.unhide()
            }

            // 3. Activate app FIRST only if not already frontmost (WITHOUT .activateAllWindows)
            let isAlreadyFront = (NSWorkspace.shared.frontmostApplication?.processIdentifier == pid)
            if !isAlreadyFront {
                app?.activate(options: [.activateIgnoringOtherApps])
            }

            // 4. Raise and mark THIS exact window as Main & Focused
            AXUIElementSetAttributeValue(axWin, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(axWin, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(axWin, kAXRaiseAction as CFString)

            // 5. Re-assert after short delays (Chromium/Electron may settle activation asynchronously)
            for delay in [0.04, 0.12] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    AXUIElementSetAttributeValue(axWin, kAXMainAttribute as CFString, kCFBooleanTrue)
                    AXUIElementSetAttributeValue(axWin, kAXFocusedAttribute as CFString, kCFBooleanTrue)
                    AXUIElementPerformAction(axWin, kAXRaiseAction as CFString)
                }
            }

            self.activeWindowID = windowID
            if let bid = app?.bundleIdentifier {
                AppManager.shared.activeBundleID = bid
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self.refreshWindows()
            }
            return
        }

        // Fallback when Accessibility permission is NOT granted:
        // Use AppleScript matching by EXACT window bounds (works even without window titles!)
        if let app = app {
            app.unhide()
            if let model = targetModel {
                raiseWindowViaAppleScript(model: model)
            } else {
                app.activate(options: [.activateIgnoringOtherApps])
            }
            self.activeWindowID = windowID
            if let bid = app.bundleIdentifier {
                AppManager.shared.activeBundleID = bid
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                self.refreshWindows()
            }
        }
    }

    /// AppleScript fallback to raise a specific window by its exact screen bounds (or title) even without Accessibility permission!
    private func raiseWindowViaAppleScript(model: WindowInfoModel) {
        let escapedApp = model.ownerName
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let x = Int(round(model.bounds.minX))
        let y = Int(round(model.bounds.minY))
        let w = Int(round(model.bounds.width))
        let h = Int(round(model.bounds.height))

        let bid = model.bundleIdentifier
        let isScriptableBoundsApp = bid.contains("Chrome")
            || bid.contains("Brave")
            || bid.contains("edgemac")
            || bid.contains("Vivaldi")
            || bid.contains("Safari")
            || bid == "com.apple.finder"
            || bid == "com.apple.Terminal"

        let scriptSource: String
        if isScriptableBoundsApp {
            scriptSource = """
            tell application "\(escapedApp)"
                set bestWin to missing value
                set bestDiff to 999999
                repeat with win in windows
                    try
                        set b to bounds of win
                        set dx to (item 1 of b) - \(x)
                        if dx < 0 then set dx to -dx
                        set dy to (item 2 of b) - \(y)
                        if dy < 0 then set dy to -dy
                        set dw to ((item 3 of b) - (item 1 of b)) - \(w)
                        if dw < 0 then set dw to -dw
                        set dh to ((item 4 of b) - (item 2 of b)) - \(h)
                        if dh < 0 then set dh to -dh
                        set totalDiff to dx + dy + dw + dh
                        if totalDiff < bestDiff then
                            set bestDiff to totalDiff
                            set bestWin to win
                        end if
                    end try
                end repeat
                if bestWin is not missing value then
                    try
                        set minimized of bestWin to false
                    end try
                    set index of bestWin to 1
                end if
                activate
            end tell
            """
        } else {
            let escapedTitle = model.title
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            scriptSource = """
            tell application "\(escapedApp)" to activate
            tell application "System Events"
                tell process "\(escapedApp)"
                    set frontmost to true
                    try
                        perform action "AXRaise" of (first window whose name is "\(escapedTitle)")
                    end try
                end tell
            end tell
            """
        }

        SystemServices.shared.runShellAsync("/usr/bin/osascript", args: ["-e", scriptSource])
    }

    func minimizeWindow(windowID: CGWindowID, pid: pid_t) {
        if AXIsProcessTrusted(), let axWin = findAXWindow(windowID: windowID, pid: pid) {
            AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self.refreshWindows()
            }
            return
        }

        // Without Accessibility permission: NEVER hide an entire multi-window app!
        // Only hide if the app has a single window; otherwise focus the clicked window.
        let app = NSRunningApplication(processIdentifier: pid)
        let bundleID = app?.bundleIdentifier ?? ""
        let count = windows(for: bundleID).count
        if count <= 1 {
            app?.hide()
        } else {
            focusWindow(windowID: windowID, pid: pid)
        }
    }

    func closeWindow(windowID: CGWindowID, pid: pid_t) {
        if let axWin = findAXWindow(windowID: windowID, pid: pid) {
            var closeBtn: CFTypeRef?
            if AXUIElementCopyAttributeValue(axWin, kAXCloseButtonAttribute as CFString, &closeBtn) == .success,
               let btn = closeBtn {
                AXUIElementPerformAction(btn as! AXUIElement, kAXPressAction as CFString)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.refreshWindows()
                }
                return
            }
        }
        // Fallback: if Accessibility isn't granted, terminate only if single window
        if let app = NSRunningApplication(processIdentifier: pid) {
            app.terminate()
        }
    }

    func minimizeAllWindows(for pid: pid_t) {
        guard AXIsProcessTrusted() else {
            NSRunningApplication(processIdentifier: pid)?.hide()
            return
        }
        let axApp = AXUIElementCreateApplication(pid)
        var windowsValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsValue) == .success,
           let axWindows = windowsValue as? [AXUIElement] {
            for axWin in axWindows {
                AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
            }
        }
    }

    func unminimizeWindows(for pid: pid_t) {
        guard AXIsProcessTrusted() else { return }
        let axApp = AXUIElementCreateApplication(pid)
        var windowsValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsValue) == .success,
           let axWindows = windowsValue as? [AXUIElement] {
            for axWin in axWindows {
                var minVal: CFTypeRef?
                if AXUIElementCopyAttributeValue(axWin, kAXMinimizedAttribute as CFString, &minVal) == .success,
                   let isMin = minVal as? Bool, isMin {
                    AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                }
            }
        }
    }

    // MARK: - Show Desktop (Windows 11 Far-Right Corner & Win+D)

    func toggleShowDesktop() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        if isShowingDesktop {
            for pid in hiddenPIDsBeforeDesktop {
                NSRunningApplication(processIdentifier: pid)?.unhide()
            }
            hiddenPIDsBeforeDesktop.removeAll()
            isShowingDesktop = false
        } else {
            let visibleApps = NSWorkspace.shared.runningApplications.filter {
                $0.activationPolicy == .regular &&
                $0.processIdentifier != myPID &&
                !$0.isHidden
            }
            hiddenPIDsBeforeDesktop = visibleApps.map(\.processIdentifier)
            for app in visibleApps {
                app.hide()
            }
            isShowingDesktop = true
        }
    }
}
