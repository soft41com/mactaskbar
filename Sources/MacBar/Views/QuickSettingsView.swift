import SwiftUI
import AppKit

struct QuickSettingsView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var showAudioDevicePicker = false
    @State private var isEditingTiles = false

    var body: some View {
        let isDark = settings.isDarkModeActive

        VStack(spacing: 0) {
            if showAudioDevicePicker {
                audioOutputSubpage(isDark: isDark)
            } else {
                mainQuickSettings(isDark: isDark)
            }
        }
        .frame(width: 360)
        .fluentFlyoutSurface(cornerRadius: 12)
        .onAppear {
            system.refreshAll()
        }
    }

    @ViewBuilder
    private func mainQuickSettings(isDark: Bool) -> some View {
        VStack(spacing: 14) {
            // Media Controls Card (Windows 11 Quick Settings Media Transport)
            HStack(spacing: 10) {
                Image(systemName: "music.note")
                    .font(.system(size: 15))
                    .foregroundColor(settings.accentColor)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 6).fill(settings.accentColor.opacity(0.15)))

                VStack(alignment: .leading, spacing: 1) {
                    Text("Media Controls")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Music / Spotify")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    mediaBtn("backward.fill", isDark: isDark) { system.sendMediaKey("prev") }
                    mediaBtn(system.mediaIsPlaying ? "pause.fill" : "play.fill", isDark: isDark) { system.sendMediaKey("playpause") }
                    mediaBtn("forward.fill", isDark: isDark) { system.sendMediaKey("next") }
                }
            }
            .padding(10)
            .fluentInnerCard(isDark: isDark, cornerRadius: 8)

            // Quick Action Tiles 3-Column Grid (Editable like Win 11!)
            if isEditingTiles {
                editTilesGrid(isDark: isDark)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                    ForEach(settings.data.activeQuickTiles) { tile in
                        quickTileView(tile, isDark: isDark)
                    }
                }
            }

            Divider().opacity(0.2)

            // Display Brightness Slider
            HStack(spacing: 12) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 15))
                    .foregroundColor(isDark ? .white.opacity(0.88) : .black.opacity(0.75))
                    .frame(width: 24)

                FluentSlider(
                    value: Binding(
                        get: { system.brightness },
                        set: { system.setBrightness($0) }
                    ),
                    accentColor: settings.accentColor,
                    isDark: isDark
                )

                Text("\(Int(system.brightness * 100))")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundColor(.secondary)
                    .frame(width: 26, alignment: .trailing)
            }
            .opacity(system.brightnessSupported ? 1.0 : 0.45)

            // System Volume Slider + Output Device Chevron (>)
            HStack(spacing: 12) {
                Button {
                    system.setMuted(!system.isMuted)
                } label: {
                    Image(systemName: system.isMuted || system.volume <= 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 15))
                        .foregroundColor(isDark ? .white.opacity(0.88) : .black.opacity(0.75))
                        .frame(width: 24)
                }
                .buttonStyle(.plain)

                FluentSlider(
                    value: Binding(
                        get: { system.isMuted ? 0 : system.volume },
                        set: { system.setVolume($0) }
                    ),
                    accentColor: settings.accentColor,
                    isDark: isDark
                )

                Button {
                    system.refreshAudio()
                    withAnimation(.easeOut(duration: 0.16)) {
                        showAudioDevicePicker = true
                    }
                } label: {
                    FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 26)
                    }
                }
                .buttonStyle(.plain)
                .help("Select audio output device")
            }
        }
        .padding(18)

        Divider().opacity(0.2)

        // Footer Bar (Battery Status + Edit Quick Settings + Settings Gear)
        HStack {
            if system.hasBattery {
                Button {
                    system.openSystemSettings("com.apple.Battery-Settings.extension")
                    controller.closeFlyout()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: system.isCharging ? "battery.100.bolt" : "battery.75")
                            .font(.system(size: 14))
                        Text("\(system.batteryLevel)%")
                            .font(.system(size: 12, weight: .medium))
                        if !system.batteryTimeRemaining.isEmpty {
                            Text("• \(system.batteryTimeRemaining)")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)
            } else {
                Label("AC Power", systemImage: "bolt.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    isEditingTiles.toggle()
                }
            } label: {
                FluentHoverPill(isActive: isEditingTiles, isDark: isDark, cornerRadius: 6) {
                    Image(systemName: isEditingTiles ? "checkmark" : "pencil")
                        .font(.system(size: 13))
                        .frame(width: 30, height: 30)
                }
            }
            .buttonStyle(.plain)
            .help("Edit quick settings")

            Button {
                controller.openSettingsWindow()
            } label: {
                FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .frame(width: 30, height: 30)
                }
            }
            .buttonStyle(.plain)
            .help("All settings")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(isDark ? Color.black.opacity(0.18) : Color.black.opacity(0.03))
    }

    @ViewBuilder
    private func quickTileView(_ tile: QuickSettingTileID, isDark: Bool) -> some View {
        let isOn = isTileActive(tile)
        let labelText = tileSubtitle(tile)

        VStack(spacing: 6) {
            Button {
                triggerTile(tile)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isOn ? settings.accentColor : (isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.07), lineWidth: 1)
                        )
                    Image(systemName: tile.symbolName)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(isOn ? .white : (isDark ? .white.opacity(0.9) : .black.opacity(0.85)))
                }
                .frame(height: 48)
            }
            .buttonStyle(.plain)

            Text(labelText)
                .font(.system(size: 11))
                .foregroundColor(isDark ? .white.opacity(0.88) : .black.opacity(0.82))
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func editTilesGrid(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Choose Quick Settings tiles:")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(.secondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(QuickSettingTileID.allCases) { tile in
                    let included = settings.data.activeQuickTiles.contains(tile)
                    Button {
                        if included {
                            if settings.data.activeQuickTiles.count > 1 {
                                settings.data.activeQuickTiles.removeAll { $0 == tile }
                            }
                        } else {
                            settings.data.activeQuickTiles.append(tile)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: included ? "checkmark.square.fill" : "square")
                                .foregroundColor(included ? settings.accentColor : .secondary)
                            Text(tile.title)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .fluentInnerCard(isDark: isDark, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Audio Output Device Selector Subpage

    @ViewBuilder
    private func audioOutputSubpage(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        showAudioDevicePicker = false
                    }
                } label: {
                    FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                    }
                }
                .buttonStyle(.plain)

                Text("Select sound output")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
            }

            Divider().opacity(0.2)

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(system.audioDevices) { dev in
                        Button {
                            system.selectAudioOutputDevice(dev)
                        } label: {
                            FluentHoverPill(isActive: dev.isDefault, isDark: isDark, cornerRadius: 7) {
                                HStack(spacing: 10) {
                                    Image(systemName: dev.isDefault ? "speaker.wave.2.fill" : "speaker.wave.2")
                                        .foregroundColor(dev.isDefault ? settings.accentColor : .secondary)
                                    Text(dev.name)
                                        .font(.system(size: 12.5, weight: dev.isDefault ? .semibold : .regular))
                                        .lineLimit(1)
                                    Spacer()
                                    if dev.isDefault {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(settings.accentColor)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 260)

            Divider().opacity(0.2)

            Button("More sound settings") {
                system.openSystemSettings("com.apple.Sound-Settings.extension")
                controller.closeFlyout()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundColor(settings.accentColor)
        }
        .padding(18)
    }

    @ViewBuilder
    private func mediaBtn(_ symbol: String, isDark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 12))
                    .frame(width: 28, height: 28)
            }
        }
        .buttonStyle(.plain)
    }

    private func isTileActive(_ tile: QuickSettingTileID) -> Bool {
        switch tile {
        case .wifi: return system.wifiEnabled
        case .bluetooth: return system.bluetoothEnabled
        case .focusDND: return system.isDoNotDisturb
        case .darkMode: return system.isDarkMode
        case .batterySaver: return system.isLowPowerMode
        case .keepAwake: return system.isKeepAwake
        case .screenshot, .lockScreen, .accessibility: return false
        }
    }

    private func tileSubtitle(_ tile: QuickSettingTileID) -> String {
        switch tile {
        case .wifi: return system.wifiEnabled ? system.wifiSSID : "Wi-Fi"
        case .bluetooth: return system.bluetoothEnabled ? "Bluetooth" : "BT Off"
        default: return tile.title
        }
    }

    private func triggerTile(_ tile: QuickSettingTileID) {
        switch tile {
        case .wifi: system.toggleWiFi()
        case .bluetooth:
            system.openBluetoothSettings()
            controller.closeFlyout()
        case .focusDND: system.toggleDoNotDisturb()
        case .darkMode: system.toggleDarkMode()
        case .batterySaver:
            system.openSystemSettings("com.apple.Battery-Settings.extension")
            controller.closeFlyout()
        case .keepAwake: system.toggleKeepAwake()
        case .screenshot:
            controller.closeFlyout()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                system.triggerScreenshotTool()
            }
        case .lockScreen:
            controller.closeFlyout()
            system.lockScreen()
        case .accessibility:
            system.openSystemSettings("com.apple.Accessibility-Settings.extension")
            controller.closeFlyout()
        }
    }
}
