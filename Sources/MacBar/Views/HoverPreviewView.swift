import SwiftUI
import AppKit

struct HoverPreviewView: View {
    let item: TaskbarAppItem
    var onPointerChanged: (Bool) -> Void
    var onDismiss: () -> Void

    @ObservedObject var tracker = WindowTracker.shared
    @ObservedObject var settings = SettingsStore.shared

    var body: some View {
        let isDark = settings.isDarkModeActive
        let windows = tracker.windows(for: item.bundleIdentifier)

        HStack(spacing: 10) {
            if windows.isEmpty {
                // App running with no visible standard window (e.g., Finder/background)
                PreviewCard(
                    appIcon: item.icon,
                    title: item.name,
                    subtitle: item.isHidden ? "Hidden" : "Running",
                    thumbnail: nil,
                    isDark: isDark,
                    accent: settings.accentColor,
                    onFocus: {
                        AppManager.shared.handleTaskbarAppClick(item)
                        onDismiss()
                    },
                    onClose: {
                        AppManager.shared.quitApp(bundleID: item.bundleIdentifier)
                        onDismiss()
                    }
                )
            } else {
                ForEach(windows.prefix(5)) { win in
                    PreviewCard(
                        appIcon: item.icon,
                        title: win.title.isEmpty ? item.name : win.title,
                        subtitle: win.isMinimized ? "Minimized" : "\(Int(win.bounds.width))×\(Int(win.bounds.height))",
                        thumbnail: tracker.thumbnails[win.id] ?? win.thumbnail,
                        isDark: isDark,
                        accent: settings.accentColor,
                        onFocus: {
                            tracker.focusWindow(windowID: win.id, pid: win.ownerPID)
                            onDismiss()
                        },
                        onClose: {
                            tracker.closeWindow(windowID: win.id, pid: win.ownerPID)
                            if windows.count <= 1 {
                                onDismiss()
                            }
                        }
                    )
                }
            }
        }
        .padding(10)
        .fluentFlyoutSurface(cornerRadius: 10)
        .onHover { inside in
            onPointerChanged(inside)
        }
    }
}

private struct PreviewCard: View {
    let appIcon: NSImage
    let title: String
    let subtitle: String
    let thumbnail: NSImage?
    let isDark: Bool
    let accent: Color
    let onFocus: () -> Void
    let onClose: () -> Void

    @State private var isHovered = false
    @State private var isCloseHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header: Icon + Window Title + Close X button
            HStack(spacing: 6) {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 15, height: 15)

                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundColor(isDark ? .white : .black)

                Spacer(minLength: 4)

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(isCloseHovered ? .white : (isDark ? .white.opacity(0.75) : .black.opacity(0.65)))
                        .frame(width: 22, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(isCloseHovered ? Color(hex: "#C42B1C") : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .onHover { isCloseHovered = $0 }
                .opacity(isHovered ? 1 : 0.01)
            }

            // Live Window Thumbnail or Graceful Fluent Card Fallback
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isDark ? Color.black.opacity(0.35) : Color.black.opacity(0.06))

                if let thumb = thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .padding(2)
                } else {
                    VStack(spacing: 6) {
                        Image(nsImage: appIcon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 40, height: 40)
                            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        Text(subtitle)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(width: 196, height: 112)
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isHovered ? accent.opacity(0.8) : Color.white.opacity(0.08), lineWidth: isHovered ? 1.5 : 0.75)
            )
        }
        .padding(7)
        .frame(width: 210)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? (isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06)) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onFocus()
        }
    }
}
