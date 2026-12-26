import SwiftUI
import AppKit

struct NotificationCalendarView: View {
    @ObservedObject var settings = SettingsStore.shared
    @ObservedObject var system = SystemServices.shared
    @ObservedObject var controller = TaskbarWindowController.shared

    @State private var displayedMonth: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var isCalendarExpanded: Bool = true

    private let calendar = Calendar.current
    private let weekdays = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    var body: some View {
        let isDark = settings.isDarkModeActive

        VStack(spacing: 12) {
            // Top Card: Windows 11 Notification Center
            VStack(spacing: 0) {
                HStack {
                    Text("Notifications")
                        .font(.system(size: 13.5, weight: .semibold))
                    Spacer()

                    // Do Not Disturb Bell Toggle
                    Button {
                        system.toggleDoNotDisturb()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: system.isDoNotDisturb ? "moon.fill" : "bell")
                                .font(.system(size: 11))
                            Text(system.isDoNotDisturb ? "DND On" : "DND")
                                .font(.system(size: 11))
                        }
                        .foregroundColor(system.isDoNotDisturb ? .white : (isDark ? .white.opacity(0.85) : .black.opacity(0.75)))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(system.isDoNotDisturb ? settings.accentColor : (isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)))
                        )
                    }
                    .buttonStyle(.plain)

                    if !system.notifications.isEmpty {
                        Button("Clear all") {
                            withAnimation {
                                system.clearAllNotifications()
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .fluentInnerCard(isDark: isDark, cornerRadius: 5)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Divider().opacity(0.18)

                if system.notifications.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: system.isDoNotDisturb ? "moon.zzz.fill" : "bell.slash")
                            .font(.system(size: 24))
                            .foregroundColor(.secondary.opacity(0.6))
                        Text(system.isDoNotDisturb ? "Do not disturb is on" : "No new notifications")
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                } else {
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(spacing: 8) {
                            ForEach(system.notifications) { note in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: note.symbolName)
                                        .font(.system(size: 14))
                                        .foregroundColor(settings.accentColor)
                                        .frame(width: 26, height: 26)
                                        .background(Circle().fill(settings.accentColor.opacity(0.16)))

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(note.appName)
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundColor(.secondary)
                                            Spacer()
                                            Text(relativeTime(note.timestamp))
                                                .font(.system(size: 10))
                                                .foregroundColor(.secondary)
                                        }
                                        Text(note.title)
                                            .font(.system(size: 12, weight: .semibold))
                                        Text(note.body)
                                            .font(.system(size: 11.5))
                                            .foregroundColor(.secondary)
                                            .lineLimit(3)
                                    }

                                    Button {
                                        withAnimation { system.removeNotification(note.id) }
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(10)
                                .fluentInnerCard(isDark: isDark, cornerRadius: 8)
                            }
                        }
                        .padding(12)
                    }
                    .frame(maxHeight: 200)
                }
            }
            .fluentFlyoutSurface(cornerRadius: 12)

            // Bottom Card: Interactive Monthly Calendar + Windows 11 Focus Sessions
            VStack(spacing: 0) {
                // Date Header + Collapse Chevron
                HStack {
                    Button {
                        displayedMonth = Date()
                        selectedDate = Date()
                    } label: {
                        Text(headerFullDate)
                            .font(.system(size: 13.5, weight: .medium))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            isCalendarExpanded.toggle()
                        }
                    } label: {
                        FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                            Image(systemName: isCalendarExpanded ? "chevron.down" : "chevron.up")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 26, height: 26)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                if isCalendarExpanded {
                    Divider().opacity(0.18)

                    VStack(spacing: 10) {
                        // Month Title + Up/Down Navigators
                        HStack {
                            Text(monthYearTitle)
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Button { shiftMonth(-1) } label: {
                                FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 11, weight: .semibold))
                                        .frame(width: 26, height: 26)
                                }
                            }
                            .buttonStyle(.plain)

                            Button { shiftMonth(1) } label: {
                                FluentHoverPill(isDark: isDark, cornerRadius: 5) {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .frame(width: 26, height: 26)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        // Weekday Headers
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 4) {
                            ForEach(weekdays, id: \.self) { wd in
                                Text(wd)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)
                                    .frame(height: 22)
                            }
                        }

                        // Calendar Days Grid
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 4) {
                            ForEach(monthDays(), id: \.self) { day in
                                let isToday = calendar.isDateInToday(day)
                                let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
                                let isCurrentMonth = calendar.isDate(day, equalTo: displayedMonth, toGranularity: .month)

                                Button {
                                    selectedDate = day
                                } label: {
                                    Text("\(calendar.component(.day, from: day))")
                                        .font(.system(size: 12, weight: isToday ? .bold : .regular))
                                        .foregroundColor(
                                            isToday ? .white :
                                            (isCurrentMonth ? (isDark ? .white : .black) : .secondary.opacity(0.45))
                                        )
                                        .frame(width: 34, height: 34)
                                        .background(
                                            Circle()
                                                .fill(isToday ? settings.accentColor : Color.clear)
                                        )
                                        .overlay(
                                            Circle()
                                                .strokeBorder(isSelected && !isToday ? settings.accentColor : Color.clear, lineWidth: 1.5)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(14)
                }

                Divider().opacity(0.18)

                // Windows 11 Focus Sessions Bar!
                HStack(spacing: 10) {
                    if system.focusSessionActive {
                        Image(systemName: "timer")
                            .foregroundColor(settings.accentColor)
                        Text("Focusing: \(system.formattedFocusRemaining)")
                            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                        Spacer()
                        Button("End session") {
                            system.stopFocusSession()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    } else {
                        HStack(spacing: 6) {
                            Button {
                                settings.data.focusDurationMinutes = max(5, settings.data.focusDurationMinutes - 5)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 24, height: 24)
                                    .fluentInnerCard(isDark: isDark, cornerRadius: 5)
                            }
                            .buttonStyle(.plain)

                            Text("\(settings.data.focusDurationMinutes) mins")
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                                .frame(width: 58)

                            Button {
                                settings.data.focusDurationMinutes = min(180, settings.data.focusDurationMinutes + 5)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 24, height: 24)
                                    .fluentInnerCard(isDark: isDark, cornerRadius: 5)
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            system.startFocusSession(minutes: settings.data.focusDurationMinutes)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 10))
                                Text("Focus")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(settings.accentColor))
                            .foregroundColor(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(isDark ? Color.black.opacity(0.18) : Color.black.opacity(0.03))
            }
            .fluentFlyoutSurface(cornerRadius: 12)
        }
        .frame(width: 350)
    }

    private var headerFullDate: String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: system.currentTime)
    }

    private var monthYearTitle: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: displayedMonth)
    }

    private func shiftMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func monthDays() -> [Date] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth) else { return [] }
        let firstDay = monthInterval.start
        // Monday-based weekday offset (Mon=0 ... Sun=6)
        let weekday = calendar.component(.weekday, from: firstDay)
        let mondayOffset = (weekday + 5) % 7
        guard let gridStart = calendar.date(byAdding: .day, value: -mondayOffset, to: firstDay) else { return [] }
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: gridStart) }
    }

    private func relativeTime(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: system.currentTime)
    }
}
