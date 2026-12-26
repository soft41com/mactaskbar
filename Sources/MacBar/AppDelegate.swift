import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as accessory app (no macOS Dock icon for MacBar itself)
        NSApp.setActivationPolicy(.accessory)

        // Bootstrap all services
        _ = SettingsStore.shared
        _ = AppManager.shared
        _ = WindowTracker.shared
        SystemServices.shared.ensureLaunchAtLoginDefault()
        TaskbarWindowController.shared.start()
        GlobalHotkeyManager.shared.registerAll()

        setupMenuBarStatusItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        GlobalHotkeyManager.shared.unregisterAll()
    }

    private func setupMenuBarStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            btn.image = NSImage(systemSymbolName: "apple.logo", accessibilityDescription: "MacBar")
            btn.toolTip = "MacBar — Windows 11 Taskbar for macOS"
        }

        let menu = NSMenu()
        menu.addItem(withTitle: "MacBar (Windows 11 Taskbar)", action: nil, keyEquivalent: "")
        menu.addItem(.separator())

        let startItem = NSMenuItem(title: "Open Start Menu", action: #selector(openStart), keyEquivalent: "")
        startItem.target = self
        menu.addItem(startItem)

        let settingsItem = NSMenuItem(title: "Taskbar Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let runItem = NSMenuItem(title: "Run Dialog...", action: #selector(openRun), keyEquivalent: "r")
        runItem.target = self
        menu.addItem(runItem)

        let taskViewItem = NSMenuItem(title: "Task View", action: #selector(openTaskView), keyEquivalent: "")
        taskViewItem.target = self
        menu.addItem(taskViewItem)

        menu.addItem(.separator())

        let rebuildItem = NSMenuItem(title: "Refresh Taskbars", action: #selector(rebuildTaskbars), keyEquivalent: "")
        rebuildItem.target = self
        menu.addItem(rebuildItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit MacBar", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    @objc private func openStart() {
        TaskbarWindowController.shared.toggleFlyout(.start)
    }

    @objc private func openSettings() {
        TaskbarWindowController.shared.openSettingsWindow()
    }

    @objc private func openRun() {
        TaskbarWindowController.shared.openRunDialog()
    }

    @objc private func openTaskView() {
        NotificationCenter.default.post(name: .macBarOpenTaskView, object: nil)
    }

    @objc private func rebuildTaskbars() {
        AppManager.shared.scanInstalledApps()
        AppManager.shared.refreshRunningApps()
        WindowTracker.shared.refreshWindows()
        TaskbarWindowController.shared.rebuildTaskbars()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
