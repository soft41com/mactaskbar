import SwiftUI
import AppKit

// MARK: - 1. System Tray Overflow Menu (^)

struct TrayOverflowView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    var body: some View {
        let isDark = settings.isDarkModeActive
        let tools: [(String, String, () -> Void)] = [
            ("Activity Monitor", "waveform.path.ecg", { system.openActivityMonitor(); controller.closeFlyout() }),
            ("Terminal", "terminal.fill", { system.openTerminal(); controller.closeFlyout() }),
            ("Snipping Tool", "scissors", { controller.closeFlyout(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { system.triggerScreenshotTool() } }),
            ("Disk Utility", "internaldrive.fill", { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app")); controller.closeFlyout() }),
            ("System Settings", "gearshape.2.fill", { system.openSystemSettings(); controller.closeFlyout() }),
            ("MacBar Settings", "slider.horizontal.3", { controller.openSettingsWindow() }),
            ("Toggle macOS Dock", "dock.rectangle", { system.setMacOSDockAutoHide(!system.isMacOSDockAutoHidden); controller.closeFlyout() }),
            ("Run Dialog", "play.rectangle.fill", { controller.openRunDialog() })
        ]

        VStack(alignment: .leading, spacing: 10) {
            Text("System tray utilities")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 8) {
                ForEach(tools, id: \.0) { tool in
                    Button(action: tool.2) {
                        FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                            Image(systemName: tool.1)
                                .font(.system(size: 15))
                                .foregroundColor(isDark ? .white.opacity(0.9) : .black.opacity(0.85))
                                .frame(width: 44, height: 42)
                        }
                    }
                    .buttonStyle(.plain)
                    .help(tool.0)
                }
            }
        }
        .padding(14)
        .frame(width: 224)
        .fluentFlyoutSurface(cornerRadius: 10)
    }
}

// MARK: - 2. Keyboard Input Source Switcher Flyout

struct InputSwitcherView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    var body: some View {
        let isDark = settings.isDarkModeActive

        VStack(alignment: .leading, spacing: 8) {
            Text("Keyboard layout")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 6)

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(system.availableInputSources) { src in
                        Button {
                            system.selectInputSource(src)
                            controller.closeFlyout()
                        } label: {
                            FluentHoverPill(isActive: src.isSelected, isDark: isDark, cornerRadius: 7) {
                                HStack(spacing: 10) {
                                    Text(src.shortCode)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(src.isSelected ? .white : settings.accentColor)
                                        .frame(width: 34, height: 24)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(src.isSelected ? settings.accentColor : settings.accentColor.opacity(0.15))
                                        )
                                    Text(src.localizedName)
                                        .font(.system(size: 12.5, weight: src.isSelected ? .semibold : .regular))
                                        .lineLimit(1)
                                    Spacer()
                                    if src.isSelected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(settings.accentColor)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 260)
        .fluentFlyoutSurface(cornerRadius: 10)
        .onAppear {
            system.refreshInputSources()
        }
    }
}

// MARK: - 3. Windows 11 Power User Menu (Right-Click Start Button / Win+X)

struct WinXPowerMenuView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    var body: some View {
        let isDark = settings.isDarkModeActive

        VStack(alignment: .leading, spacing: 2) {
            menuRow("Installed apps", symbol: "square.grid.2x2", isDark: isDark) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
                controller.closeFlyout()
            }
            menuRow("System & About Mac", symbol: "desktopcomputer", isDark: isDark) {
                system.openSystemSettings("com.apple.SystemProfiler.AboutExtension")
                controller.closeFlyout()
            }
            menuRow("Disk Utility", symbol: "internaldrive", isDark: isDark) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app"))
                controller.closeFlyout()
            }
            menuRow("Network Connections", symbol: "wifi", isDark: isDark) {
                system.openWiFiSettings()
                controller.closeFlyout()
            }
            Divider().padding(.vertical, 3).opacity(0.2)

