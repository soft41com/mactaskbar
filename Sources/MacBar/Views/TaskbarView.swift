import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct TaskbarView: View {
    let screen: NSScreen
    let isPrimaryScreen: Bool

    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var appManager = AppManager.shared
    @ObservedObject var windowTracker = WindowTracker.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var draggedBundleID: String? = nil

    var body: some View {
        let cfg = settings.data
        let isDark = settings.isDarkModeActive
        let isVertical = cfg.position.isVertical
        let items = appManager.taskbarItems(
            settings: cfg,
            windowsByBundle: windowTracker.windowsByBundle,
            screenFrame: screen.frame,
            isPrimaryScreen: isPrimaryScreen
        )

        ZStack {
            // Acrylic / Mica Taskbar Background
            FluentVisualEffectView(
                material: isDark ? .hudWindow : .popover,
                blendingMode: .behindWindow,
                appearanceMode: cfg.themeMode
            )

            // Tint & Optional Windows 11 Accent Color on Taskbar
            if cfg.showAccentOnTaskbar {
                settings.accentColor.opacity(isDark ? 0.42 : 0.30)
            } else {
                (isDark ? Color(red: 0.11, green: 0.11, blue: 0.13) : Color(red: 0.95, green: 0.96, blue: 0.98))
                    .opacity(cfg.transparencyIntensity * 0.72)
            }

            // Main Layout (Horizontal Bottom/Top OR Vertical Left/Right)
            if isVertical {
                verticalLayout(items: items, cfg: cfg, isDark: isDark)
            } else {
                horizontalLayout(items: items, cfg: cfg, isDark: isDark)
            }
        }
        .overlay(alignment: borderEdge(for: cfg.position)) {
            Rectangle()
                .fill(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10))
                .frame(
                    width: isVertical ? 1 : nil,
                    height: isVertical ? nil : 1
                )
        }
        .preferredColorScheme(settings.resolvedColorScheme)
        .contextMenu {
            Button("Task Manager (Activity Monitor)") {
                system.openActivityMonitor()
            }
            Button("Taskbar settings") {
                controller.openSettingsWindow()
            }
            Divider()
            Button(cfg.autoHide ? "Disable Auto-hide Taskbar" : "Automatically hide taskbar") {
                settings.data.autoHide.toggle()
            }
            Menu("Taskbar alignment") {
                ForEach(TaskbarAlignment.allCases) { align in
                    Button(cfg.alignment == align ? "✓ \(align.rawValue)" : align.rawValue) {
                        settings.data.alignment = align
                    }
                }
            }
            Menu("Taskbar position") {
                ForEach(TaskbarPosition.allCases) { pos in
                    Button(cfg.position == pos ? "✓ \(pos.rawValue)" : pos.rawValue) {
                        settings.data.position = pos
                    }
                }
            }
            Divider()
            Button("Show Desktop") {
                windowTracker.toggleShowDesktop()
            }
            Button("Run...") {
                controller.openRunDialog()
            }
            Divider()
            Button("Quit MacBar") {
                NSApp.terminate(nil)
            }
        }
    }

    private func borderEdge(for pos: TaskbarPosition) -> Alignment {
        switch pos {
        case .bottom: return .top
        case .top: return .bottom
        case .left: return .trailing
        case .right: return .leading
        }
    }

    // MARK: - Horizontal Taskbar (Bottom / Top)

    @ViewBuilder
    private func horizontalLayout(items: [TaskbarAppItem], cfg: MacBarSettingsData, isDark: Bool) -> some View {
        ZStack {
            // Left + Right edge clusters
            HStack(spacing: 4) {
                // Far-left Widgets Pill (when centered, exact Windows 11 placement)
                if cfg.showWidgets && cfg.alignment == .center {
                    WidgetsTaskbarButton(isDark: isDark, compact: cfg.size == .compact) {
                        controller.toggleFlyout(.widgets, on: screen)
                    }
                    .padding(.leading, 8)
                }

                // When Left-aligned, main dock sits on the left
                if cfg.alignment == .left {
                    mainClusterHorizontal(items: items, cfg: cfg, isDark: isDark)
                        .padding(.leading, 8)
                }

                Spacer(minLength: 8)

                // Right System Tray
                systemTrayHorizontal(cfg: cfg, isDark: isDark)
            }

            // Center-aligned main dock
            if cfg.alignment == .center {
                mainClusterHorizontal(items: items, cfg: cfg, isDark: isDark)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Vertical Taskbar (Left / Right — Win 11 25H2)

    @ViewBuilder
    private func verticalLayout(items: [TaskbarAppItem], cfg: MacBarSettingsData, isDark: Bool) -> some View {
        VStack(spacing: 4) {
            // Top Start + Search + TaskView + Widgets
            StartTaskbarButton(size: cfg.size, isActive: controller.activeFlyout == .start, isDark: isDark, screen: screen)
                .padding(.top, 6)

            if cfg.searchStyle != .hidden {
                TaskbarIconButton(
                    isActive: controller.activeFlyout.nameKey == "search",
                    isDark: isDark,
                    buttonSize: cfg.size.buttonSize,
                    helpText: "Search"
                ) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(isDark ? .white : .black)
                } action: {
                    controller.toggleFlyout(.search(), on: screen)
                }
            }

            if cfg.showTaskView {
                TaskbarIconButton(
                    isActive: false,
                    isDark: isDark,
                    buttonSize: cfg.size.buttonSize,
                    helpText: "Task View"
                ) {
                    Windows11TaskViewIcon(size: cfg.size.iconSize * 0.82, isDark: isDark)
                } action: {
                    NotificationCenter.default.post(name: .macBarOpenTaskView, object: nil)
                }
            }

            if cfg.showWidgets {
                TaskbarIconButton(
                    isActive: controller.activeFlyout == .widgets,
                    isDark: isDark,
                    buttonSize: cfg.size.buttonSize,
                    helpText: "Widgets"
                ) {
                    Image(systemName: system.weather.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 17))
                } action: {
                    controller.toggleFlyout(.widgets, on: screen)
                }
            }

            Divider().frame(width: 24).padding(.vertical, 2)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(items) { item in
                        TaskbarAppButton(
                            item: item,
                            size: cfg.size,
                            isVertical: true,
                            isDark: isDark,
                            accent: settings.accentColor,
                            showLabel: false,
                            screen: screen,
                            draggedBundleID: $draggedBundleID
                        )
                    }
                }
            }

            Spacer(minLength: 4)

            // Vertical System Tray
            VStack(spacing: 4) {
                if cfg.showTrayOverflow {
                    TaskbarIconButton(isActive: controller.activeFlyout == .trayOverflow, isDark: isDark, buttonSize: 32, helpText: "Show hidden icons") {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(isDark ? .white.opacity(0.85) : .black.opacity(0.75))
                    } action: {
                        controller.toggleFlyout(.trayOverflow, on: screen)
                    }
                }

                if cfg.showQuickSettings {
                    TaskbarIconButton(isActive: controller.activeFlyout == .quickSettings, isDark: isDark, buttonSize: 34, helpText: "Quick Settings") {
                        Image(systemName: system.wifiEnabled ? "wifi" : "wifi.slash")
                            .font(.system(size: 13))
                            .foregroundColor(isDark ? .white : .black)
                    } action: {
                        controller.toggleFlyout(.quickSettings, on: screen)
                    }
                }

                Button {
                    controller.toggleFlyout(.calendarNotifications, on: screen)
                } label: {
                    VStack(spacing: 1) {
                        Text(formattedClockTime(cfg: cfg))
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        Text(formattedShortDay())
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    .foregroundColor(isDark ? .white : .black)
                    .padding(.vertical, 4)
                    .frame(width: cfg.size.barThickness - 6)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 6)
            }
        }
    }

    // MARK: - Main Cluster Horizontal (Start + Search + TaskView + Widgets? + Apps)

    @ViewBuilder
    private func mainClusterHorizontal(items: [TaskbarAppItem], cfg: MacBarSettingsData, isDark: Bool) -> some View {
        HStack(spacing: 4) {
            StartTaskbarButton(size: cfg.size, isActive: controller.activeFlyout == .start, isDark: isDark, screen: screen)

            // Search Element (4 exact Win 11 modes)
            searchControl(cfg: cfg, isDark: isDark)

            // Task View
            if cfg.showTaskView {
                TaskbarIconButton(
                    isActive: false,
                    isDark: isDark,
                    buttonSize: cfg.size.buttonSize,
                    helpText: "Task View (⌃⌥Tab)"
                ) {
                    Windows11TaskViewIcon(size: cfg.size.iconSize * 0.85, isDark: isDark)
                } action: {
                    NotificationCenter.default.post(name: .macBarOpenTaskView, object: nil)
                }
            }

            // Widgets sits in cluster when left-aligned
            if cfg.showWidgets && cfg.alignment == .left {
                WidgetsTaskbarButton(isDark: isDark, compact: cfg.size == .compact) {
                    controller.toggleFlyout(.widgets, on: screen)
                }
            }

            // Pinned & Running App Buttons
            ForEach(items) { item in
                TaskbarAppButton(
                    item: item,
                    size: cfg.size,
                    isVertical: false,
                    isDark: isDark,
                    accent: settings.accentColor,
                    showLabel: item.windowTitle != nil,
                    screen: screen,
                    draggedBundleID: $draggedBundleID
                )
            }
        }
    }

    @ViewBuilder
    private func searchControl(cfg: MacBarSettingsData, isDark: Bool) -> some View {
        let isSearchOpen = controller.activeFlyout.nameKey == "search"
        switch cfg.searchStyle {
        case .hidden:
            EmptyView()
        case .iconOnly:
            TaskbarIconButton(isActive: isSearchOpen, isDark: isDark, buttonSize: cfg.size.buttonSize, helpText: "Search") {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: cfg.size == .compact ? 14 : 16, weight: .medium))
                    .foregroundColor(isDark ? .white : .black)
            } action: {
                controller.toggleFlyout(.search(), on: screen)
            }
        case .iconAndLabel:
            Button {
                controller.toggleFlyout(.search(), on: screen)
            } label: {
                FluentHoverPill(isActive: isSearchOpen, isDark: isDark, cornerRadius: 16) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .medium))
                        Text("Search")
                            .font(.system(size: 12.5, weight: .regular))
                    }
                    .foregroundColor(isDark ? .white.opacity(0.92) : .black.opacity(0.85))
                    .padding(.horizontal, 12)
                    .frame(height: cfg.size == .compact ? 28 : 32)
                }
            }
            .buttonStyle(.plain)
        case .searchBox:
            Button {
                controller.toggleFlyout(.search(), on: screen)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(isDark ? .white.opacity(0.85) : .black.opacity(0.75))
                    Text("Search")
                        .font(.system(size: 12.5))
                        .foregroundColor(isDark ? .white.opacity(0.7) : .black.opacity(0.55))
                    Spacer(minLength: 10)
                    Image(systemName: "sparkles")
                        .font(.system(size: 11))
                        .foregroundColor(settings.accentColor)
                }
                .padding(.horizontal, 12)
                .frame(width: cfg.size == .compact ? 148 : 186, height: cfg.size == .compact ? 28 : 32)
                .background(
                    Capsule()
                        .fill(isDark ? Color.white.opacity(isSearchOpen ? 0.16 : 0.10) : Color.white.opacity(isSearchOpen ? 0.95 : 0.78))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSearchOpen ? settings.accentColor.opacity(0.85) : (isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)),
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - System Tray Horizontal (Right Edge)

    @ViewBuilder
    private func systemTrayHorizontal(cfg: MacBarSettingsData, isDark: Bool) -> some View {
        HStack(spacing: 2) {
            // Focus session live pill when active
            if system.focusSessionActive {
                Button {
                    controller.toggleFlyout(.calendarNotifications, on: screen)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .font(.system(size: 11))
                        Text(system.formattedFocusRemaining)
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(settings.accentColor))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 2)
            }

            // Tray Overflow Chevron (^)
            if cfg.showTrayOverflow {
                Button {
                    controller.toggleFlyout(.trayOverflow, on: screen)
                } label: {
                    FluentHoverPill(isActive: controller.activeFlyout == .trayOverflow, isDark: isDark, cornerRadius: 5) {
                        Image(systemName: controller.activeFlyout == .trayOverflow ? "chevron.down" : "chevron.up")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(isDark ? .white.opacity(0.88) : .black.opacity(0.75))
                            .frame(width: 26, height: cfg.size.buttonSize - 4)
                    }
                }
                .buttonStyle(.plain)
                .help("Show hidden icons")
            }

            // Keyboard Input Source (ENG / TUR)
            if cfg.showInputIndicator {
                Button {
                    controller.toggleFlyout(.inputSwitcher, on: screen)
                } label: {
                    FluentHoverPill(isActive: controller.activeFlyout == .inputSwitcher, isDark: isDark, cornerRadius: 5) {
                        Text(system.currentInputSource.shortCode)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(isDark ? .white.opacity(0.92) : .black.opacity(0.85))
                            .padding(.horizontal, 6)
                            .frame(height: cfg.size.buttonSize - 4)
                    }
                }
                .buttonStyle(.plain)
                .help(system.currentInputSource.localizedName)
            }

            // Unified Quick Settings Cluster (Wi-Fi + Volume + Battery)
            if cfg.showQuickSettings {
                Button {
                    controller.toggleFlyout(.quickSettings, on: screen)
                } label: {
                    FluentHoverPill(isActive: controller.activeFlyout == .quickSettings, isDark: isDark, cornerRadius: 5) {
                        HStack(spacing: 7) {
                            Image(systemName: system.wifiEnabled ? "wifi" : "wifi.slash")
                                .font(.system(size: 12.5))
                            Image(systemName: volumeSymbolName)
                                .font(.system(size: 12.5))
                            if system.hasBattery {
                                HStack(spacing: 2) {
                                    Image(systemName: batterySymbolName)
                                        .font(.system(size: 13))
                                    if cfg.size != .compact {
                                        Text("\(system.batteryLevel)%")
                                            .font(.system(size: 10.5).monospacedDigit())
                                    }
                                }
                            }
                        }
                        .foregroundColor(isDark ? .white.opacity(0.92) : .black.opacity(0.85))
                        .padding(.horizontal, 9)
                        .frame(height: cfg.size.buttonSize - 4)
                    }
                }
                .buttonStyle(.plain)
                .help("Quick Settings (⌃⌥A) — \(system.wifiSSID) • Volume \(Int(system.volume * 100))%")
            }

            // Clock, Date & Notification Badge
            Button {
                controller.toggleFlyout(.calendarNotifications, on: screen)
            } label: {
                FluentHoverPill(isActive: controller.activeFlyout == .calendarNotifications, isDark: isDark, cornerRadius: 5) {
                    HStack(spacing: 6) {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(formattedClockTime(cfg: cfg))
                                .font(.system(size: cfg.size == .compact ? 11 : 11.8, weight: .regular).monospacedDigit())
                            Text(formattedClockDate())
                                .font(.system(size: cfg.size == .compact ? 10 : 11.2, weight: .regular).monospacedDigit())
                        }
                        .foregroundColor(isDark ? .white.opacity(0.94) : .black.opacity(0.88))

                        if cfg.showNotificationCount {
                            ZStack {
                                if system.isDoNotDisturb {
                                    Image(systemName: "bell.slash.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(isDark ? .white.opacity(0.65) : .black.opacity(0.55))
                                } else if system.unreadNotificationCount > 0 {
                                    Text("\(min(99, system.unreadNotificationCount))")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(minWidth: 16, minHeight: 16)
                                        .padding(.horizontal, 3)
                                        .background(Circle().fill(settings.accentColor))
                                } else {
                                    Image(systemName: "bell")
                                        .font(.system(size: 12))
                                        .foregroundColor(isDark ? .white.opacity(0.75) : .black.opacity(0.65))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(height: cfg.size.buttonSize - 2)
                }
            }
            .buttonStyle(.plain)
            .help(clockTooltipText())

            // Far-Right Show Desktop Sliver
            if cfg.showDesktopSliver {
                ShowDesktopSliver(isDark: isDark) {
                    windowTracker.toggleShowDesktop()
                }
            }
        }
        .padding(.trailing, cfg.showDesktopSliver ? 0 : 8)
    }

    private var volumeSymbolName: String {
        if system.isMuted || system.volume <= 0.01 { return "speaker.slash.fill" }
        if system.volume < 0.33 { return "speaker.wave.1.fill" }
        if system.volume < 0.66 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    private var batterySymbolName: String {
        if system.isCharging { return "battery.100.bolt" }
        if system.batteryLevel > 80 { return "battery.100" }
        if system.batteryLevel > 55 { return "battery.75" }
        if system.batteryLevel > 30 { return "battery.50" }
        if system.batteryLevel > 12 { return "battery.25" }
        return "battery.0"
    }

    private func formattedClockTime(cfg: MacBarSettingsData) -> String {
        let fmt = DateFormatter()
        if cfg.use24HourClock {
            fmt.dateFormat = cfg.showClockSeconds ? "HH:mm:ss" : "HH:mm"
        } else {
            fmt.dateFormat = cfg.showClockSeconds ? "h:mm:ss a" : "h:mm a"
        }
        return fmt.string(from: system.currentTime)
    }

    private func formattedClockDate() -> String {
        let fmt = DateFormatter()
        fmt.dateStyle = .short
        fmt.timeStyle = .none
        return fmt.string(from: system.currentTime)
    }

    private func formattedShortDay() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "d MMM"
        return fmt.string(from: system.currentTime)
    }

    private func clockTooltipText() -> String {
        let full = DateFormatter()
        full.dateStyle = .full
        full.timeStyle = .short
        var lines = [full.string(from: system.currentTime)]
        for wc in settings.data.worldClocks.prefix(2) {
            if let tz = TimeZone(identifier: wc.timezoneID) {
                let f = DateFormatter()
                f.timeZone = tz
                f.timeStyle = .short
                lines.append("\(wc.city): \(f.string(from: system.currentTime))")
            }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Start Button (Left Click = Start Menu, Right Click = Win+X Power User Menu)

private struct StartTaskbarButton: View {
    let size: TaskbarSize
    let isActive: Bool
    let isDark: Bool
    let screen: NSScreen

    @State private var isPressed = false

    var body: some View {
        FluentHoverPill(isActive: isActive, isDark: isDark, cornerRadius: 5) {
            Windows11StartLogo(size: size.iconSize * 0.90, isPressed: isPressed)
                .frame(width: size.buttonSize, height: size.buttonSize)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            isPressed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { isPressed = false }
            TaskbarWindowController.shared.toggleFlyout(.start, on: screen)
        }
        .overlay(
            RightClickCatcher(
                onRightClick: {
                    TaskbarWindowController.shared.toggleFlyout(.winXMenu, on: screen)
                }
            )
        )
        .help("Start (⌥Space) — Right-click for Win+X Quick Menu")
    }
}

// MARK: - Widgets Button (Weather Pill)

private struct WidgetsTaskbarButton: View {
    let isDark: Bool
    let compact: Bool
    let action: () -> Void

    @ObservedObject var system = SystemServices.shared
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    var body: some View {
        Button(action: action) {
            FluentHoverPill(isActive: controller.activeFlyout == .widgets, isDark: isDark, cornerRadius: 5) {
                HStack(spacing: 7) {
                    Image(systemName: system.weather.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: compact ? 15 : 18))

                    VStack(alignment: .leading, spacing: 0) {
                        Text(system.weather.formattedTemp(useCelsius: settings.data.useCelsius))
                            .font(.system(size: compact ? 11 : 12, weight: .semibold))
                            .foregroundColor(isDark ? .white : .black)
                        if !compact {
                            Text(system.weather.conditionText)
                                .font(.system(size: 10))
                                .foregroundColor(isDark ? .white.opacity(0.68) : .black.opacity(0.62))
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 9)
                .frame(height: compact ? 32 : 38)
            }
        }
        .buttonStyle(.plain)
        .help("Widgets (⌃⌥W) — \(system.weather.city)")
    }
}

// MARK: - Taskbar App Button (With Pill Indicators, Stacked Cards, Drag/Drop, Hover Preview & Jump Lists)

private struct TaskbarAppButton: View {
    let item: TaskbarAppItem
    let size: TaskbarSize
    let isVertical: Bool
    let isDark: Bool
    let accent: Color
    let showLabel: Bool
    let screen: NSScreen
    @Binding var draggedBundleID: String?

    @State private var isHovered = false
    @State private var isDropTargeted = false
    @State private var bounceScale: CGFloat = 1.0

    var body: some View {
        ZStack(alignment: isVertical ? .leading : .bottom) {
            // Multi-window subtle stacked card plate behind icon (exact Win 11 cue!)
            if item.isRunning && item.windowCount > 1 && !showLabel {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.75)
                    )
                    .frame(width: size.buttonSize + 3, height: size.buttonSize)
                    .offset(x: 2, y: 0)
            }

            // Main Interactive Button Plate
            HStack(spacing: 7) {
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size.iconSize, height: size.iconSize)
                    .scaleEffect(bounceScale)
                    .opacity(item.isHidden ? 0.65 : 1.0)

                if showLabel, let title = item.windowTitle {
                    Text(title)
                        .font(.system(size: 12, weight: item.isActive ? .medium : .regular))
                        .foregroundColor(isDark ? .white.opacity(0.92) : .black.opacity(0.88))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 148, alignment: .leading)
                }
            }
            .padding(.horizontal, showLabel ? 10 : 0)
            .frame(minWidth: size.buttonSize)
            .frame(height: size.buttonSize)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(plateFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(
                        isDropTargeted ? accent : (item.isActive || isHovered ? (isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)) : Color.clear),
                        lineWidth: isDropTargeted ? 1.5 : 0.75
                    )
            )

            // Windows 11 Running State Pill Indicator
            if item.isRunning {
                if isVertical {
                    Capsule()
                        .fill(item.isActive ? accent : (isDark ? Color.white.opacity(0.50) : Color.black.opacity(0.45)))
                        .frame(width: 3, height: item.isActive ? 16 : 6)
                        .offset(x: 1)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: item.isActive)
                } else {
                    Capsule()
                        .fill(item.isActive ? accent : (isDark ? Color.white.opacity(0.52) : Color.black.opacity(0.45)))
                        .frame(width: item.isActive ? 16 : 6, height: 3)
                        .offset(y: -1)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: item.isActive)
                }
            }

            // Notification Badge (optional)
            if SettingsStore.shared.data.showBadges && item.badgeCount > 0 {
                Text("\(item.badgeCount)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 15, minHeight: 15)
                    .background(Circle().fill(Color.red))
                    .offset(x: 11, y: -22)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            let shift = NSEvent.modifierFlags.contains(.shift)
            triggerBounce()
            TaskbarWindowController.shared.hideHoverPreview(immediate: true)
            AppManager.shared.handleTaskbarAppClick(item, shiftPressed: shift)
        }
        .overlay(
            RightClickCatcher(
                onRightClick: {
                    let loc = NSEvent.mouseLocation
                    TaskbarWindowController.shared.toggleFlyout(.jumpList(item, loc), on: screen)
                },
                onMiddleClick: {
                    triggerBounce()
                    AppManager.shared.openNewWindow(for: item.bundleIdentifier, appURL: item.appURL)
                }
            )
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
            if hovering {
                let mouseLoc = NSEvent.mouseLocation
                TaskbarWindowController.shared.scheduleHoverPreview(for: item, anchorScreenPoint: mouseLoc, screen: screen)
            } else {
                TaskbarWindowController.shared.hideHoverPreview(immediate: false)
            }
        }
        .onDrag {
            draggedBundleID = item.bundleIdentifier
            return NSItemProvider(object: item.bundleIdentifier as NSString)
        }
        .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
            // 1. Reorder pinned apps if internal drag
            if let dragged = draggedBundleID, dragged != item.bundleIdentifier {
                SettingsStore.shared.reorderPinnedTaskbar(draggedID: dragged, targetID: item.bundleIdentifier)
                draggedBundleID = nil
                return true
            }
            // 2. External file drop from Finder -> open files with this app!
            var urls: [URL] = []
            let group = DispatchGroup()
            for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
                    if let rawData = data as? Data, let url = URL(dataRepresentation: rawData, relativeTo: nil) {
                        urls.append(url)
                    } else if let url = data as? URL {
                        urls.append(url)
                    }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if !urls.isEmpty {
                    AppManager.shared.openFiles(urls, withApp: item.bundleIdentifier, appURL: item.appURL)
                }
            }
            return true
        }
        .help(item.isRunning ? item.name : "\(item.name) (Pinned)")
    }

    private var plateFill: Color {
        if isDropTargeted {
            return accent.opacity(0.25)
        }
        if item.isActive {
            return isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
        }
        if isHovered {
            return isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.055)
        }
        if item.isRunning && showLabel {
            return isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03)
        }
        return .clear
    }

    private func triggerBounce() {
        withAnimation(.spring(response: 0.16, dampingFraction: 0.5)) {
            bounceScale = 0.82
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.55)) {
                bounceScale = 1.0
            }
        }
    }
}

