import Foundation
import AppKit
import CoreAudio
import AudioToolbox
import IOKit.ps
import IOKit.pwr_mgt
import CoreWLAN
import IOBluetooth
import Carbon
import Combine

// MARK: - Master System Services Hub

@MainActor
final class SystemServices: ObservableObject {
    static let shared = SystemServices()

    // Audio
    @Published var volume: Float = 0.5
    @Published var isMuted: Bool = false
    @Published var audioDevices: [AudioOutputDevice] = []
    @Published var currentAudioDeviceName: String = "Speakers"

    // Brightness
    @Published var brightness: Float = 0.75
    @Published var brightnessSupported: Bool = true

    // Battery
    @Published var hasBattery: Bool = false
    @Published var batteryLevel: Int = 100
    @Published var isCharging: Bool = false
    @Published var isPluggedIn: Bool = true
    @Published var batteryTimeRemaining: String = ""
    @Published var isLowPowerMode: Bool = false

    // Wi-Fi & Bluetooth
    @Published var wifiEnabled: Bool = true
    @Published var wifiSSID: String = "Wi-Fi"
    @Published var wifiSignalStrength: Int = -50
    @Published var bluetoothEnabled: Bool = true

    // Toggles
    @Published var isDarkMode: Bool = true
    @Published var isDoNotDisturb: Bool = false
    @Published var isKeepAwake: Bool = false
    @Published var isMacOSDockAutoHidden: Bool = false
    @Published var isLaunchAtLoginEnabled: Bool = true

    // Keyboard Input Sources
    @Published var currentInputSource: InputSourceModel = InputSourceModel(id: "en", localizedName: "English", shortCode: "ENG", isSelected: true)
    @Published var availableInputSources: [InputSourceModel] = []

    // System Telemetry
    @Published var cpuUsagePercent: Double = 12
    @Published var memoryUsagePercent: Double = 45
    @Published var memoryUsedGB: Double = 8
    @Published var memoryTotalGB: Double = 16
    @Published var diskUsagePercent: Double = 40
    @Published var diskFreeGB: Double = 200

    // Weather
    @Published var weather: WeatherInfo = WeatherInfo(
        city: "Istanbul",
        temperatureC: 18,
        highC: 21,
        lowC: 14,
        conditionText: "Partly Cloudy",
        symbolName: "cloud.sun.fill",
        windKmh: 14,
        humidity: 62,
        updatedAt: Date()
    )

    // Clock
    @Published var currentTime: Date = Date()

    // Focus Session
    @Published var focusSessionActive: Bool = false
    @Published var focusRemainingSeconds: Int = 0

    // Notification Center
    @Published var notifications: [MacBarNotification] = []

    // Media Info
    @Published var mediaTitle: String = "No media playing"
    @Published var mediaArtist: String = "Click play to resume"
    @Published var mediaIsPlaying: Bool = false

    private var clockTimer: Timer?
    private var telemetryTimer: Timer?
    private var weatherTimer: Timer?
    private var sleepAssertionID: IOPMAssertionID = 0
    private var prevCPUInfo: host_cpu_load_info?

    // Dynamic DisplayServices function pointers
    private typealias GetBrightnessFunc = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFunc = @convention(c) (UInt32, Float) -> Int32
    private var getBrightnessFn: GetBrightnessFunc?
    private var setBrightnessFn: SetBrightnessFunc?

    private init() {
        loadDisplayServicesSymbols()
        refreshAll()
        startTimers()
        seedWelcomeNotification()
        observeSystemNotifications()
    }

    private func seedWelcomeNotification() {
        notifications = [
            MacBarNotification(
                appName: "MacBar",
                symbolName: "sparkles",
                title: "Windows 11 Taskbar Ready",
                body: "Right-click Start for Win+X menu, hover apps for live window previews, or click Settings to customize."
            )
        ]
    }

