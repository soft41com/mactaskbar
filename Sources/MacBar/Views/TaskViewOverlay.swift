import SwiftUI
import AppKit

struct TaskViewOverlay: View {
    var onDismiss: () -> Void

    @ObservedObject var tracker = WindowTracker.shared
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared

    @State private var filterText: String = ""

    var body: some View {
        let isDark = settings.isDarkModeActive
        let filtered = tracker.allWindows.filter { win in
            filterText.isEmpty ||
            win.title.localizedCaseInsensitiveContains(filterText) ||
            win.ownerName.localizedCaseInsensitiveContains(filterText)
        }

        VStack(spacing: 16) {
            // Top Bar
            HStack {
                HStack(spacing: 8) {
                    Windows11TaskViewIcon(size: 18, isDark: isDark)
                    Text("Task View")
                        .font(.system(size: 17, weight: .semibold))
                    Text("• \(filtered.count) open windows")
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                }

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Filter windows...", text: $filterText)
                        .textFieldStyle(.plain)
                        .frame(width: 180)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .fluentInnerCard(isDark: isDark, cornerRadius: 8)

                Button("Mission Control / Spaces") {
                    onDismiss()
                    system.openMissionControl()
                }
                .buttonStyle(.borderedProminent)
                .tint(settings.accentColor)

                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .fluentInnerCard(isDark: isDark, cornerRadius: 6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)

            // Windows Grid
            if filtered.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "macwindow.on.rectangle")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text("No open windows found")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.secondary)
                }
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 250, maximum: 300), spacing: 16)], spacing: 16) {
                        ForEach(filtered) { win in
                            TaskViewWindowCard(
                                window: win,
                                thumbnail: tracker.thumbnails[win.id] ?? win.thumbnail,
                                isDark: isDark,
                                accent: settings.accentColor,
                                onSelect: {
                                    tracker.focusWindow(windowID: win.id, pid: win.ownerPID)
                                    onDismiss()
                                },
                                onClose: {
                                    tracker.closeWindow(windowID: win.id, pid: win.ownerPID)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 12)
                }
            }

            Divider().opacity(0.2)

            // Bottom Desktops Bar
            HStack(spacing: 14) {
                Button {
                    onDismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "desktopcomputer")
                            .foregroundColor(settings.accentColor)
                        Text("Desktop 1 (Current)")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .fluentInnerCard(isDark: isDark, cornerRadius: 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(settings.accentColor, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    onDismiss()
                    system.openMissionControl()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text("Manage Spaces (Mission Control)")
                            .font(.system(size: 12.5))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .fluentInnerCard(isDark: isDark, cornerRadius: 8)
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Show Desktop") {
                    onDismiss()
                    tracker.toggleShowDesktop()
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 16)
        }
        .fluentFlyoutSurface(cornerRadius: 16)
    }
}

private struct TaskViewWindowCard: View {
    let window: WindowInfoModel
    let thumbnail: NSImage?
    let isDark: Bool
    let accent: Color
    let onSelect: () -> Void
    let onClose: () -> Void

    @State private var isHovered = false
    @State private var isCloseHovered = false

    private var appIcon: NSImage {
        if let app = NSRunningApplication(processIdentifier: window.ownerPID), let icon = app.icon {
            return icon
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 18, height: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(window.title)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                    Text(window.ownerName)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(isCloseHovered ? .white : .secondary)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 5).fill(isCloseHovered ? Color(hex: "#C42B1C") : Color.clear))
                }
                .buttonStyle(.plain)
                .onHover { isCloseHovered = $0 }
            }

            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isDark ? Color.black.opacity(0.35) : Color.black.opacity(0.06))

                if let img = thumbnail {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(3)
                } else {
                    VStack(spacing: 8) {
                        Image(nsImage: appIcon)
                            .resizable()
                            .frame(width: 48, height: 48)
                        Text("\(Int(window.bounds.width)) × \(Int(window.bounds.height))")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(height: 150)
        }
        .padding(10)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isHovered ? accent : Color.clear, lineWidth: 2)
        )
        .scaleEffect(isHovered ? 1.015 : 1.0)
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .onHover { isHovered = $0 }
        .onTapGesture(perform: onSelect)
    }
}