// MARK: - Generic Taskbar Icon Button

private struct TaskbarIconButton<Icon: View>: View {
    let isActive: Bool
    let isDark: Bool
    let buttonSize: CGFloat
    let helpText: String
    @ViewBuilder let icon: () -> Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            FluentHoverPill(isActive: isActive, isDark: isDark, cornerRadius: 5) {
                icon()
                    .frame(width: buttonSize, height: buttonSize)
            }
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

// MARK: - Far-Right Show Desktop Sliver

private struct ShowDesktopSliver: View {
    let isDark: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(isHovered ? (isDark ? Color.white.opacity(0.15) : Color.black.opacity(0.12)) : Color.clear)
                Rectangle()
                    .fill(isHovered ? (isDark ? Color.white.opacity(0.45) : Color.black.opacity(0.35)) : (isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12)))
                    .frame(width: 1, height: 18)
            }
            .frame(width: 9, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Show desktop (⌃⌥D)")
    }
}

// MARK: - Reliable Right / Middle Mouse Click Overlay (Passes Left Click, Hover & Drag to SwiftUI)

struct RightClickCatcher: NSViewRepresentable {
    var onRightClick: () -> Void
    var onMiddleClick: (() -> Void)? = nil

    func makeNSView(context: Context) -> ClickCatcherNSView {
        let v = ClickCatcherNSView()
        v.onRightClick = onRightClick
        v.onMiddleClick = onMiddleClick
        return v
    }

    func updateNSView(_ nsView: ClickCatcherNSView, context: Context) {
        nsView.onRightClick = onRightClick
        nsView.onMiddleClick = onMiddleClick
    }
}

final class ClickCatcherNSView: NSView {
    var onRightClick: (() -> Void)?
    var onMiddleClick: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let type = NSApp.currentEvent?.type else { return nil }
        if type == .rightMouseDown || type == .otherMouseDown {
            return super.hitTest(point)
        }
        return nil
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?()
    }

    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 {
            onMiddleClick?()
        }
    }
}