    private func observeSystemNotifications() {
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDarkMode()
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshInputSources()
            }
        }
    }

    private func startTimers() {
        clockTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.currentTime = Date()
                if self.focusSessionActive {
                    if self.focusRemainingSeconds > 0 {
                        self.focusRemainingSeconds -= 1
                    } else {
                        self.completeFocusSession()
                    }
                }
            }
        }

        telemetryTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAudio()
                self?.refreshBattery()
                self?.refreshTelemetry()
                self?.refreshWiFiAndBluetooth()
                self?.refreshInputSources()
                self?.refreshBrightness()
            }
        }

        weatherTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.fetchWeather()
            }
        }

        Task {
            await fetchWeather()
        }
    }

    func refreshAll() {
        refreshAudio()
        refreshBrightness()
        refreshBattery()
        refreshWiFiAndBluetooth()
        refreshDarkMode()
        refreshInputSources()
        refreshTelemetry()
        refreshDockAutoHideState()
        refreshLaunchAtLoginState()
    }

    // MARK: - CoreAudio Volume, Mute & Output Devices

    private func defaultOutputDeviceID() -> AudioDeviceID {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return deviceID
    }

    func refreshAudio() {
        let deviceID = defaultOutputDeviceID()
        guard deviceID != 0 else { return }

        // Read Volume
        var vol: Float32 = 0.5
        var volSize = UInt32(MemoryLayout<Float32>.size)
        var volAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &volAddr) {
            AudioObjectGetPropertyData(deviceID, &volAddr, 0, nil, &volSize, &vol)
            self.volume = vol
        }

        // Read Mute
        var muted: UInt32 = 0
        var muteSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &muteAddr) {
            AudioObjectGetPropertyData(deviceID, &muteAddr, 0, nil, &muteSize, &muted)
            self.isMuted = muted != 0
        }

        // Enumerate Output Devices
        var devicesAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &devicesAddr, 0, nil, &dataSize) == noErr else { return }
        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &devicesAddr, 0, nil, &dataSize, &deviceIDs) == noErr else { return }

        var list: [AudioOutputDevice] = []
        for id in deviceIDs {
            // Check output streams
            var streamAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            var streamSize: UInt32 = 0
            AudioObjectGetPropertyDataSize(id, &streamAddr, 0, nil, &streamSize)
            if streamSize == 0 { continue }

            var nameAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceNameCFString,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var cfName: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            if AudioObjectGetPropertyData(id, &nameAddr, 0, nil, &nameSize, &cfName) == noErr,
               let name = cfName?.takeUnretainedValue() as String? {
                let isDef = (id == deviceID)
                list.append(AudioOutputDevice(id: id, name: name, isDefault: isDef))
                if isDef {
                    self.currentAudioDeviceName = name
                }
            }
        }
        self.audioDevices = list
    }

    func setVolume(_ newVolume: Float) {
        let clamped = max(0, min(1, newVolume))
        self.volume = clamped
        let deviceID = defaultOutputDeviceID()
        guard deviceID != 0 else { return }

        var vol = Float32(clamped)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &addr) {
            AudioObjectSetPropertyData(deviceID, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &vol)
        } else {
            let pct = Int(clamped * 100)
            runShellAsync("/usr/bin/osascript", args: ["-e", "set volume output volume \(pct)"])
        }
        if clamped > 0 && isMuted {
            setMuted(false)
        }
    }

    func setMuted(_ mute: Bool) {
        self.isMuted = mute
        let deviceID = defaultOutputDeviceID()
        guard deviceID != 0 else { return }
        var val: UInt32 = mute ? 1 : 0
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &addr) {
            AudioObjectSetPropertyData(deviceID, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &val)
        } else {
            runShellAsync("/usr/bin/osascript", args: ["-e", "set volume output muted \(mute ? "true" : "false")"])
        }
    }

    func selectAudioOutputDevice(_ device: AudioOutputDevice) {
        var devID = device.id
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &devID)
        refreshAudio()
    }

    // MARK: - Display Brightness (Dynamic DisplayServices Lookup)

    private func loadDisplayServicesSymbols() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        if let handle = dlopen(path, RTLD_LAZY) {
            if let getSym = dlsym(handle, "DisplayServicesGetBrightness") {
                getBrightnessFn = unsafeBitCast(getSym, to: GetBrightnessFunc.self)
            }
            if let setSym = dlsym(handle, "DisplayServicesSetBrightness") {
                setBrightnessFn = unsafeBitCast(setSym, to: SetBrightnessFunc.self)
            }
        }
    }

    func refreshBrightness() {
        guard let fn = getBrightnessFn else {
            brightnessSupported = false
            return
        }
        var val: Float = 0.75
        let status = fn(CGMainDisplayID(), &val)
        if status == 0 {
            brightness = val
            brightnessSupported = true
        } else {
            brightnessSupported = false
        }
    }

    func setBrightness(_ newValue: Float) {
        let clamped = max(0.05, min(1.0, newValue))
        brightness = clamped
        if let fn = setBrightnessFn {
            _ = fn(CGMainDisplayID(), clamped)
        }
    }

    // MARK: - Battery (IOKit)

    func refreshBattery() {
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            hasBattery = false
            return
        }

        for ps in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any],
                  let type = desc[kIOPSTypeKey] as? String,
                  type == kIOPSInternalBatteryType else { continue }

            hasBattery = true
            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
            let maxCap = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            batteryLevel = maxCap > 0 ? Int(round(Double(current) / Double(maxCap) * 100.0)) : current
            isCharging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
            let state = desc[kIOPSPowerSourceStateKey] as? String
            isPluggedIn = (state == kIOPSACPowerValue)

            if isCharging {
                if let mins = desc[kIOPSTimeToFullChargeKey] as? Int, mins > 0, mins < 2000 {
                    batteryTimeRemaining = "\(mins / 60)h \(mins % 60)m until full"
                } else {
                    batteryTimeRemaining = "Charging"
                }
            } else if isPluggedIn {
                batteryTimeRemaining = "Fully charged"
            } else if let mins = desc[kIOPSTimeToEmptyKey] as? Int, mins > 0, mins < 2000 {
                batteryTimeRemaining = "\(mins / 60)h \(mins % 60)m remaining"
            } else {
                batteryTimeRemaining = "On battery"
            }
            return
        }
        hasBattery = false
    }

    // MARK: - Wi-Fi & Bluetooth

    func refreshWiFiAndBluetooth() {
        if let iface = CWWiFiClient.shared().interface() {
            wifiEnabled = iface.powerOn()
            wifiSSID = iface.ssid() ?? (wifiEnabled ? "Connected" : "Off")
            wifiSignalStrength = iface.rssiValue()
        }
        if let bt = IOBluetoothHostController.default() {
            bluetoothEnabled = bt.powerState == kBluetoothHCIPowerStateON
        }
    }

    func toggleWiFi() {
        let targetState = !wifiEnabled
        wifiEnabled = targetState
        let dev = CWWiFiClient.shared().interface()?.interfaceName ?? "en0"
        runShellAsync("/usr/sbin/networksetup", args: ["-setairportpower", dev, targetState ? "on" : "off"]) { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                self?.refreshWiFiAndBluetooth()
            }
        }
    }

    func openBluetoothSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
            NSWorkspace.shared.open(url)
        }
    }

    func openWiFiSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Dark Mode, Keep Awake, Lock, Power & Dock Helper

    func refreshDarkMode() {
        let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        isDarkMode = (style == "Dark")
    }

    func toggleDarkMode() {
        let next = !isDarkMode
        isDarkMode = next
        runShellAsync("/usr/bin/osascript", args: [
            "-e",
            "tell application \"System Events\" to tell appearance preferences to set dark mode to \(next ? "true" : "false")"
        ])
    }

    func toggleKeepAwake() {
        if isKeepAwake {
            if sleepAssertionID != 0 {
                IOPMAssertionRelease(sleepAssertionID)
                sleepAssertionID = 0
            }
            isKeepAwake = false
        } else {
            var id: IOPMAssertionID = 0
            let res = IOPMAssertionCreateWithName(
                kIOPMAssertionTypeNoDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "MacBar Keep Awake" as CFString,
                &id
            )
            if res == kIOReturnSuccess {
                sleepAssertionID = id
                isKeepAwake = true
            }
        }
    }

    func toggleDoNotDisturb() {
        isDoNotDisturb.toggle()
        addNotification(
            appName: "Focus",
            symbolName: isDoNotDisturb ? "moon.fill" : "bell.fill",
            title: isDoNotDisturb ? "Do Not Disturb On" : "Do Not Disturb Off",
            body: isDoNotDisturb ? "MacBar alerts are silenced." : "Notifications resumed."
        )
    }

    func triggerScreenshotTool() {
        runShellAsync("/usr/sbin/screencapture", args: ["-i", "-c"])
    }

    func lockScreen() {
        runShellAsync("/usr/bin/pmset", args: ["displaysleepnow"])
    }

    func sleepMac() {
        runShellAsync("/usr/bin/pmset", args: ["sleepnow"])
    }

    func restartMac() {
        runShellAsync("/usr/bin/osascript", args: ["-e", "tell application \"System Events\" to restart"])
    }

    func shutDownMac() {
        runShellAsync("/usr/bin/osascript", args: ["-e", "tell application \"System Events\" to shut down"])
    }

    func logOutMac() {
        runShellAsync("/usr/bin/osascript", args: ["-e", "tell application \"System Events\" to log out"])
    }

    func openActivityMonitor() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
    }

    func openTerminal() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"))
    }

    func openMissionControl() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
    }

    func openSystemSettings(_ anchor: String? = nil) {
        if let anchor = anchor, let url = URL(string: "x-apple.systempreferences:\(anchor)") {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
        }
    }

    func refreshDockAutoHideState() {
        let dockDefaults = UserDefaults(suiteName: "com.apple.dock")
        isMacOSDockAutoHidden = dockDefaults?.bool(forKey: "autohide") ?? false
    }

    func setMacOSDockAutoHide(_ hide: Bool) {
        isMacOSDockAutoHidden = hide
        runShellAsync("/bin/zsh", args: [
            "-c",
            "defaults write com.apple.dock autohide -bool \(hide ? "true" : "false") && killall Dock"
        ])
    }

    // MARK: - Launch at Login (macOS LaunchAgent Auto-Start)

    private var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("com.macbar.win11taskbar.plist")
    }

    func refreshLaunchAtLoginState() {
        isLaunchAtLoginEnabled = FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    func ensureLaunchAtLoginDefault() {
        let initializedKey = "MacBarLaunchAtLoginInitialized"
        if !UserDefaults.standard.bool(forKey: initializedKey) {
            UserDefaults.standard.set(true, forKey: initializedKey)
            setLaunchAtLogin(true)
        } else {
            refreshLaunchAtLoginState()
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let fm = FileManager.default
        let agentsDir = launchAgentURL.deletingLastPathComponent()

        if enabled {
            try? fm.createDirectory(at: agentsDir, withIntermediateDirectories: true)
            // Resolve .app bundle path (fallback to current executable if run outside .app)
            let bundlePath = Bundle.main.bundlePath
            let programArgs: [String]
            if bundlePath.hasSuffix(".app") {
                programArgs = ["/usr/bin/open", "-a", bundlePath]
            } else {
                programArgs = [ProcessInfo.processInfo.arguments[0]]
            }

            let plist: [String: Any] = [
                "Label": "com.macbar.win11taskbar",
                "ProgramArguments": programArgs,
                "RunAtLoad": true,
                "KeepAlive": false,
                "ProcessType": "Interactive",
                "LimitLoadToSessionType": "Aqua"
            ]

            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: launchAgentURL, options: .atomic)
            }
            isLaunchAtLoginEnabled = true
        } else {
            try? fm.removeItem(at: launchAgentURL)
            isLaunchAtLoginEnabled = false
        }
    }

    // MARK: - Keyboard Input Sources (Carbon TIS)

    func refreshInputSources() {
        if let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() {
            currentInputSource = parseInputSource(current, isSelected: true)
        }

        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true
        ] as CFDictionary

        if let cfList = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] {
            availableInputSources = cfList.map { src in
                let parsed = parseInputSource(src, isSelected: false)
                return InputSourceModel(
                    id: parsed.id,
                    localizedName: parsed.localizedName,
                    shortCode: parsed.shortCode,
                    isSelected: parsed.id == currentInputSource.id
                )
            }
        }
    }

    private func parseInputSource(_ source: TISInputSource, isSelected: Bool) -> InputSourceModel {
        let id = stringProp(source, kTISPropertyInputSourceID) ?? "unknown"
        let name = stringProp(source, kTISPropertyLocalizedName) ?? "Keyboard"
        var code = "ENG"
        if let langsPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) {
            let langs = Unmanaged<CFArray>.fromOpaque(langsPtr).takeUnretainedValue() as? [String]
            if let first = langs?.first {
                let prefix = String(first.prefix(3)).uppercased()
                if prefix == "EN" { code = "ENG" }
                else if prefix == "TR" { code = "TUR" }
                else { code = prefix }
            }
        }
        return InputSourceModel(id: id, localizedName: name, shortCode: code, isSelected: isSelected)
    }

    private func stringProp(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    func selectInputSource(_ model: InputSourceModel) {
        let filter = [kTISPropertyInputSourceID as String: model.id] as CFDictionary
        if let cfList = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
           let first = cfList.first {
            TISSelectInputSource(first)
            refreshInputSources()
        }
    }

    // MARK: - System Telemetry (CPU, RAM, Disk)

    func refreshTelemetry() {
        // CPU
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info()
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        if kr == KERN_SUCCESS {
            if let prev = prevCPUInfo {
                let userDiff = Double(info.cpu_ticks.0 - prev.cpu_ticks.0)
                let sysDiff = Double(info.cpu_ticks.1 - prev.cpu_ticks.1)
                let idleDiff = Double(info.cpu_ticks.2 - prev.cpu_ticks.2)
                let niceDiff = Double(info.cpu_ticks.3 - prev.cpu_ticks.3)
                let total = userDiff + sysDiff + idleDiff + niceDiff
                if total > 0 {
                    cpuUsagePercent = min(100, max(0, ((userDiff + sysDiff + niceDiff) / total) * 100))
                }
            }
            prevCPUInfo = info
        }

        // Memory
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        memoryTotalGB = totalBytes / 1_073_741_824.0
        var vmStat = vm_statistics64()
        var vmCount = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let vmRes = withUnsafeMutablePointer(to: &vmStat) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(vmCount)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &vmCount)
            }
        }
        if vmRes == KERN_SUCCESS {
            let pageSize = Double(vm_kernel_page_size)
            let active = Double(vmStat.active_count) * pageSize
            let wired = Double(vmStat.wire_count) * pageSize
            let compressed = Double(vmStat.compressor_page_count) * pageSize
            let used = active + wired + compressed
            memoryUsedGB = used / 1_073_741_824.0
            memoryUsagePercent = min(100, max(0, (used / totalBytes) * 100))
        }

        // Disk
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let total = attrs[.systemSize] as? Double,
           let free = attrs[.systemFreeSize] as? Double, total > 0 {
            diskFreeGB = free / 1_073_741_824.0
            diskUsagePercent = ((total - free) / total) * 100
        }
    }

    // MARK: - Live Weather (Open-Meteo Free API)

    func fetchWeather() async {
        let settings = SettingsStore.shared.data
        let lat = settings.weatherLatitude
        let lon = settings.weatherLongitude
        let city = settings.weatherCity

        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1"
        guard let url = URL(string: urlStr) else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let current = json["current"] as? [String: Any] {
                let temp = current["temperature_2m"] as? Double ?? 18
                let hum = current["relative_humidity_2m"] as? Int ?? 55
                let wind = current["wind_speed_10m"] as? Double ?? 10
                let code = current["weather_code"] as? Int ?? 1

                var hi = temp + 3
                var lo = temp - 4
                if let daily = json["daily"] as? [String: Any] {
                    if let maxs = daily["temperature_2m_max"] as? [Double], let first = maxs.first { hi = first }
                    if let mins = daily["temperature_2m_min"] as? [Double], let first = mins.first { lo = first }
                }

                let mapped = Self.weatherDescription(for: code)
                self.weather = WeatherInfo(
                    city: city,
                    temperatureC: temp,
                    highC: hi,
                    lowC: lo,
                    conditionText: mapped.text,
                    symbolName: mapped.symbol,
                    windKmh: wind,
                    humidity: hum,
                    updatedAt: Date()
                )
            }
        } catch {
            // Keep cached/default weather silently if offline
        }
    }

    func updateWeatherCity(_ cityName: String) async {
        let encoded = cityName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cityName
        guard let url = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(encoded)&count=1") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let results = json["results"] as? [[String: Any]],
               let first = results.first,
               let lat = first["latitude"] as? Double,
               let lon = first["longitude"] as? Double,
               let name = first["name"] as? String {
                SettingsStore.shared.data.weatherCity = name
                SettingsStore.shared.data.weatherLatitude = lat
                SettingsStore.shared.data.weatherLongitude = lon
                await fetchWeather()
            }
        } catch {}
    }

    private static func weatherDescription(for code: Int) -> (text: String, symbol: String) {
        switch code {
        case 0: return ("Clear Sky", "sun.max.fill")
        case 1, 2: return ("Partly Cloudy", "cloud.sun.fill")
        case 3: return ("Overcast", "cloud.fill")
        case 45, 48: return ("Foggy", "cloud.fog.fill")
        case 51, 53, 55, 61, 63, 65: return ("Rain", "cloud.rain.fill")
        case 71, 73, 75, 77: return ("Snow", "cloud.snow.fill")
        case 80, 81, 82: return ("Showers", "cloud.heavyrain.fill")
        case 95, 96, 99: return ("Thunderstorm", "cloud.bolt.rain.fill")
        default: return ("Fair", "cloud.sun.fill")
        }
    }

    // MARK: - Focus Sessions & Notifications

    func startFocusSession(minutes: Int) {
        focusRemainingSeconds = minutes * 60
        focusSessionActive = true
        isDoNotDisturb = true
        addNotification(
            appName: "Focus Sessions",
            symbolName: "timer",
            title: "Focus session started (\(minutes) min)",
            body: "Do Not Disturb is active to help you stay focused."
        )
    }

    func stopFocusSession() {
        focusSessionActive = false
        focusRemainingSeconds = 0
        isDoNotDisturb = false
    }

    private func completeFocusSession() {
        focusSessionActive = false
        isDoNotDisturb = false
        NSSound.beep()
        addNotification(
            appName: "Focus Sessions",
            symbolName: "checkmark.circle.fill",
            title: "Focus session complete!",
            body: "Great job! Take a short break before your next session."
        )
    }

    var formattedFocusRemaining: String {
        let mins = focusRemainingSeconds / 60
        let secs = focusRemainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    func addNotification(appName: String, symbolName: String, title: String, body: String) {
        let item = MacBarNotification(appName: appName, symbolName: symbolName, title: title, body: body)
        notifications.insert(item, at: 0)
        if notifications.count > 25 {
            notifications = Array(notifications.prefix(25))
        }
    }

    func clearAllNotifications() {
        notifications.removeAll()
    }

    func removeNotification(_ id: UUID) {
        notifications.removeAll { $0.id == id }
    }

    var unreadNotificationCount: Int {
        notifications.count
    }

    // MARK: - Media Keys Helper

    func sendMediaKey(_ action: String) {
        let script: String
        switch action {
        case "playpause":
            script = """
            if application "Spotify" is running then
                tell application "Spotify" to playpause
            else if application "Music" is running then
                tell application "Music" to playpause
            end if
            """
            mediaIsPlaying.toggle()
        case "next":
            script = """
            if application "Spotify" is running then
                tell application "Spotify" to next track
            else if application "Music" is running then
                tell application "Music" to next track
            end if
            """
        case "prev":
            script = """
            if application "Spotify" is running then
                tell application "Spotify" to previous track
            else if application "Music" is running then
                tell application "Music" to previous track
            end if
            """
        default:
            return
        }
        runShellAsync("/usr/bin/osascript", args: ["-e", script])
    }

    // MARK: - Shell Runner Helper

    nonisolated func runShellAsync(_ executable: String, args: [String], completion: (@Sendable () -> Void)? = nil) {
        Task.detached(priority: .userInitiated) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: executable)
            proc.arguments = args
            proc.standardOutput = Pipe()
            proc.standardError = Pipe()
            try? proc.run()
            proc.waitUntilExit()
            completion?()
        }
    }
}

