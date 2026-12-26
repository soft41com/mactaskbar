import Foundation
import AppKit
import SwiftUI
import Combine

// MARK: - Keyable Borderless Panel (for Start, Search, Quick Settings, etc.)

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Active Flyout Enum

enum ActiveFlyout: Equatable {
    case none
    case start
    case search(initialQuery: String = "")
    case widgets
    case quickSettings
    case calendarNotifications
    case trayOverflow
    case inputSwitcher
    case winXMenu
    case jumpList(TaskbarAppItem, CGPoint)

    var nameKey: String {
        switch self {
        case .none: return "none"
        case .start: return "start"
        case .search: return "search"
        case .widgets: return "widgets"
        case .quickSettings: return "quickSettings"
        case .calendarNotifications: return "calendar"
        case .trayOverflow: return "overflow"
        case .inputSwitcher: return "input"
        case .winXMenu: return "winX"
        case .jumpList(let item, _): return "jumpList-\(item.id)"
        }
    }
}

// MARK: - Master Taskbar & Flyout Window Controller

@MainActor
final class TaskbarWindowController: ObservableObject {
    static let shared = TaskbarWindowController()

    @Published var activeFlyout: ActiveFlyout = .none
    @Published var hoveredPreviewItem: TaskbarAppItem? = nil
    @Published var isAutoHideRevealed: Bool = true

    private var taskbarPanels: [CGDirectDisplayID: NonActivatingPanel] = [:]
    private var flyoutPanel: KeyablePanel?
    private var previewPanel: NonActivatingPanel?
    private var settingsWindow: NSWindow?
    private var runWindow: NSWindow?
    private var taskViewWindow: KeyablePanel?

    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var mouseMoveMonitor: Any?
    private var previewHideWorkItem: DispatchWorkItem?
    private var previewShowWorkItem: DispatchWorkItem?
    private var autoHideCollapseWorkItem: DispatchWorkItem?
    private var isPointerInPreview: Bool = false
    private var activeScreen: NSScreen?

    private var cancellables = Set<AnyCancellable>()
    private var hasStarted = false

