import SwiftUI
import AppKit

// MARK: - Windows 11 Acrylic / Mica Visual Effect Material

struct FluentVisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var appearanceMode: ThemeMode = .system

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.wantsLayer = true
        applyAppearance(to: view)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        applyAppearance(to: nsView)
    }

    private func applyAppearance(to view: NSVisualEffectView) {
        switch appearanceMode {
        case .system:
            view.appearance = nil
        case .dark:
            view.appearance = NSAppearance(named: .darkAqua)
        case .light:
            view.appearance = NSAppearance(named: .aqua)
        }
    }
}

// MARK: - Fluent Surface Modifier (Windows 11 Flyout Card)

struct FluentFlyoutSurface: ViewModifier {
    @ObservedObject var settings = SettingsStore.shared
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        let isDark = settings.isDarkModeActive
        content
            .background(
                ZStack {
                    FluentVisualEffectView(
                        material: isDark ? .hudWindow : .popover,
                        blendingMode: .behindWindow,
                        appearanceMode: settings.data.themeMode
                    )
                    (isDark ? Color(red: 0.12, green: 0.12, blue: 0.14).opacity(0.68) : Color.white.opacity(0.76))
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(isDark ? 0.45 : 0.18), radius: 22, x: 0, y: 10)
            .preferredColorScheme(settings.resolvedColorScheme)
    }
}

extension View {
    func fluentFlyoutSurface(cornerRadius: CGFloat = 12) -> some View {
        modifier(FluentFlyoutSurface(cornerRadius: cornerRadius))
    }

    func fluentInnerCard(isDark: Bool, cornerRadius: CGFloat = 8) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.055) : Color.black.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.06), lineWidth: 1)
            )
    }
}

// MARK: - Authentic Mac (Apple) Start Logo with Fluent Styling

struct Windows11StartLogo: View {
    var size: CGFloat = 22
    var isPressed: Bool = false

    var body: some View {
        Image(systemName: "apple.logo")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .foregroundStyle(
                LinearGradient(
                    colors: [Color(hex: "#60CDFF"), Color(hex: "#0078D4")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .shadow(color: Color(hex: "#0078D4").opacity(0.28), radius: 2, y: 1)
            .scaleEffect(isPressed ? 0.86 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: isPressed)
    }
}

// MARK: - Authentic Windows 11 Task View Icon

struct Windows11TaskViewIcon: View {
    var size: CGFloat = 20
    var isDark: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(isDark ? Color.white.opacity(0.32) : Color.black.opacity(0.28))
                .frame(width: size * 0.72, height: size * 0.62)
                .offset(x: size * 0.16, y: -size * 0.12)

            RoundedRectangle(cornerRadius: 3)
                .fill(isDark ? Color(red: 0.18, green: 0.19, blue: 0.22) : Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.75), lineWidth: 1.5)
                )
                .frame(width: size * 0.72, height: size * 0.62)
                .offset(x: -size * 0.12, y: size * 0.12)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Fluent Slider (Windows 11 Quick Settings Style)

struct FluentSlider: View {
    @Binding var value: Float
    var accentColor: Color
    var isDark: Bool
    var onChanged: ((Float) -> Void)? = nil

    @State private var isHovering = false
    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let trackWidth = max(1, geo.size.width)
            let progress = CGFloat(max(0, min(1, value)))
            let thumbDiameter: CGFloat = isDragging ? 14 : (isHovering ? 18 : 16)

            ZStack(alignment: .leading) {
                // Background rail
                Capsule()
                    .fill(isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.18))
                    .frame(height: 4)

                // Active filled rail
                Capsule()
                    .fill(accentColor)
                    .frame(width: max(4, progress * trackWidth), height: 4)

                // Fluent Thumb (outer ring + inner accent dot)
                Circle()
                    .fill(isDark ? Color(red: 0.27, green: 0.27, blue: 0.29) : Color.white)
                    .frame(width: 18, height: 18)
                    .shadow(color: Color.black.opacity(0.25), radius: 2, y: 1)
                    .overlay(
                        Circle()
                            .fill(accentColor)
                            .frame(width: thumbDiameter - 6, height: thumbDiameter - 6)
                    )
                    .offset(x: max(0, min(trackWidth - 18, progress * (trackWidth - 18))))
            }
            .frame(height: 22)
            .contentShape(Rectangle())
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.12)) {
                    isHovering = hovering
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        let ratio = Float(max(0, min(1, drag.location.x / trackWidth)))
                        value = ratio
                        onChanged?(ratio)
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
        }
        .frame(height: 22)
    }
}

// MARK: - Fluent Hover Button Highlight

struct FluentHoverPill<Content: View>: View {
    var isActive: Bool = false
    var isDark: Bool
    var cornerRadius: CGFloat = 6
    let content: Content

    @State private var isHovered = false

    init(isActive: Bool = false, isDark: Bool, cornerRadius: CGFloat = 6, @ViewBuilder content: () -> Content) {
        self.isActive = isActive
        self.isDark = isDark
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isHovered || isActive ? 0.75 : 0)
            )
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.12)) {
                    isHovered = hovering
                }
            }
    }

    private var backgroundColor: Color {
        if isActive {
            return isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.075)
        }
        if isHovered {
            return isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.055)
        }
        return .clear
    }

    private var borderColor: Color {
        if isActive || isHovered {
            return isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)
        }
        return .clear
    }
}