// MARK: - Global Hotkeys Manager (Carbon)

@MainActor
final class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()
    private var hotKeyRefs: [EventHotKeyRef?] = []
    private var handlerRef: EventHandlerRef?

    private init() {}

    func registerAll() {
        unregisterAll()
        guard SettingsStore.shared.data.enableGlobalHotkeys else { return }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            Task { @MainActor in
                GlobalHotkeyManager.handleHotkey(id: hkID.id)
            }
            return noErr
        }, 1, &eventType, nil, &handlerRef)

        // 1: Option + Space -> Start Menu
        register(id: 1, keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))
        // 2: Control + Option + S -> Search
        register(id: 2, keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | optionKey))
        // 3: Control + Option + A -> Quick Settings
        register(id: 3, keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(controlKey | optionKey))
        // 4: Control + Option + N -> Calendar / Notifications
        register(id: 4, keyCode: UInt32(kVK_ANSI_N), modifiers: UInt32(controlKey | optionKey))
        // 5: Control + Option + W -> Widgets
        register(id: 5, keyCode: UInt32(kVK_ANSI_W), modifiers: UInt32(controlKey | optionKey))
        // 6: Control + Option + D -> Show Desktop
        register(id: 6, keyCode: UInt32(kVK_ANSI_D), modifiers: UInt32(controlKey | optionKey))
        // 7: Control + Option + R -> Run Dialog
        register(id: 7, keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(controlKey | optionKey))
        // 8: Control + Option + Tab -> Task View
        register(id: 8, keyCode: UInt32(kVK_Tab), modifiers: UInt32(controlKey | optionKey))
    }

    private func register(id: UInt32, keyCode: UInt32, modifiers: UInt32) {
        let hotKeyID = EventHotKeyID(signature: OSType(0x4D424152), id: id)
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref) == noErr {
            hotKeyRefs.append(ref)
        }
    }

    func unregisterAll() {
        for ref in hotKeyRefs {
            if let r = ref {
                UnregisterEventHotKey(r)
            }
        }
        hotKeyRefs.removeAll()
        if let h = handlerRef {
            RemoveEventHandler(h)
            handlerRef = nil
        }
    }

    @MainActor
    private static func handleHotkey(id: UInt32) {
        switch id {
        case 1:
            NotificationCenter.default.post(name: .macBarToggleFlyout, object: "start")
        case 2:
            NotificationCenter.default.post(name: .macBarToggleFlyout, object: "search")
        case 3:
            NotificationCenter.default.post(name: .macBarToggleFlyout, object: "quickSettings")
        case 4:
            NotificationCenter.default.post(name: .macBarToggleFlyout, object: "calendar")
        case 5:
            NotificationCenter.default.post(name: .macBarToggleFlyout, object: "widgets")
        case 6:
            WindowTracker.shared.toggleShowDesktop()
        case 7:
            NotificationCenter.default.post(name: .macBarOpenRunDialog, object: nil)
        case 8:
            NotificationCenter.default.post(name: .macBarOpenTaskView, object: nil)
        default:
            break
        }
    }
}
