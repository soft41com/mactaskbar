import SwiftUI
import AppKit

struct StartMenuView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var appManager = AppManager.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var searchText: String = ""
    @State private var expandedCategory: AppCategory? = nil
    @State private var showPowerMenu: Bool = false
    @State private var showAllPinned: Bool = false

    private let pinnedColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        let cfg = settings.data
        let isDark = settings.isDarkModeActive
        let dims = cfg.startMenuSize.dimensions

        VStack(spacing: 0) {
            // Top Search Input (Windows 11 Start Menu)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("Search for apps, settings, and documents", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .onSubmit {
                        if let first = filteredApps.first {
                            launchAndClose(first)
                        } else if !searchText.isEmpty {
                            controller.showFlyout(.search(initialQuery: searchText))
                        }
                    }
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(isDark ? Color.black.opacity(0.28) : Color.white.opacity(0.85))
            )
            .overlay(
                Capsule()
                    .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 1)
            )
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)

            // Continuous Scrollable Start Content (Windows 11 25H2 Unified Layout!)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 20) {
                    if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                        searchInlineResults(isDark: isDark)
                    } else {
                        // 1. Pinned Section
                        if cfg.showStartPinned {
                            pinnedSection(cfg: cfg, isDark: isDark)
                        }

                        // 2. Recommended Section
                        if cfg.showStartRecommended {
                            recommendedSection(isDark: isDark)
                        }

                        // 3. All Apps Section (Category / Grid / List — Win 11 25H2!)
                        if cfg.showStartAllApps {
                            allAppsSection(cfg: cfg, isDark: isDark)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }

            Divider()
                .opacity(isDark ? 0.25 : 0.15)

            // Bottom Footer (User Profile + Quick Folders + Power Menu)
            footerBar(cfg: cfg, isDark: isDark)
        }
        .frame(width: dims.width, height: dims.height)
        .fluentFlyoutSurface(cornerRadius: 12)
        .onAppear {
            appManager.refreshRecentFiles()
        }
    }

    // MARK: - Filtered Apps for Quick Search

    private var filteredApps: [InstalledApp] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return appManager.installedApps }
        return appManager.installedApps.filter {
            $0.name.lowercased().contains(q) || $0.bundleIdentifier.lowercased().contains(q)
        }
    }

    @ViewBuilder
    private func searchInlineResults(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Best matches")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("Open full Search ›") {
                    controller.showFlyout(.search(initialQuery: searchText))
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundColor(settings.accentColor)
            }

            if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary)
                    Text("No apps matching \"\(searchText)\"")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Button("Search files & web for \"\(searchText)\"") {
                        controller.showFlyout(.search(initialQuery: searchText))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(settings.accentColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                LazyVGrid(columns: pinnedColumns, spacing: 10) {
                    ForEach(filteredApps.prefix(18)) { app in
                        StartAppTile(app: app, isDark: isDark) {
                            launchAndClose(app)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pinned Section

    @ViewBuilder
    private func pinnedSection(cfg: MacBarSettingsData, isDark: Bool) -> some View {
        let pinnedApps: [InstalledApp] = cfg.pinnedStartApps.compactMap { appManager.installedApp(for: $0) }
        let displayed = showAllPinned ? pinnedApps : Array(pinnedApps.prefix(12))

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Pinned")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                if pinnedApps.count > 12 {
                    Button(showAllPinned ? "Show less" : "Show all (\(pinnedApps.count))") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showAllPinned.toggle()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .fluentInnerCard(isDark: isDark, cornerRadius: 5)
                }
            }

            LazyVGrid(columns: pinnedColumns, spacing: 8) {
                ForEach(displayed) { app in
                    StartAppTile(app: app, isDark: isDark) {
                        launchAndClose(app)
                    }
                }
            }
        }
    }

    // MARK: - Recommended Section

    @ViewBuilder
    private func recommendedSection(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recommended")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                Button("Refresh") {
                    appManager.refreshRecentFiles()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
            }

            if appManager.recentFiles.isEmpty {
                Text("Recent files & apps will appear here.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 6) {
                    ForEach(appManager.recentFiles.prefix(6)) { file in
                        Button {
                            NSWorkspace.shared.open(file.url)
                            controller.closeFlyout()
                        } label: {
                            FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                                HStack(spacing: 10) {
                                    Image(nsImage: file.icon)
                                        .resizable()
                                        .interpolation(.high)
                                        .frame(width: 28, height: 28)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(file.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .lineLimit(1)
                                            .foregroundColor(isDark ? .white : .black)
                                        Text(file.relativeTimeString)
                                            .font(.system(size: 10.5))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Open") {
                                NSWorkspace.shared.open(file.url)
                                controller.closeFlyout()
                            }
                            Button("Show in Finder") {
                                appManager.revealInFinder(url: file.url)
                                controller.closeFlyout()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - All Apps Section (Category / Grid / List)

    @ViewBuilder
    private func allAppsSection(cfg: MacBarSettingsData, isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("All")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()

                // Layout Switcher (Windows 11 25H2: Category / Grid / List)
                HStack(spacing: 2) {
                    ForEach(AllAppsLayoutStyle.allCases) { style in
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                settings.data.allAppsLayout = style
                                expandedCategory = nil
                            }
                        } label: {
                            Text(style.rawValue)
                                .font(.system(size: 11, weight: cfg.allAppsLayout == style ? .semibold : .regular))
                                .foregroundColor(cfg.allAppsLayout == style ? .white : (isDark ? .white.opacity(0.75) : .black.opacity(0.70)))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(cfg.allAppsLayout == style ? settings.accentColor : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .fluentInnerCard(isDark: isDark, cornerRadius: 7)
            }

            switch cfg.allAppsLayout {
            case .category:
                categoryView(isDark: isDark)
            case .grid:
                LazyVGrid(columns: pinnedColumns, spacing: 8) {
                    ForEach(appManager.installedApps) { app in
                        StartAppTile(app: app, isDark: isDark) {
                            launchAndClose(app)
                        }
                    }
                }
            case .list:
                alphabeticalListView(isDark: isDark)
            }
        }
    }

    @ViewBuilder
    private func categoryView(isDark: Bool) -> some View {
        let grouped = Dictionary(grouping: appManager.installedApps, by: \.category)
        let activeCategories = AppCategory.allCases.filter { !(grouped[$0]?.isEmpty ?? true) }

        if let selectedCat = expandedCategory, let apps = grouped[selectedCat] {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { expandedCategory = nil }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                        Text(selectedCat.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                        Text("(\(apps.count))")
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.plain)

                LazyVGrid(columns: pinnedColumns, spacing: 8) {
                    ForEach(apps) { app in
                        StartAppTile(app: app, isDark: isDark) {
                            launchAndClose(app)
                        }
                    }
                }
            }
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(activeCategories) { cat in
                    let catApps = grouped[cat] ?? []
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            expandedCategory = cat
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            // 2x2 Mini App Icons Grid (Windows 11 25H2 Category Folder Card!)
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                                ForEach(catApps.prefix(4)) { app in
                                    Image(nsImage: app.icon)
                                        .resizable()
                                        .interpolation(.high)
                                        .frame(width: 30, height: 30)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 3)
                                }
                            }
                            .frame(height: 76)

                            HStack(spacing: 4) {
                                Text(cat.rawValue)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(catApps.count)")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(10)
                        .fluentInnerCard(isDark: isDark, cornerRadius: 9)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func alphabeticalListView(isDark: Bool) -> some View {
        let grouped = Dictionary(grouping: appManager.installedApps) { app -> String in
            let first = app.name.uppercased().first ?? "#"
            return first.isLetter ? String(first) : "#"
        }
        let keys = grouped.keys.sorted()

        LazyVStack(alignment: .leading, spacing: 4) {
            ForEach(keys, id: \.self) { letter in
                Text(letter)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(settings.accentColor)
                    .padding(.top, 6)
                    .padding(.leading, 6)

                ForEach(grouped[letter] ?? []) { app in
                    Button {
                        launchAndClose(app)
                    } label: {
                        FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                            HStack(spacing: 10) {
                                Image(nsImage: app.icon)
                                    .resizable()
                                    .interpolation(.high)
                                    .frame(width: 24, height: 24)
                                Text(app.name)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(isDark ? .white : .black)
                                Spacer()
                                if settings.isPinnedToTaskbar(app.bundleIdentifier) {
                                    Image(systemName: "pin.fill")
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        appContextMenu(app)
                    }
                }
            }
        }
    }

    // MARK: - Footer Bar (Profile + Quick Folders + Power Menu)

    @ViewBuilder
    private func footerBar(cfg: MacBarSettingsData, isDark: Bool) -> some View {
        HStack(spacing: 10) {
            if cfg.showUserProfileInStart {
                Menu {
                    Button("Lock Screen") {
                        controller.closeFlyout()
                        system.lockScreen()
                    }
                    Button("Log Out \(NSUserName())...") {
                        controller.closeFlyout()
                        system.logOutMac()
                    }
                    Divider()
                    Button("Users & Groups Settings") {
                        controller.closeFlyout()
                        system.openSystemSettings("com.apple.Users-Groups-Settings.extension")
                    }
                } label: {
                    FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                        HStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(settings.accentColor.opacity(0.25))
                                    .frame(width: 28, height: 28)
                                Text(String(NSFullUserName().prefix(1)).uppercased())
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(settings.accentColor)
                            }
                            Text(NSFullUserName())
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(isDark ? .white : .black)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Spacer()

            // Quick Folders (Win 11 Start > Folders)
            if cfg.showQuickFoldersInStart {
                HStack(spacing: 4) {
                    StartFooterIconButton(symbol: "folder", help: "Home Folder", isDark: isDark) {
                        NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser)
                        controller.closeFlyout()
                    }
                    StartFooterIconButton(symbol: "arrow.down.circle", help: "Downloads", isDark: isDark) {
                        NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads"))
                        controller.closeFlyout()
                    }
                    StartFooterIconButton(symbol: "doc", help: "Documents", isDark: isDark) {
                        NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents"))
                        controller.closeFlyout()
                    }
                    StartFooterIconButton(symbol: "gearshape", help: "MacBar Settings", isDark: isDark) {
                        controller.openSettingsWindow()
                    }
                }
            }

            // Power Menu Button
            Menu {
                Button {
                    controller.closeFlyout()
                    system.lockScreen()
                } label: {
                    Label("Lock", systemImage: "lock")
                }
                Button {
                    controller.closeFlyout()
                    system.sleepMac()
                } label: {
                    Label("Sleep", systemImage: "moon")
                }
                Divider()
                Button {
                    controller.closeFlyout()
                    system.restartMac()
                } label: {
                    Label("Restart", systemImage: "arrow.clockwise")
                }
                Button {
                    controller.closeFlyout()
                    system.shutDownMac()
                } label: {
                    Label("Shut down", systemImage: "power")
                }
            } label: {
                FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                    Image(systemName: "power")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(isDark ? .white : .black)
                        .frame(width: 34, height: 34)
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Power")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(isDark ? Color.black.opacity(0.18) : Color.black.opacity(0.03))
    }

    @ViewBuilder
    private func appContextMenu(_ app: InstalledApp) -> some View {
        Button("Open") { launchAndClose(app) }
        Divider()
        Button(settings.isPinnedToStart(app.bundleIdentifier) ? "Unpin from Start" : "Pin to Start") {
            settings.togglePinStart(app.bundleIdentifier)
        }
        Button(settings.isPinnedToTaskbar(app.bundleIdentifier) ? "Unpin from taskbar" : "Pin to taskbar") {
            settings.togglePinTaskbar(app.bundleIdentifier)
        }
        Divider()
        Button("Show in Finder") {
            appManager.revealInFinder(url: app.url)
            controller.closeFlyout()
        }
    }

    private func launchAndClose(_ app: InstalledApp) {
        appManager.launchApp(bundleID: app.bundleIdentifier, url: app.url)
        controller.closeFlyout()
    }
}

private struct StartAppTile: View {
    let app: InstalledApp
    let isDark: Bool
    let action: () -> Void
    @ObservedObject var settings = SettingsStore.shared

    var body: some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 7) {
                VStack(spacing: 6) {
                    Image(nsImage: app.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 34, height: 34)
                    Text(app.name)
                        .font(.system(size: 11))
                        .foregroundColor(isDark ? .white.opacity(0.92) : .black.opacity(0.88))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open") { action() }
            Divider()
            Button(settings.isPinnedToStart(app.bundleIdentifier) ? "Unpin from Start" : "Pin to Start") {
                settings.togglePinStart(app.bundleIdentifier)
            }
            Button(settings.isPinnedToTaskbar(app.bundleIdentifier) ? "Unpin from taskbar" : "Pin to taskbar") {
                settings.togglePinTaskbar(app.bundleIdentifier)
            }
            Divider()
            Button("Show in Finder") {
                AppManager.shared.revealInFinder(url: app.url)
                TaskbarWindowController.shared.closeFlyout()
            }
        }
    }
}

private struct StartFooterIconButton: View {
    let symbol: String
    let help: String
    let isDark: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 14))
                    .foregroundColor(isDark ? .white.opacity(0.85) : .black.opacity(0.75))
                    .frame(width: 34, height: 34)
            }
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