            menuRow("Terminal", symbol: "terminal", isDark: isDark) {
                system.openTerminal()
                controller.closeFlyout()
            }
            menuRow("Task Manager", symbol: "waveform.path.ecg", isDark: isDark) {
                system.openActivityMonitor()
                controller.closeFlyout()
            }
            menuRow("Settings (MacBar)", symbol: "gearshape", isDark: isDark) {
                controller.openSettingsWindow()
            }
            menuRow("File Explorer (Finder)", symbol: "folder", isDark: isDark) {
                NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser)
                controller.closeFlyout()
            }
            menuRow("Search", symbol: "magnifyingglass", isDark: isDark) {
                controller.showFlyout(.search())
            }
            menuRow("Run", symbol: "play.rectangle", isDark: isDark) {
                controller.openRunDialog()
            }
            Divider().padding(.vertical, 3).opacity(0.2)

            menuRow("Sleep", symbol: "moon", isDark: isDark) {
                controller.closeFlyout()
                system.sleepMac()
            }
            menuRow("Lock Screen", symbol: "lock", isDark: isDark) {
                controller.closeFlyout()
                system.lockScreen()
            }
            menuRow("Desktop", symbol: "menubar.dock.rectangle", isDark: isDark) {
                controller.closeFlyout()
                WindowTracker.shared.toggleShowDesktop()
            }
        }
        .padding(8)
        .frame(width: 248)
        .fluentFlyoutSurface(cornerRadius: 10)
    }

    @ViewBuilder
    private func menuRow(_ title: String, symbol: String, isDark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                HStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                        .frame(width: 18)
                    Text(title)
                        .font(.system(size: 12.5))
                        .foregroundColor(isDark ? .white : .black)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6.5)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 4. Windows 11 Jump List (Right-Click Taskbar App Icon)

