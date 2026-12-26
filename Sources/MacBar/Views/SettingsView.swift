import SwiftUI
import AppKit

enum SettingsSection: String, CaseIterable, Identifiable {
    case taskbar = "Taskbar"
    case startMenu = "Start"
    case personalization = "Colors & Theme"
    case macosIntegration = "macOS & Permissions"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .taskbar: return "dock.rectangle"
        case .startMenu: return "square.grid.2x2"
        case .personalization: return "paintbrush"
        case .macosIntegration: return "laptopcomputer.and.iphone"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var tracker = WindowTracker.shared

    @State private var selectedSection: SettingsSection = .taskbar

    var body: some View {
        let isDark = settings.isDarkModeActive

        HStack(spacing: 0) {
            // Left Windows 11 Settings Sidebar
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Windows11StartLogo(size: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("MacBar")
                            .font(.system(size: 15, weight: .bold))
                        Text("Windows 11 Taskbar for Mac")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 26)
                .padding(.bottom, 16)

                ForEach(SettingsSection.allCases) { sec in
                    Button {
                        selectedSection = sec
                    } label: {
                        HStack(spacing: 10) {
                            Capsule()
                                .fill(selectedSection == sec ? settings.accentColor : Color.clear)
                                .frame(width: 3, height: 18)
                            Image(systemName: sec.symbol)
                                .font(.system(size: 13.5))
                                .foregroundColor(selectedSection == sec ? settings.accentColor : .secondary)
                                .frame(width: 20)
                            Text(sec.rawValue)
                                .font(.system(size: 13, weight: selectedSection == sec ? .semibold : .regular))
                            Spacer()
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(selectedSection == sec ? (isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button("Reset to Defaults") {
                    settings.resetToDefaults()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(12)
            }
            .frame(width: 225)
            .background(isDark ? Color.black.opacity(0.20) : Color.black.opacity(0.03))

            Divider()

            // Right Settings Detail Page
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Personalization › \(selectedSection.rawValue)")
                        .font(.system(size: 22, weight: .bold))
                        .padding(.top, 16)

                    switch selectedSection {
                    case .taskbar:
                        taskbarSettingsContent(isDark: isDark)
                    case .startMenu:
                        startSettingsContent(isDark: isDark)
                    case .personalization:
                        personalizationContent(isDark: isDark)
                    case .macosIntegration:
                        macOSIntegrationContent(isDark: isDark)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 820, minHeight: 580)
        .preferredColorScheme(settings.resolvedColorScheme)
        .onAppear {
            tracker.checkPermissions()
            system.refreshDockAutoHideState()
            system.refreshLaunchAtLoginState()
        }
    }

    // MARK: - 1. Taskbar Page (Exact Win 11 Personalization > Taskbar)

    @ViewBuilder
    private func taskbarSettingsContent(isDark: Bool) -> some View {
        SettingsGroup(title: "Taskbar items", subtitle: "Show or hide buttons that appear on the taskbar", isDark: isDark) {
            SettingsRow(title: "Search", subtitle: "Choose how Search appears on the taskbar") {
                Picker("", selection: $settings.data.searchStyle) {
                    ForEach(SearchBarStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .frame(width: 190)
            }
            SettingsToggleRow(title: "Task view", subtitle: "Open Task View window overview or Mission Control", isOn: $settings.data.showTaskView)
            SettingsToggleRow(title: "Widgets", subtitle: "Show weather glance and open the Widgets board", isOn: $settings.data.showWidgets)
        }

        SettingsGroup(title: "System tray icons", subtitle: "Choose which system icons appear in the notification area", isDark: isDark) {
            SettingsToggleRow(title: "Hidden icon menu (^)", subtitle: "Show overflow chevron for quick macOS tools", isOn: $settings.data.showTrayOverflow)
            SettingsToggleRow(title: "Keyboard input indicator", subtitle: "Display active keyboard layout (ENG / TUR) and switcher", isOn: $settings.data.showInputIndicator)
            SettingsToggleRow(title: "Quick Settings cluster", subtitle: "Wi-Fi, Volume, and Battery panel button", isOn: $settings.data.showQuickSettings)
            SettingsToggleRow(title: "Show seconds in system tray clock", subtitle: "Display HH:mm:ss in taskbar clock", isOn: $settings.data.showClockSeconds)
            SettingsToggleRow(title: "Use 24-hour clock format", subtitle: "Switch between 24-hour and AM/PM format", isOn: $settings.data.use24HourClock)
            SettingsToggleRow(title: "Notification counter badge", subtitle: "Show unread notification badge next to clock", isOn: $settings.data.showNotificationCount)
        }

        SettingsGroup(title: "Taskbar behaviors", subtitle: "Taskbar alignment, position, combining, auto-hide, and multi-display", isDark: isDark) {
            SettingsRow(title: "Taskbar alignment", subtitle: "Align Start & pinned icons to Center or Left") {
                Picker("", selection: $settings.data.alignment) {
                    ForEach(TaskbarAlignment.allCases) { a in
                        Text(a.rawValue).tag(a)
                    }
                }
                .frame(width: 170)
            }

            SettingsRow(title: "Taskbar position (Win 11 25H2)", subtitle: "Dock the taskbar to any edge of your display") {
                Picker("", selection: $settings.data.position) {
                    ForEach(TaskbarPosition.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .frame(width: 170)
            }

            SettingsRow(title: "Taskbar size / Compact mode", subtitle: "Smaller taskbar buttons maximize screen space") {
                Picker("", selection: $settings.data.size) {
                    ForEach(TaskbarSize.allCases) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .frame(width: 170)
            }

            SettingsRow(title: "Combine taskbar buttons and hide labels", subtitle: "Group windows or display individual window titles") {
                Picker("", selection: $settings.data.combineButtons) {
                    ForEach(CombineButtonsMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .frame(width: 190)
            }

            SettingsToggleRow(title: "Automatically hide the taskbar", subtitle: "Collapse taskbar until pointer touches screen edge", isOn: $settings.data.autoHide)
            SettingsToggleRow(title: "Live hover window previews", subtitle: "Show window thumbnails when hovering running apps", isOn: $settings.data.enableHoverPreviews)
            SettingsToggleRow(title: "Show badges on taskbar apps", subtitle: "Display unread badges on supported apps", isOn: $settings.data.showBadges)
            SettingsToggleRow(title: "Show flashing on taskbar apps", subtitle: "Highlight background apps requesting attention", isOn: $settings.data.showFlashOnAttention)
            SettingsToggleRow(title: "Select the far corner of the taskbar to show the desktop", subtitle: "Enable Show Desktop click sliver on far right edge", isOn: $settings.data.showDesktopSliver)
            SettingsToggleRow(title: "Show my taskbar on all displays", subtitle: "Display synchronized Windows 11 taskbars across monitors", isOn: $settings.data.showOnAllDisplays)

            if settings.data.showOnAllDisplays {
                SettingsRow(title: "When using multiple displays, show my taskbar apps on", subtitle: "Control which apps appear on secondary displays") {
                    Picker("", selection: $settings.data.multiMonitorMode) {
                        ForEach(MultiMonitorButtonMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .frame(width: 240)
                }
            }

            SettingsToggleRow(title: "Use native macOS Mission Control for Task View", subtitle: "Otherwise opens MacBar's Windows 11 Task View grid", isOn: $settings.data.taskViewUsesNativeMissionControl)
        }
    }

    // MARK: - 2. Start Menu Page (Win 11 25H2 Granular Controls)

    @ViewBuilder
    private func startSettingsContent(isDark: Bool) -> some View {
        SettingsGroup(title: "Start layout (Windows 11 25H2)", subtitle: "Customize Start Menu sections, sizing, and All Apps views", isDark: isDark) {
            SettingsRow(title: "Start Menu size", subtitle: "Choose panel dimensions") {
                Picker("", selection: $settings.data.startMenuSize) {
                    ForEach(StartMenuSize.allCases) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .frame(width: 170)
            }

            SettingsRow(title: "All Apps default view", subtitle: "Category folders, Grid, or classic alphabetical List") {
                Picker("", selection: $settings.data.allAppsLayout) {
                    ForEach(AllAppsLayoutStyle.allCases) { l in
                        Text(l.rawValue).tag(l)
                    }
                }
                .frame(width: 170)
            }

            SettingsToggleRow(title: "Show Pinned section", subtitle: "Display pinned apps grid at top of Start", isOn: $settings.data.showStartPinned)
            SettingsToggleRow(title: "Show Recommended section", subtitle: "Display recently modified files and folders", isOn: $settings.data.showStartRecommended)
            SettingsToggleRow(title: "Show All Apps section", subtitle: "Continuous scrollable All Apps block inside Start", isOn: $settings.data.showStartAllApps)
            SettingsToggleRow(title: "Show recently opened files", subtitle: "Track Desktop, Documents & Downloads in Recommended", isOn: $settings.data.trackRecentFiles)
            SettingsToggleRow(title: "Show user profile and name", subtitle: "Display macOS account avatar in Start footer", isOn: $settings.data.showUserProfileInStart)
            SettingsToggleRow(title: "Show quick folder shortcuts", subtitle: "Home, Downloads, Documents, and Settings buttons in Start footer", isOn: $settings.data.showQuickFoldersInStart)
        }
    }

    // MARK: - 3. Personalization Page

    @ViewBuilder
    private func personalizationContent(isDark: Bool) -> some View {
        SettingsGroup(title: "Mode & Appearance", subtitle: "Windows 11 Mica / Acrylic material and theme", isDark: isDark) {
            SettingsRow(title: "Choose your mode", subtitle: "Match macOS appearance or force Dark / Light") {
                Picker("", selection: $settings.data.themeMode) {
                    ForEach(ThemeMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .frame(width: 170)
            }

            SettingsToggleRow(title: "Show accent color on Start and taskbar", subtitle: "Tint the taskbar surface with your chosen Windows accent color", isOn: $settings.data.showAccentOnTaskbar)

            SettingsRow(title: "Surface opacity", subtitle: "Adjust Acrylic/Mica tint intensity") {
                HStack {
                    Slider(value: $settings.data.transparencyIntensity, in: 0.2...1.0)
                        .frame(width: 160)
                    Text("\(Int(settings.data.transparencyIntensity * 100))%")
                        .font(.system(size: 11.5).monospacedDigit())
                        .frame(width: 36)
                }
            }
        }

        SettingsGroup(title: "Accent color", subtitle: "Applies to active app indicator pills, sliders, toggles, and focus badges", isDark: isDark) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                ForEach(AccentColorOption.presets) { preset in
                    let selected = settings.data.accentColorHex.lowercased() == preset.hex.lowercased()
                    Button {
                        settings.data.accentColorHex = preset.hex
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .opacity(selected ? 1 : 0)
                                )
                            Text(preset.name)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(8)
                        .fluentInnerCard(isDark: isDark, cornerRadius: 7)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(selected ? preset.color : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: - 4. macOS Integration & Permissions

    @ViewBuilder
    private func macOSIntegrationContent(isDark: Bool) -> some View {
        SettingsGroup(title: "macOS Permissions", subtitle: "Grant permissions for full per-window management and live hover thumbnails", isDark: isDark) {
            SettingsRow(
                title: "Accessibility Permission",
                subtitle: tracker.hasAccessibilityPermission ? "Granted — per-window focus, minimize, close & titles active" : "Needed to close/focus individual windows and read exact window titles"
            ) {
                if tracker.hasAccessibilityPermission {
                    Label("Granted", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 12.5, weight: .semibold))
                } else {
                    Button("Grant Access") {
                        tracker.requestAccessibilityPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(settings.accentColor)
                }
            }

            SettingsRow(
                title: "Screen Recording Permission",
                subtitle: tracker.hasScreenRecordingPermission ? "Granted — live pixel-accurate window hover thumbnails active" : "Optional — enables live window preview screenshots on taskbar hover"
            ) {
                if tracker.hasScreenRecordingPermission {
                    Label("Granted", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 12.5, weight: .semibold))
                } else {
                    Button("Grant Access") {
                        tracker.requestScreenRecordingPermission()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }

        SettingsGroup(title: "Startup & macOS Dock", subtitle: "Automatically launch MacBar on boot/login and manage native macOS Dock", isDark: isDark) {
            SettingsRow(
                title: "Launch MacBar automatically at login",
                subtitle: "Starts MacBar automatically whenever your Mac restarts or powers on"
            ) {
                Toggle("", isOn: Binding(
                    get: { system.isLaunchAtLoginEnabled },
                    set: { system.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
            }

            SettingsRow(
                title: "Auto-hide native macOS Dock",
                subtitle: "Toggles macOS Dock auto-hide cleanly (you can restore anytime)"
            ) {
                Toggle("", isOn: Binding(
                    get: { system.isMacOSDockAutoHidden },
                    set: { system.setMacOSDockAutoHide($0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
            }
        }

        SettingsGroup(title: "Keyboard Shortcuts (Windows 11 Parity)", subtitle: "Global shortcuts active anywhere in macOS", isDark: isDark) {
            SettingsToggleRow(title: "Enable global keyboard shortcuts", subtitle: "Activate Start, Search, Quick Settings, Run, and Show Desktop via hotkeys", isOn: Binding(
                get: { settings.data.enableGlobalHotkeys },
                set: {
                    settings.data.enableGlobalHotkeys = $0
                    if $0 { GlobalHotkeyManager.shared.registerAll() }
                    else { GlobalHotkeyManager.shared.unregisterAll() }
                }
            ))

            VStack(spacing: 6) {
                shortcutRow("Open Start Menu", keys: "⌥ Space")
                shortcutRow("Open Search", keys: "⌃ ⌥ S")
                shortcutRow("Open Quick Settings", keys: "⌃ ⌥ A")
                shortcutRow("Open Calendar & Notifications", keys: "⌃ ⌥ N")
                shortcutRow("Open Widgets Board", keys: "⌃ ⌥ W")
                shortcutRow("Show Desktop", keys: "⌃ ⌥ D")
                shortcutRow("Open Run Dialog", keys: "⌃ ⌥ R")
                shortcutRow("Open Task View", keys: "⌃ ⌥ Tab")
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func shortcutRow(_ label: String, keys: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            Spacer()
            Text(keys)
                .font(.system(size: 11.5, weight: .semibold).monospaced())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.gray.opacity(0.18)))
        }
    }
}

private struct SettingsGroup<Content: View>: View {
    let title: String
    let subtitle: String
    let isDark: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
            }
            VStack(spacing: 1) {
                content()
            }
            .padding(12)
            .fluentInnerCard(isDark: isDark, cornerRadius: 10)
        }
    }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            Spacer()
            control()
        }
        .padding(.vertical, 7)
    }
}

private struct SettingsToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}