    private init() {}

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        setupObservers()
        rebuildTaskbars()
        setupGlobalMonitors()
    }

    private func setupObservers() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.rebuildTaskbars()
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarSettingsChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.rebuildTaskbars()
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarToggleFlyout, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let key = note.object as? String else { return }
                switch key {
                case "start": self?.toggleFlyout(.start)
                case "search": self?.toggleFlyout(.search())
                case "widgets": self?.toggleFlyout(.widgets)
                case "quickSettings": self?.toggleFlyout(.quickSettings)
                case "calendar": self?.toggleFlyout(.calendarNotifications)
                case "overflow": self?.toggleFlyout(.trayOverflow)
                case "input": self?.toggleFlyout(.inputSwitcher)
                case "winX": self?.toggleFlyout(.winXMenu)
                default: break
                }
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarCloseAllFlyouts, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.closeFlyout()
                self?.hideHoverPreview(immediate: true)
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarOpenSettings, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.openSettingsWindow()
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarOpenRunDialog, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.openRunDialog()
            }
        }

        NotificationCenter.default.addObserver(forName: .macBarOpenTaskView, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                if SettingsStore.shared.data.taskViewUsesNativeMissionControl {
                    SystemServices.shared.openMissionControl()
                } else {
                    self?.toggleTaskView()
                }
            }
        }
    }

    private func setupGlobalMonitors() {
        // Dismiss flyout when clicking outside MacBar windows
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                if self.activeFlyout != .none {
                    self.closeFlyout()
                }
                self.hideHoverPreview(immediate: true)
                if self.taskViewWindow?.isVisible == true {
                    self.taskViewWindow?.orderOut(nil)
                }
            }
        }

        // Escape key closes active flyout or task view
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                Task { @MainActor in
                    self?.closeFlyout()
                    self?.hideHoverPreview(immediate: true)
                    self?.taskViewWindow?.orderOut(nil)
                }
                return nil
            }
            return event
        }

        // Auto-hide edge sensor via mouse position polling/monitoring
        mouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            Task { @MainActor in
                self?.checkAutoHideTrigger()
            }
        }
    }

    // MARK: - Build & Position Taskbars across Screens

    func rebuildTaskbars() {
        let settings = SettingsStore.shared.data
        let screens = settings.showOnAllDisplays ? NSScreen.screens : [NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
        let primaryID = NSScreen.screens.first?.displayID

        let validIDs = Set(screens.map(\.displayID))
        for (id, panel) in taskbarPanels where !validIDs.contains(id) {
            panel.orderOut(nil)
            taskbarPanels.removeValue(forKey: id)
        }

        for screen in screens {
            let id = screen.displayID
            let isPrimary = (id == primaryID)
            let frame = taskbarFrame(for: screen, settings: settings, revealed: !settings.autoHide || isAutoHideRevealed)

            if let existing = taskbarPanels[id] {
                existing.setFrame(frame, display: true)
                let root = TaskbarView(screen: screen, isPrimaryScreen: isPrimary)
                existing.contentView = NSHostingView(rootView: root)
                existing.orderFrontRegardless()
            } else {
                let panel = NonActivatingPanel(
                    contentRect: frame,
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                panel.isOpaque = false
                panel.backgroundColor = .clear
                panel.hasShadow = true
                panel.level = .statusBar
                panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
                panel.hidesOnDeactivate = false
                panel.acceptsMouseMovedEvents = true
                panel.ignoresMouseEvents = false

                let root = TaskbarView(screen: screen, isPrimaryScreen: isPrimary)
                panel.contentView = NSHostingView(rootView: root)
                panel.orderFrontRegardless()
                taskbarPanels[id] = panel
            }
        }
    }

    func taskbarFrame(for screen: NSScreen, settings: MacBarSettingsData, revealed: Bool) -> NSRect {
        let full = screen.frame
        let thickness = settings.size.barThickness
        let hiddenPeek: CGFloat = 3

        switch settings.position {
        case .bottom:
            let y = revealed ? full.minY : (full.minY - thickness + hiddenPeek)
            return NSRect(x: full.minX, y: y, width: full.width, height: thickness)
        case .top:
            let menuOffset: CGFloat = 24
            let topY = full.maxY - menuOffset - thickness
            let y = revealed ? topY : (full.maxY - menuOffset - hiddenPeek)
            return NSRect(x: full.minX, y: y, width: full.width, height: thickness)
        case .left:
            let x = revealed ? full.minX : (full.minX - thickness + hiddenPeek)
            return NSRect(x: x, y: full.minY, width: thickness, height: full.height - 24)
        case .right:
            let x = revealed ? (full.maxX - thickness) : (full.maxX - hiddenPeek)
            return NSRect(x: x, y: full.minY, width: thickness, height: full.height - 24)
        }
    }

    private func checkAutoHideTrigger() {
        let settings = SettingsStore.shared.data
        guard settings.autoHide else {
            if !isAutoHideRevealed {
                setAutoHideRevealed(true)
            }
            return
        }
        if activeFlyout != .none || hoveredPreviewItem != nil {
            setAutoHideRevealed(true)
            return
        }

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let scr = screen else { return }
        let full = scr.frame
        let thickness = settings.size.barThickness

        let nearEdge: Bool
        let insideBar: Bool
        switch settings.position {
        case .bottom:
            nearEdge = mouse.y <= full.minY + 6
            insideBar = mouse.y <= full.minY + thickness + 10
        case .top:
            nearEdge = mouse.y >= full.maxY - 30
            insideBar = mouse.y >= full.maxY - 24 - thickness - 10
        case .left:
            nearEdge = mouse.x <= full.minX + 6
            insideBar = mouse.x <= full.minX + thickness + 10
        case .right:
            nearEdge = mouse.x >= full.maxX - 6
            insideBar = mouse.x >= full.maxX - thickness - 10
        }

        if nearEdge {
            autoHideCollapseWorkItem?.cancel()
            setAutoHideRevealed(true)
        } else if isAutoHideRevealed && !insideBar {
            autoHideCollapseWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self = self else { return }
                    if self.activeFlyout == .none && self.hoveredPreviewItem == nil {
                        self.setAutoHideRevealed(false)
                    }
                }
            }
            autoHideCollapseWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
        }
    }

    private func setAutoHideRevealed(_ revealed: Bool) {
        guard isAutoHideRevealed != revealed else { return }
        isAutoHideRevealed = revealed
        let settings = SettingsStore.shared.data
        for screen in NSScreen.screens {
            guard let panel = taskbarPanels[screen.displayID] else { continue }
            let target = taskbarFrame(for: screen, settings: settings, revealed: revealed)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(target, display: true)
            }
        }
    }

    // MARK: - Flyout Management

    func toggleFlyout(_ flyout: ActiveFlyout, on screen: NSScreen? = nil) {
        if activeFlyout.nameKey == flyout.nameKey && flyoutPanel?.isVisible == true {
            closeFlyout()
            return
        }
        showFlyout(flyout, on: screen)
    }

    func showFlyout(_ flyout: ActiveFlyout, on screen: NSScreen? = nil) {
        hideHoverPreview(immediate: true)
        activeFlyout = flyout
        let targetScreen = screen ?? screenUnderMouse() ?? NSScreen.main ?? NSScreen.screens.first!
        activeScreen = targetScreen

        if SettingsStore.shared.data.autoHide {
            setAutoHideRevealed(true)
        }

        let settings = SettingsStore.shared.data
        let (contentView, size) = makeFlyoutViewAndSize(for: flyout, settings: settings, screen: targetScreen)
        let frame = computeFlyoutFrame(for: flyout, size: size, screen: targetScreen, settings: settings)

        if let existing = flyoutPanel {
            existing.setFrame(frame, display: true)
            existing.contentView = NSHostingView(rootView: contentView)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            let panel = KeyablePanel(
                contentRect: frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false // SwiftUI Fluent surface provides crisp rounded shadow
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: contentView)
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            flyoutPanel = panel
        }
    }

    func closeFlyout() {
        activeFlyout = .none
        flyoutPanel?.orderOut(nil)
    }

    private func makeFlyoutViewAndSize(for flyout: ActiveFlyout, settings: MacBarSettingsData, screen: NSScreen) -> (AnyView, CGSize) {
        switch flyout {
        case .start:
            let dims = settings.startMenuSize.dimensions
            return (AnyView(StartMenuView().padding(12)), CGSize(width: dims.width + 24, height: dims.height + 24))
        case .search(let q):
            return (AnyView(SearchFlyoutView(initialQuery: q).padding(12)), CGSize(width: 724, height: 644))
        case .widgets:
            let w: CGFloat = settings.widgetsExpanded ? min(920, screen.frame.width - 80) : 440
            let h: CGFloat = min(780, screen.frame.height - settings.size.barThickness - 60)
            return (AnyView(WidgetsFlyoutView().padding(12)), CGSize(width: w + 24, height: h + 24))
        case .quickSettings:
            return (AnyView(QuickSettingsView().padding(12)), CGSize(width: 384, height: 472))
        case .calendarNotifications:
            return (AnyView(NotificationCalendarView().padding(12)), CGSize(width: 374, height: 680))
        case .trayOverflow:
            return (AnyView(TrayOverflowView().padding(10)), CGSize(width: 244, height: 210))
        case .inputSwitcher:
            let count = max(2, SystemServices.shared.availableInputSources.count)
            let h = CGFloat(min(320, 68 + count * 46))
            return (AnyView(InputSwitcherView().padding(10)), CGSize(width: 280, height: h + 20))
        case .winXMenu:
            return (AnyView(WinXPowerMenuView().padding(10)), CGSize(width: 268, height: 474))
        case .jumpList(let item, _):
            let wins = WindowTracker.shared.windows(for: item.bundleIdentifier)
            let extra = CGFloat(min(4, wins.count) * 28)
            return (AnyView(JumpListView(item: item).padding(10)), CGSize(width: 274, height: 256 + extra))
        case .none:
            return (AnyView(EmptyView()), .zero)
        }
    }

    private func computeFlyoutFrame(for flyout: ActiveFlyout, size: CGSize, screen: NSScreen, settings: MacBarSettingsData) -> NSRect {
        let f = screen.frame
        let bar = settings.size.barThickness
        let margin: CGFloat = 4

        var x: CGFloat = f.midX - size.width / 2
        var y: CGFloat = f.minY + bar + margin

        switch settings.position {
        case .bottom:
            y = f.minY + bar + margin
            switch flyout {
            case .start, .search:
                x = settings.alignment == .center ? (f.midX - size.width / 2) : (f.minX + margin)
            case .widgets:
                x = f.minX + margin
            case .quickSettings, .calendarNotifications:
                x = f.maxX - size.width - margin
            case .trayOverflow:
                x = f.maxX - size.width - 130
            case .inputSwitcher:
                x = f.maxX - size.width - 90
            case .winXMenu:
                x = settings.alignment == .center ? max(f.minX + margin, f.midX - 240) : (f.minX + margin)
            case .jumpList(_, let pt):
                x = pt.x - size.width / 2
            case .none:
                break
            }
        case .top:
            y = f.maxY - 24 - bar - size.height - margin
            switch flyout {
            case .start, .search:
                x = settings.alignment == .center ? (f.midX - size.width / 2) : (f.minX + margin)
            case .widgets:
                x = f.minX + margin
            case .quickSettings, .calendarNotifications, .trayOverflow, .inputSwitcher:
                x = f.maxX - size.width - margin
            case .winXMenu:
                x = settings.alignment == .center ? max(f.minX + margin, f.midX - 240) : (f.minX + margin)
            case .jumpList(_, let pt):
                x = pt.x - size.width / 2
            case .none:
                break
            }
        case .left:
            x = f.minX + bar + margin
            switch flyout {
            case .quickSettings, .calendarNotifications, .trayOverflow, .inputSwitcher:
                y = f.minY + margin
            case .widgets:
                y = f.maxY - 24 - size.height - margin
            case .jumpList(_, let pt):
                y = pt.y - size.height / 2
            default:
                y = f.midY - size.height / 2
            }
        case .right:
            x = f.maxX - bar - size.width - margin
            switch flyout {
            case .quickSettings, .calendarNotifications, .trayOverflow, .inputSwitcher:
                y = f.minY + margin
            case .widgets:
                y = f.maxY - 24 - size.height - margin
            case .jumpList(_, let pt):
                y = pt.y - size.height / 2
            default:
                y = f.midY - size.height / 2
            }
        }

        // Clamp within screen bounds
        x = max(f.minX + 4, min(f.maxX - size.width - 4, x))
        y = max(f.minY + 4, min(f.maxY - 24 - size.height - 4, y))

        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    // MARK: - Live Hover Preview Panel (Aero Peek Thumbnails)

    func scheduleHoverPreview(for item: TaskbarAppItem, anchorScreenPoint: CGPoint, screen: NSScreen) {
        guard SettingsStore.shared.data.enableHoverPreviews, item.isRunning, activeFlyout == .none else { return }
        previewHideWorkItem?.cancel()
        previewShowWorkItem?.cancel()

        // If already showing another preview, switch quickly
        let delay: TimeInterval = (previewPanel?.isVisible == true) ? 0.08 : 0.24
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.presentHoverPreview(for: item, anchorScreenPoint: anchorScreenPoint, screen: screen)
            }
        }
        previewShowWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func presentHoverPreview(for item: TaskbarAppItem, anchorScreenPoint: CGPoint, screen: NSScreen) {
        guard activeFlyout == .none else { return }
        hoveredPreviewItem = item
        WindowTracker.shared.refreshWindows()
        WindowTracker.shared.captureThumbnails(for: item.bundleIdentifier)

        let wins = WindowTracker.shared.windows(for: item.bundleIdentifier)
        let cardCount = max(1, min(5, wins.count))
        let width: CGFloat = CGFloat(cardCount) * 218 + CGFloat(max(0, cardCount - 1)) * 10 + 36
        let height: CGFloat = 188

        let settings = SettingsStore.shared.data
        let f = screen.frame
        let bar = settings.size.barThickness
        var x = anchorScreenPoint.x - width / 2
        var y = f.minY + bar + 4

        switch settings.position {
        case .bottom:
            y = f.minY + bar + 4
        case .top:
            y = f.maxY - 24 - bar - height - 4
        case .left:
            x = f.minX + bar + 4
            y = anchorScreenPoint.y - height / 2
        case .right:
            x = f.maxX - bar - width - 4
            y = anchorScreenPoint.y - height / 2
        }

        x = max(f.minX + 8, min(f.maxX - width - 8, x))
        y = max(f.minY + 8, min(f.maxY - 24 - height - 8, y))

        let view = HoverPreviewView(
            item: item,
            onPointerChanged: { [weak self] inside in
                self?.isPointerInPreview = inside
                if inside {
                    self?.previewHideWorkItem?.cancel()
                } else {
                    self?.hideHoverPreview(immediate: false)
                }
            },
            onDismiss: { [weak self] in
                self?.hideHoverPreview(immediate: true)
            }
        ).padding(8)

        let frame = NSRect(x: x, y: y, width: width, height: height)
        if let existing = previewPanel {
            existing.setFrame(frame, display: true)
            existing.contentView = NSHostingView(rootView: view)
            existing.orderFrontRegardless()
        } else {
            let panel = NonActivatingPanel(
                contentRect: frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: view)
            panel.orderFrontRegardless()
            previewPanel = panel
        }
    }

    func hideHoverPreview(immediate: Bool) {
        previewShowWorkItem?.cancel()
        previewHideWorkItem?.cancel()
        if immediate {
            isPointerInPreview = false
            hoveredPreviewItem = nil
            previewPanel?.orderOut(nil)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self = self, !self.isPointerInPreview else { return }
                self.hoveredPreviewItem = nil
                self.previewPanel?.orderOut(nil)
            }
        }
        previewHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: work)
    }

    // MARK: - Taskbar Settings Window

    func openSettingsWindow() {
        closeFlyout()
        if let win = settingsWindow {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "Settings — Personalization > Taskbar"
        win.titlebarAppearsTransparent = true
        win.center()
        win.isReleasedWhenClosed = false
        win.contentView = NSHostingView(rootView: SettingsView())
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = win
    }

    // MARK: - Windows 11 Run Dialog (Win + R)

    func openRunDialog() {
        closeFlyout()
        if let win = runWindow {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let screen = screenUnderMouse() ?? NSScreen.main ?? NSScreen.screens.first!
        let w: CGFloat = 430
        let h: CGFloat = 215
        let origin = NSPoint(x: screen.frame.minX + 24, y: screen.frame.minY + 72)

        let win = NSWindow(
            contentRect: NSRect(origin: origin, size: NSSize(width: w, height: h)),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "Run"
        win.titlebarAppearsTransparent = true
        win.isReleasedWhenClosed = false
        win.level = .floating
        win.contentView = NSHostingView(rootView: RunDialogView(onClose: { [weak win] in
            win?.orderOut(nil)
        }))
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        runWindow = win
    }

    // MARK: - Task View Overlay

    func toggleTaskView() {
        closeFlyout()
        if taskViewWindow?.isVisible == true {
            taskViewWindow?.orderOut(nil)
            return
        }
        WindowTracker.shared.refreshWindows()
        WindowTracker.shared.captureAllOpenThumbnails()

        let screen = screenUnderMouse() ?? NSScreen.main ?? NSScreen.screens.first!
        let frame = screen.frame.insetBy(dx: 48, dy: 72)

        let view = TaskViewOverlay(onDismiss: { [weak self] in
            self?.taskViewWindow?.orderOut(nil)
        })

        if let existing = taskViewWindow {
            existing.setFrame(frame, display: true)
            existing.contentView = NSHostingView(rootView: view)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            let panel = KeyablePanel(
                contentRect: frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .transient]
            panel.contentView = NSHostingView(rootView: view)
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            taskViewWindow = panel
        }
    }

    private func screenUnderMouse() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(loc) })
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) ?? 0
    }
}