struct JumpListView: View {
    let item: TaskbarAppItem

    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var appManager = AppManager.shared
    @ObservedObject var tracker = WindowTracker.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    var body: some View {
        let isDark = settings.isDarkModeActive
        let windows = tracker.windows(for: item.bundleIdentifier)

        VStack(alignment: .leading, spacing: 3) {
            // App Header
            HStack(spacing: 8) {
                Image(nsImage: item.icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(item.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            // Open Windows Section (Jump directly to window!)
            if !windows.isEmpty {
                Divider().opacity(0.18)
                Text("Open windows")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.top, 3)

                ForEach(windows.prefix(4)) { win in
                    jumpRow(win.title.isEmpty ? item.name : win.title, symbol: "macwindow", isDark: isDark) {
                        tracker.focusWindow(windowID: win.id, pid: win.ownerPID)
                        controller.closeFlyout()
                    }
                }
            }

            Divider().opacity(0.18).padding(.vertical, 2)

            // Tasks
            jumpRow("New window", symbol: "plus.rectangle.on.rectangle", isDark: isDark) {
                appManager.openNewWindow(for: item.bundleIdentifier, appURL: item.appURL)
                controller.closeFlyout()
            }

            jumpRow(
                settings.isPinnedToTaskbar(item.bundleIdentifier) ? "Unpin from taskbar" : "Pin to taskbar",
                symbol: settings.isPinnedToTaskbar(item.bundleIdentifier) ? "pin.slash" : "pin",
                isDark: isDark
            ) {
                settings.togglePinTaskbar(item.bundleIdentifier)
                controller.closeFlyout()
            }

            if let url = item.appURL {
                jumpRow("Show in Finder", symbol: "folder", isDark: isDark) {
                    appManager.revealInFinder(url: url)
                    controller.closeFlyout()
                }
            }

            if item.isRunning {
                Divider().opacity(0.18).padding(.vertical, 2)

                jumpRow(item.isHidden ? "Show app" : "Minimize / Hide", symbol: "minus.rectangle", isDark: isDark) {
                    if item.isHidden {
                        appManager.handleTaskbarAppClick(item)
                    } else {
                        appManager.hideApp(bundleID: item.bundleIdentifier)
                    }
                    controller.closeFlyout()
                }

                jumpRow("Close window / Quit", symbol: "xmark.circle", isDark: isDark) {
                    appManager.quitApp(bundleID: item.bundleIdentifier)
                    controller.closeFlyout()
                }

                // Windows 11 Developer "End task" on taskbar right-click!
                jumpRow("End task (Force Quit)", symbol: "exclamationmark.octagon", tint: Color(hex: "#E74856"), isDark: isDark) {
                    appManager.forceQuitApp(bundleID: item.bundleIdentifier)
                    controller.closeFlyout()
                }
            }
        }
        .padding(8)
        .frame(width: 254)
        .fluentFlyoutSurface(cornerRadius: 10)
    }

    @ViewBuilder
    private func jumpRow(_ title: String, symbol: String, tint: Color? = nil, isDark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                HStack(spacing: 9) {
                    Image(systemName: symbol)
                        .font(.system(size: 12))
                        .foregroundColor(tint ?? .secondary)
                        .frame(width: 16)
                    Text(title)
                        .font(.system(size: 12))
                        .foregroundColor(tint ?? (isDark ? .white : .black))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 5. Windows 11 Run Dialog (Win + R)

struct RunDialogView: View {
    var onClose: () -> Void

    @ObservedObject var settings = SettingsStore.shared
    @State private var command: String = ""
    @State private var statusMessage: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 32))
                    .foregroundColor(settings.accentColor)
                Text("Type the name of an application, folder, URL, or macOS command, and MacBar will open it for you.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Text("Open:")
                    .font(.system(size: 12.5, weight: .medium))
                TextField("e.g. Safari, ~/Downloads, https://apple.com, terminal", text: $command)
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
                    .onSubmit(executeCommand)
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.system(size: 11))
                    .foregroundColor(.red)
            }

            Spacer()

            HStack {
                Spacer()
                Button("OK") {
                    executeCommand()
                }
                .buttonStyle(.borderedProminent)
                .tint(settings.accentColor)
                .keyboardShortcut(.defaultAction)

                Button("Cancel") {
                    onClose()
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .padding(.top, 12)
        .frame(width: 430, height: 215)
        .preferredColorScheme(settings.resolvedColorScheme)
        .onAppear {
            isFocused = true
            statusMessage = ""
        }
    }

    private func executeCommand() {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // 1. Web URL
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://"), let url = URL(string: trimmed) {
            NSWorkspace.shared.open(url)
            onClose()
            return
        }

        // 2. Local path (~/... or /...)
        let expanded = (trimmed as NSString).expandingTildeInPath
        if FileManager.default.fileExists(atPath: expanded) {
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
            onClose()
            return
        }

        // 3. Matching installed macOS App
        if let app = AppManager.shared.installedApps.first(where: { $0.name.lowercased() == trimmed.lowercased() || $0.name.lowercased().contains(trimmed.lowercased()) }) {
            AppManager.shared.launchApp(bundleID: app.bundleIdentifier, url: app.url)
            onClose()
            return
        }

        // 4. Common Windows shortcuts translated to macOS!
        switch trimmed.lowercased() {
        case "cmd", "wt", "powershell", "terminal":
            SystemServices.shared.openTerminal()
            onClose()
            return
        case "taskmgr":
            SystemServices.shared.openActivityMonitor()
            onClose()
            return
        case "calc":
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calculator.app"))
            onClose()
            return
        case "notepad":
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Notes.app"))
            onClose()
            return
        case "explorer":
            NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser)
            onClose()
            return
        default:
            // Run via /usr/bin/open or zsh
            SystemServices.shared.runShellAsync("/bin/zsh", args: ["-c", "open -a \"\(trimmed)\" || (\(trimmed))"])
            onClose()
        }
    }
}
