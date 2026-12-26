import SwiftUI
import AppKit

struct WidgetsFlyoutView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var newTodoText: String = ""
    @State private var citySearch: String = ""
    @State private var showCityEditor: Bool = false
    @State private var showCustomizeWidgets: Bool = false

    var body: some View {
        let isDark = settings.isDarkModeActive
        let expanded = settings.data.widgetsExpanded

        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(greetingText)
                        .font(.system(size: 18, weight: .semibold))
                    Text(formattedFullDate)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()

                // Expand / Compact Dashboard toggle (Win 11 Widgets feature!)
                Button {
                    settings.data.widgetsExpanded.toggle()
                    controller.showFlyout(.widgets)
                } label: {
                    FluentHoverPill(isDark: isDark, cornerRadius: 6) {
                        Image(systemName: expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 13))
                            .frame(width: 30, height: 30)
                    }
                }
                .buttonStyle(.plain)
                .help(expanded ? "Compact widgets board" : "Expand widgets board")

                // Customize Widgets Button
                Button {
                    showCustomizeWidgets.toggle()
                } label: {
                    FluentHoverPill(isActive: showCustomizeWidgets, isDark: isDark, cornerRadius: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 30, height: 30)
                    }
                }
                .buttonStyle(.plain)
                .help("Add or remove widgets")
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            if showCustomizeWidgets {
                customizeStrip(isDark: isDark)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 10)
            }

            // Widgets Grid
            ScrollView(.vertical, showsIndicators: true) {
                let cols = expanded
                    ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                    : [GridItem(.flexible(), spacing: 12)]

                LazyVGrid(columns: cols, spacing: 12) {
                    if settings.data.enabledWidgets.contains(.weather) {
                        weatherCard(isDark: isDark)
                    }
                    if settings.data.enabledWidgets.contains(.systemMonitor) {
                        systemMonitorCard(isDark: isDark)
                    }
                    if settings.data.enabledWidgets.contains(.todo) {
                        todoCard(isDark: isDark)
                    }
                    if settings.data.enabledWidgets.contains(.notes) {
                        notesCard(isDark: isDark)
                    }
                    if settings.data.enabledWidgets.contains(.worldClock) {
                        worldClockCard(isDark: isDark)
                    }
                    if settings.data.enabledWidgets.contains(.quickFolders) {
                        quickFoldersCard(isDark: isDark)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fluentFlyoutSurface(cornerRadius: 12)
    }

    @ViewBuilder
    private func customizeStrip(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pin widgets to board")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 115), spacing: 6)], spacing: 6) {
                ForEach(WidgetCardID.allCases) { wid in
                    let isOn = settings.data.enabledWidgets.contains(wid)
                    Button {
                        if isOn {
                            settings.data.enabledWidgets.removeAll { $0 == wid }
                        } else {
                            settings.data.enabledWidgets.append(wid)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(isOn ? settings.accentColor : .secondary)
                            Text(wid.title)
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
        .padding(10)
        .fluentInnerCard(isDark: isDark, cornerRadius: 8)
    }

    // MARK: - Weather Widget

    @ViewBuilder
    private func weatherCard(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(system.weather.city, systemImage: "location.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Button(settings.data.useCelsius ? "°C" : "°F") {
                    settings.data.useCelsius.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .fluentInnerCard(isDark: isDark, cornerRadius: 4)

                Button {
                    showCityEditor.toggle()
                    citySearch = settings.data.weatherCity
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if showCityEditor {
                HStack(spacing: 6) {
                    TextField("Enter city name...", text: $citySearch)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .onSubmit {
                            Task {
                                await system.updateWeatherCity(citySearch)
                                showCityEditor = false
                            }
                        }
                    Button("Set") {
                        Task {
                            await system.updateWeatherCity(citySearch)
                            showCityEditor = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }

            HStack(alignment: .center, spacing: 14) {
                Image(systemName: system.weather.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 38))
                VStack(alignment: .leading, spacing: 2) {
                    Text(system.weather.formattedTemp(useCelsius: settings.data.useCelsius))
                        .font(.system(size: 30, weight: .bold))
                    Text(system.weather.conditionText)
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(system.weather.formattedHighLow(useCelsius: settings.data.useCelsius))
                        .font(.system(size: 11.5, weight: .medium))
                    Text("Wind \(Int(system.weather.windKmh)) km/h")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text("Humidity \(system.weather.humidity)%")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    // MARK: - System Monitor Widget

    @ViewBuilder
    private func systemMonitorCard(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("System Performance", systemImage: "cpu")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Button("Activity Monitor") {
                    system.openActivityMonitor()
                    controller.closeFlyout()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(settings.accentColor)
            }

            HStack(spacing: 12) {
                MetricRing(label: "CPU", valueText: "\(Int(system.cpuUsagePercent))%", progress: system.cpuUsagePercent / 100.0, color: settings.accentColor)
                MetricRing(label: "RAM", valueText: String(format: "%.1fG", system.memoryUsedGB), progress: system.memoryUsagePercent / 100.0, color: Color(hex: "#10893E"))
                MetricRing(label: "Disk", valueText: "\(Int(system.diskFreeGB))G free", progress: system.diskUsagePercent / 100.0, color: Color(hex: "#FFB900"))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    // MARK: - To Do Widget

    @ViewBuilder
    private func todoCard(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("To Do", systemImage: "checkmark.circle")
                .font(.system(size: 12.5, weight: .semibold))

            HStack(spacing: 6) {
                TextField("Add a task...", text: $newTodoText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .fluentInnerCard(isDark: isDark, cornerRadius: 6)
                    .onSubmit(addTodo)
                Button(action: addTodo) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(settings.accentColor)
                }
                .buttonStyle(.plain)
            }

            ForEach(settings.data.todoItems) { item in
                HStack(spacing: 8) {
                    Button {
                        if let idx = settings.data.todoItems.firstIndex(where: { $0.id == item.id }) {
                            settings.data.todoItems[idx].isCompleted.toggle()
                        }
                    } label: {
                        Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(item.isCompleted ? settings.accentColor : .secondary)
                    }
                    .buttonStyle(.plain)

                    Text(item.title)
                        .font(.system(size: 12))
                        .strikethrough(item.isCompleted)
                        .foregroundColor(item.isCompleted ? .secondary : (isDark ? .white : .black))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        settings.data.todoItems.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    private func addTodo() {
        let trimmed = newTodoText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        settings.data.todoItems.insert(TodoItem(title: trimmed), at: 0)
        newTodoText = ""
    }

    // MARK: - Sticky Notes Widget

    @ViewBuilder
    private func notesCard(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Sticky Notes", systemImage: "note.text")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Color(hex: "#FFB900"))

            TextEditor(text: $settings.data.stickyNoteText)
                .font(.system(size: 12))
                .scrollContentBackground(.hidden)
                .frame(minHeight: 74, maxHeight: 110)
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isDark ? Color(hex: "#FFB900").opacity(0.08) : Color(hex: "#FFF7D1"))
                )
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    // MARK: - World Clocks Widget

    @ViewBuilder
    private func worldClockCard(isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("World Clocks", systemImage: "globe.americas")
                .font(.system(size: 12.5, weight: .semibold))

            HStack(spacing: 8) {
                ForEach(settings.data.worldClocks) { wc in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(wc.city)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text(formattedZoneTime(wc.timezoneID))
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .fluentInnerCard(isDark: isDark, cornerRadius: 7)
                }
            }
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    // MARK: - Quick Folders Widget

    @ViewBuilder
    private func quickFoldersCard(isDark: Bool) -> some View {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folders: [(String, String, URL)] = [
            ("Desktop", "menubar.dock.rectangle", home.appendingPathComponent("Desktop")),
            ("Documents", "doc.fill", home.appendingPathComponent("Documents")),
            ("Downloads", "arrow.down.circle.fill", home.appendingPathComponent("Downloads")),
            ("Applications", "square.grid.2x2.fill", URL(fileURLWithPath: "/Applications"))
        ]

        VStack(alignment: .leading, spacing: 8) {
            Label("Quick Access", systemImage: "folder.fill")
                .font(.system(size: 12.5, weight: .semibold))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(folders, id: \.0) { folder in
                    Button {
                        NSWorkspace.shared.open(folder.2)
                        controller.closeFlyout()
                    } label: {
                        FluentHoverPill(isDark: isDark, cornerRadius: 7) {
                            HStack(spacing: 8) {
                                Image(systemName: folder.1)
                                    .foregroundColor(settings.accentColor)
                                Text(folder.0)
                                    .font(.system(size: 12))
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .fluentInnerCard(isDark: isDark, cornerRadius: 10)
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: system.currentTime)
        switch hour {
        case 5..<12: return "Good morning, \(NSUserName())"
        case 12..<18: return "Good afternoon, \(NSUserName())"
        default: return "Good evening, \(NSUserName())"
        }
    }

    private var formattedFullDate: String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, d MMMM yyyy"
        return f.string(from: system.currentTime)
    }

    private func formattedZoneTime(_ tzID: String) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: tzID) ?? .current
        f.dateFormat = settings.data.use24HourClock ? "HH:mm" : "h:mm a"
        return f.string(from: system.currentTime)
    }
}

private struct MetricRing: View {
    let label: String
    let valueText: String
    let progress: Double
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.22), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.02, min(1, progress))))
                    .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
            }
            .frame(width: 52, height: 52)
            Text(label)
                .font(.system(size: 11, weight: .semibold))
            Text(valueText)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
