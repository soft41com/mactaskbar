import SwiftUI
import AppKit

enum SearchTab: String, CaseIterable, Identifiable {
    case all = "All"
    case apps = "Apps"
    case documents = "Documents"
    case settings = "Settings"
    case web = "Web"

    var id: String { rawValue }
}

struct SettingsDeepLink: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let subtitle: String
    let symbol: String
    let anchor: String? // nil opens MacBar settings
}

struct SearchFlyoutView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var appManager = AppManager.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var query: String
    @State private var selectedTab: SearchTab = .all
    @State private var selectedApp: InstalledApp? = nil
    @State private var selectedFile: RecentFileItem? = nil
    @FocusState private var isSearchFocused: Bool

    init(initialQuery: String = "") {
        _query = State(initialValue: initialQuery)
    }

    private let settingsLinks: [SettingsDeepLink] = [
        SettingsDeepLink(title: "Taskbar settings", subtitle: "MacBar • Personalization", symbol: "dock.rectangle", anchor: nil),
        SettingsDeepLink(title: "Wi-Fi & Network", subtitle: "macOS System Settings", symbol: "wifi", anchor: "com.apple.wifi-settings-extension"),
        SettingsDeepLink(title: "Bluetooth", subtitle: "macOS System Settings", symbol: "dot.radiowaves.left.and.right", anchor: "com.apple.BluetoothSettings"),
        SettingsDeepLink(title: "Displays", subtitle: "macOS System Settings", symbol: "display", anchor: "com.apple.Displays-Settings.extension"),
        SettingsDeepLink(title: "Sound", subtitle: "macOS System Settings", symbol: "speaker.wave.2", anchor: "com.apple.Sound-Settings.extension"),
        SettingsDeepLink(title: "Appearance & Dark Mode", subtitle: "macOS System Settings", symbol: "paintbrush", anchor: "com.apple.Appearance-Settings.extension"),
        SettingsDeepLink(title: "Battery & Energy", subtitle: "macOS System Settings", symbol: "battery.100", anchor: "com.apple.Battery-Settings.extension"),
        SettingsDeepLink(title: "Privacy & Security", subtitle: "macOS System Settings", symbol: "hand.raised", anchor: "com.apple.settings.PrivacySecurity.extension")
    ]

    var body: some View {
        let isDark = settings.isDarkModeActive

        VStack(spacing: 0) {
            // Search Box Header
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(settings.accentColor)
                TextField("Type here to search apps, files, settings, math, or web", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($isSearchFocused)
                    .onChange(of: query) { _, newVal in
                        appManager.searchSpotlight(query: newVal)
                        selectedApp = matchingApps.first
                        selectedFile = nil
                    }
                    .onSubmit {
                        triggerPrimaryAction()
                    }
                if !query.isEmpty {
                    Button {
                        query = ""
                        appManager.spotlightResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(isDark ? Color.black.opacity(0.30) : Color.white.opacity(0.90))
            )
            .overlay(
                Capsule()
                    .strokeBorder(settings.accentColor.opacity(0.75), lineWidth: 1.5)
            )
            .padding(.horizontal, 20)
            .padding(.top, 18)

            // Category Filter Tabs
            HStack(spacing: 6) {
                ForEach(SearchTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: selectedTab == tab ? .semibold : .regular))
                                .foregroundColor(selectedTab == tab ? (isDark ? .white : .black) : .secondary)
                            Capsule()
                                .fill(selectedTab == tab ? settings.accentColor : Color.clear)
                                .frame(width: 24, height: 2.5)
                        }
                        .padding(.horizontal, 10)
                        .padding(.top, 8)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 16)

            Divider().opacity(0.2)

            // Split View: Left Results List + Right Preview Pane (Authentic Win 11 Search!)
            HStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        // Instant Calculator Card
                        if let mathResult = appManager.evaluateMathExpression(query) {
                            HStack {
                                Image(systemName: "equal.circle.fill")
                                    .font(.system(size: 26))
                                    .foregroundColor(settings.accentColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("= \(mathResult)")
                                        .font(.system(size: 20, weight: .bold))
                                    Text("Calculator • \(query)")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Copy") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(mathResult, forType: .string)
                                    controller.closeFlyout()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(settings.accentColor)
                            }
                            .padding(12)
                            .fluentInnerCard(isDark: isDark, cornerRadius: 8)
                        }

                        if query.trimmingCharacters(in: .whitespaces).isEmpty {
                            // Top Apps & Recent when empty
                            Text("Top apps")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.secondary)
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                ForEach(topApps) { app in
                                    Button {
                                        appManager.launchApp(bundleID: app.bundleIdentifier, url: app.url)
                                        controller.closeFlyout()
                                    } label: {
                                        VStack(spacing: 6) {
                                            Image(nsImage: app.icon)
                                                .resizable()
                                                .frame(width: 32, height: 32)
                                            Text(app.name)
                                                .font(.system(size: 11.5))
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .fluentInnerCard(isDark: isDark, cornerRadius: 8)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("Quick searches")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                            ForEach(settingsLinks.prefix(4)) { link in
                                settingsRow(link, isDark: isDark)
                            }
                        } else {
                            // Apps matches
                            if (selectedTab == .all || selectedTab == .apps) && !matchingApps.isEmpty {
                                Text("Apps")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.secondary)
                                ForEach(matchingApps.prefix(8)) { app in
                                    Button {
                                        appManager.launchApp(bundleID: app.bundleIdentifier, url: app.url)
                                        controller.closeFlyout()
                                    } label: {
                                        FluentHoverPill(isActive: selectedApp?.id == app.id, isDark: isDark, cornerRadius: 6) {
                                            HStack(spacing: 10) {
                                                Image(nsImage: app.icon)
                                                    .resizable()
                                                    .frame(width: 26, height: 26)
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(app.name)
                                                        .font(.system(size: 13, weight: .medium))
                                                    Text("App • \(app.category.rawValue)")
                                                        .font(.system(size: 10.5))
                                                        .foregroundColor(.secondary)
                                                }
                                                Spacer()
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 6)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .onHover { hovering in
                                        if hovering {
                                            selectedApp = app
                                            selectedFile = nil
                                        }
                                    }
                                }
                            }

                            // Settings matches
                            if (selectedTab == .all || selectedTab == .settings) && !matchingSettings.isEmpty {
                                Text("Settings")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.secondary)
                                ForEach(matchingSettings) { link in
                                    settingsRow(link, isDark: isDark)
                                }
                            }

                            // Spotlight Documents & Folders
                            if (selectedTab == .all || selectedTab == .documents) && !appManager.spotlightResults.isEmpty {
                                Text("Documents & Folders")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.secondary)
                                ForEach(appManager.spotlightResults.prefix(10)) { file in
                                    Button {
                                        NSWorkspace.shared.open(file.url)
                                        controller.closeFlyout()
                                    } label: {
                                        FluentHoverPill(isActive: selectedFile?.id == file.id, isDark: isDark, cornerRadius: 6) {
                                            HStack(spacing: 10) {
                                                Image(nsImage: file.icon)
                                                    .resizable()
                                                    .frame(width: 24, height: 24)
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(file.name)
                                                        .font(.system(size: 12.5, weight: .medium))
                                                        .lineLimit(1)
                                                    Text(file.url.deletingLastPathComponent().path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"))
                                                        .font(.system(size: 10))
                                                        .foregroundColor(.secondary)
                                                        .lineLimit(1)
                                                }
                                                Spacer()
                                            }
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .onHover { hovering in
                                        if hovering {
                                            selectedFile = file
                                            selectedApp = nil
                                        }
                                    }
                                }
                            }

                            // Web Search option
                            if selectedTab == .all || selectedTab == .web {
                                Text("Search the web")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.secondary)
                                Button {
                                    openWebSearch(query)
                                } label: {
                                    FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                                        HStack(spacing: 10) {
                                            Image(systemName: "globe")
                                                .font(.system(size: 18))
                                                .foregroundColor(settings.accentColor)
                                                .frame(width: 26)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(query)
                                                    .font(.system(size: 13, weight: .medium))
                                                Text("See web results in browser")
                                                    .font(.system(size: 10.5))
                                                    .foregroundColor(.secondary)
                                            }
                                            Spacer()
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                }
                .frame(width: 390)

                Divider().opacity(0.2)

                // Right Preview & Actions Pane
                previewPane(isDark: isDark)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 700, height: 620)
        .fluentFlyoutSurface(cornerRadius: 12)
        .onAppear {
            isSearchFocused = true
            if !query.isEmpty {
                appManager.searchSpotlight(query: query)
            }
            selectedApp = matchingApps.first ?? topApps.first
        }
    }

    @ViewBuilder
    private func previewPane(isDark: Bool) -> some View {
        VStack(spacing: 14) {
            if let app = selectedApp {
                Spacer().frame(height: 16)
                Image(nsImage: app.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 64, height: 64)
                VStack(spacing: 4) {
                    Text(app.name)
                        .font(.system(size: 16, weight: .semibold))
                    Text("macOS Application\(app.version.map { " • v\($0)" } ?? "")")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }

                Divider().padding(.horizontal, 20).opacity(0.2)

                VStack(alignment: .leading, spacing: 6) {
                    PreviewActionRow(symbol: "arrow.up.right.square", title: "Open", isDark: isDark) {
                        appManager.launchApp(bundleID: app.bundleIdentifier, url: app.url)
                        controller.closeFlyout()
                    }
                    PreviewActionRow(
                        symbol: settings.isPinnedToTaskbar(app.bundleIdentifier) ? "pin.slash" : "pin",
                        title: settings.isPinnedToTaskbar(app.bundleIdentifier) ? "Unpin from taskbar" : "Pin to taskbar",
                        isDark: isDark
                    ) {
                        settings.togglePinTaskbar(app.bundleIdentifier)
                    }
                    PreviewActionRow(
                        symbol: settings.isPinnedToStart(app.bundleIdentifier) ? "star.slash" : "star",
                        title: settings.isPinnedToStart(app.bundleIdentifier) ? "Unpin from Start" : "Pin to Start",
                        isDark: isDark
                    ) {
                        settings.togglePinStart(app.bundleIdentifier)
                    }
                    PreviewActionRow(symbol: "folder", title: "Open file location", isDark: isDark) {
                        appManager.revealInFinder(url: app.url)
                        controller.closeFlyout()
                    }
                }
                .padding(.horizontal, 16)

                Spacer()
            } else if let file = selectedFile {
                Spacer().frame(height: 16)
                Image(nsImage: file.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 58, height: 58)
                VStack(spacing: 4) {
                    Text(file.name)
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text("Modified \(file.relativeTimeString)")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)

                Divider().padding(.horizontal, 20).opacity(0.2)

                VStack(alignment: .leading, spacing: 6) {
                    PreviewActionRow(symbol: "arrow.up.right.square", title: "Open", isDark: isDark) {
                        NSWorkspace.shared.open(file.url)
                        controller.closeFlyout()
                    }
                    PreviewActionRow(symbol: "folder", title: "Open file location", isDark: isDark) {
                        appManager.revealInFinder(url: file.url)
                        controller.closeFlyout()
                    }
                    PreviewActionRow(symbol: "doc.on.doc", title: "Copy full path", isDark: isDark) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(file.url.path, forType: .string)
                        controller.closeFlyout()
                    }
                }
                .padding(.horizontal, 16)

                Spacer()
            } else {
                Spacer()
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 32))
                    .foregroundColor(.secondary.opacity(0.5))
                Text("Select an item to preview actions")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Spacer()
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private func settingsRow(_ link: SettingsDeepLink, isDark: Bool) -> some View {
        Button {
            if let anchor = link.anchor {
                system.openSystemSettings(anchor)
                controller.closeFlyout()
            } else {
                controller.openSettingsWindow()
            }
        } label: {
            FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                HStack(spacing: 10) {
                    Image(systemName: link.symbol)
                        .font(.system(size: 15))
                        .foregroundColor(settings.accentColor)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(link.title)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(link.subtitle)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var topApps: [InstalledApp] {
        settings.data.pinnedTaskbarApps.compactMap { appManager.installedApp(for: $0) }
    }

    private var matchingApps: [InstalledApp] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return appManager.installedApps.filter {
            $0.name.lowercased().contains(q) || $0.bundleIdentifier.lowercased().contains(q)
        }
    }

    private var matchingSettings: [SettingsDeepLink] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return settingsLinks.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    private func triggerPrimaryAction() {
        if let app = matchingApps.first {
            appManager.launchApp(bundleID: app.bundleIdentifier, url: app.url)
            controller.closeFlyout()
        } else if let file = appManager.spotlightResults.first {
            NSWorkspace.shared.open(file.url)
            controller.closeFlyout()
        } else if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            openWebSearch(query)
        }
    }

    private func openWebSearch(_ q: String) {
        let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
        if let url = URL(string: "https://www.google.com/search?q=\(encoded)") {
            NSWorkspace.shared.open(url)
            controller.closeFlyout()
        }
    }
}

private struct PreviewActionRow: View {
    let symbol: String
    let title: String
    let isDark: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                HStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.system(size: 13))
                        .frame(width: 18)
                    Text(title)
                        .font(.system(size: 12.5))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
            }
        }
        .buttonStyle(.plain)
    }
}
