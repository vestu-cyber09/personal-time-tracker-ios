import Charts
import SwiftUI

enum TrackerPalette {
    private static func color(hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    static func categoryColor(_ category: String) -> Color {
        switch category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "business":
            return color(hex: 0x22C55E)
        case "studies":
            return color(hex: 0xF28C28)
        case "entertainment":
            return color(hex: 0xE53935)
        case "personal":
            return color(hex: 0x9400D3)
        case "family":
            return color(hex: 0x2563EB)
        case "sleep":
            return color(hex: 0xD000A8)
        case "morning routine":
            return color(hex: 0xE6C229)
        default:
            return .gray
        }
    }

    static func classificationColor(_ classification: ActivityClassification) -> Color {
        switch classification {
        case .productive:
            return Color(red: 0.20, green: 0.72, blue: 0.43)
        case .unproductive:
            return Color(red: 0.98, green: 0.55, blue: 0.20)
        case .personal:
            return .gray
        }
    }
}

struct SessionSelectionBar: View {
    let selectedCount: Int
    let isDeleting: Bool
    let onDelete: () -> Void

    var body: some View {
        HStack {
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.primary)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .disabled(selectedCount == 0 || isDeleting)
            .accessibilityLabel("Delete selected sessions")

            Spacer()

            Text("\(selectedCount) Selected")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 18)
        .frame(height: 64)
        .background(.regularMaterial, in: Capsule())
        .overlay {
            Capsule()
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

enum TrackerCalendar {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata") ?? .current
        calendar.firstWeekday = 2
        return calendar
    }

    static func dateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func date(from key: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: key)
    }

    static func formatDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func formatClock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    static func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy h:mm a"
        return formatter.string(from: date)
    }

    static func localDateTime(dateKey: String, time: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: "\(dateKey) \(time)")
    }

    fileprivate static func sleepEntry(from record: CloudSleepRecord) -> SleepEntry? {
        guard let wakeUp = localDateTime(
            dateKey: record.wakeUpDate,
            time: record.wakeUpTime
        ), var sleepStart = localDateTime(
            dateKey: record.wakeUpDate,
            time: record.sleepStartTime
        ) else {
            return nil
        }
        if sleepStart > wakeUp,
           let previousDay = calendar.date(byAdding: .day, value: -1, to: sleepStart) {
            sleepStart = previousDay
        }
        let duration = wakeUp.timeIntervalSince(sleepStart)
        guard duration > 0, duration <= 24 * 60 * 60 else { return nil }
        return SleepEntry(
            id: record.sessionId ?? "\(record.wakeUpDate)-\(record.sleepStartTime)-\(record.wakeUpTime)",
            sleepStart: sleepStart,
            wakeUp: wakeUp
        )
    }

    fileprivate static func sleepEntry(from session: TrackedSession) -> SleepEntry? {
        guard session.category.caseInsensitiveCompare("Sleep") == .orderedSame,
              let wakeUp = session.endedAt else {
            return nil
        }
        let duration = wakeUp.timeIntervalSince(session.startedAt)
        guard duration > 0, duration <= 24 * 60 * 60 else { return nil }
        return SleepEntry(id: session.id, sleepStart: session.startedAt, wakeUp: wakeUp)
    }

    static func dayInterval(for date: Date) -> DateInterval? {
        calendar.dateInterval(of: .day, for: date)
    }

    static func intervals(for session: TrackedSession, in day: DateInterval, now: Date) -> [DateInterval] {
        intervals(for: session, intersecting: day, now: now)
    }

    static func intervals(
        for session: TrackedSession,
        intersecting window: DateInterval,
        now: Date
    ) -> [DateInterval] {
        let sourceIntervals: [DateInterval]
        if session.segments.isEmpty {
            let end: Date
            if let endedAt = session.endedAt {
                end = endedAt
            } else if session.isPaused {
                end = session.startedAt.addingTimeInterval(session.elapsedBeforePause)
            } else {
                end = now
            }
            sourceIntervals = end > session.startedAt
                ? [DateInterval(start: session.startedAt, end: end)]
                : []
        } else {
            sourceIntervals = session.segments.compactMap { segment in
                let end = segment.endedAt ?? (session.isPaused ? segment.startedAt : now)
                guard end > segment.startedAt else { return nil }
                return DateInterval(start: segment.startedAt, end: end)
            }
        }

        return sourceIntervals.compactMap { interval in
            let start = max(interval.start, window.start)
            let end = min(interval.end, window.end)
            guard end > start else { return nil }
            return DateInterval(start: start, end: end)
        }
    }

    static func seconds(for session: TrackedSession, in day: DateInterval, now: Date) -> TimeInterval {
        intervals(for: session, in: day, now: now)
            .reduce(0) { $0 + $1.duration }
    }

    static func combinedDuration(of intervals: [DateInterval]) -> TimeInterval {
        let sorted = intervals.sorted { $0.start < $1.start }
        guard var current = sorted.first else { return 0 }
        var total: TimeInterval = 0
        for interval in sorted.dropFirst() {
            if interval.start <= current.end {
                current = DateInterval(start: current.start, end: max(current.end, interval.end))
            } else {
                total += current.duration
                current = interval
            }
        }
        return total + current.duration
    }

    static func dateIntervals(from start: Date, through end: Date) -> [DateInterval] {
        guard start <= end else { return [] }
        var intervals: [DateInterval] = []
        var cursor = calendar.startOfDay(for: start)
        let lastDay = calendar.startOfDay(for: end)
        while cursor <= lastDay, let interval = dayInterval(for: cursor) {
            intervals.append(interval)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return intervals
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        TimerClockFormatter.string(from: seconds)
    }

    static func durationAxis() -> some AxisContent {
        AxisMarks { value in
            AxisValueLabel {
                if let seconds = value.as(Double.self) {
                    Text(formatDuration(seconds))
                }
            }
        }
    }
}

private struct TrackerEmptyState: View {
    let title: String
    let symbol: String
    let description: String

    var body: some View {
        VStack(spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.headline)
            Text(description)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}

private struct CategoryTotal: Identifiable {
    let category: String
    let seconds: TimeInterval
    var id: String { category }
}

private struct DayTotal: Identifiable {
    let day: DateInterval
    let seconds: TimeInterval
    var id: Date { day.start }
}

private struct HourCategoryTotal: Identifiable {
    let hour: Date
    let category: String
    let seconds: TimeInterval
    var id: String { "\(hour.timeIntervalSince1970)-\(category)" }
}

private struct SleepEntry: Identifiable {
    let id: String
    let sleepStart: Date
    let wakeUp: Date

    var duration: TimeInterval { max(0, wakeUp.timeIntervalSince(sleepStart)) }
    var wakeUpDateKey: String { TrackerCalendar.dateKey(wakeUp) }
}

private struct SleepDay: Identifiable {
    let id: String
    let date: Date
    let entries: [SleepEntry]

    var sleepStart: Date { entries.map(\.sleepStart).min() ?? date }
    var wakeUp: Date { entries.map(\.wakeUp).max() ?? date }
    var duration: TimeInterval {
        TrackerCalendar.combinedDuration(of: entries.map {
            DateInterval(start: $0.sleepStart, end: $0.wakeUp)
        })
    }
}

private struct SleepComparison: Identifiable {
    let day: SleepDay
    let productiveSeconds: TimeInterval
    var id: String { day.id }
}

private struct MorningRoutineSummary {
    let wakeUp: Date
    let firstProductiveAt: Date?
    let elapsedSeconds: TimeInterval
    let categoryTotals: [CategoryTotal]
    let entertainmentSeconds: TimeInterval
}

private struct ClassificationTotal: Identifiable {
    let classification: ActivityClassification
    let seconds: TimeInterval
    let categories: [CategoryTotal]
    var id: String { classification.id }
}

private struct TimelineItem: Identifiable {
    let session: TrackedSession
    let interval: DateInterval

    var id: String { "\(session.id)-\(interval.start.timeIntervalSince1970)" }
}

private struct DashboardSheet: Identifiable {
    enum Content {
        case session(TrackedSession)
        case day(DateInterval)
    }

    let id: String
    let content: Content

    static func session(_ session: TrackedSession) -> DashboardSheet {
        DashboardSheet(id: "session-\(session.id)", content: .session(session))
    }

    static func day(_ interval: DateInterval) -> DashboardSheet {
        DashboardSheet(id: "day-\(interval.start.timeIntervalSince1970)", content: .day(interval))
    }
}

struct SessionSummarySheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: TrackedSession

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var summaryDate: Date { session.endedAt ?? Date() }
    private var estimateSeconds: TimeInterval? {
        session.estimatedDurationSeconds.map { TimeInterval($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.activity)
                            .font(.title2.weight(.bold))
                        Text("\(session.category) · \(TrackerCalendar.formatTimestamp(session.startedAt))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        if let estimateSeconds {
                            SessionMetricCard(
                                title: "Estimated work",
                                value: summaryDuration(estimateSeconds)
                            )
                        }
                        SessionMetricCard(
                            title: "Actual work",
                            value: summaryDuration(session.duration)
                        )
                        SessionMetricCard(
                            title: "Interruption",
                            value: summaryDuration(session.interruption(at: summaryDate))
                        )
                        SessionMetricCard(
                            title: "Total duration",
                            value: summaryDuration(session.totalElapsed(at: summaryDate))
                        )
                    }

                    if let estimateSeconds {
                        let difference = session.duration - estimateSeconds
                        HStack {
                            Text(difference > 0
                                ? "Time over estimate"
                                : difference < 0 ? "Time under estimate" : "On estimate")
                                .font(.headline)
                            Spacer()
                            Text("\(difference >= 0 ? "+" : "−")\(summaryDuration(abs(difference)))")
                                .font(.headline)
                                .foregroundStyle(difference > 0 ? .red : TrackerTheme.accent)
                                .monospacedDigit()
                        }
                        .padding(.top, 4)
                    }

                    Text("Actual work excludes paused time. Paused time is counted as interruption.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func summaryDuration(_ seconds: TimeInterval) -> String {
        return TrackerCalendar.formatDuration(seconds)
    }
}

private struct DailyActivitySheet: View {
    @ObservedObject var store: TimerStore
    let sessions: [TrackedSession]
    let day: DateInterval
    let now: Date
    @State private var isSelectingSessions = false
    @State private var selectedSessionIDs = Set<String>()
    @State private var pendingDeletionIDs = Set<String>()
    @State private var isDeletingSessions = false
    @State private var isDeleteConfirmationPresented = false

    private var items: [TimelineItem] {
        sessions
            .flatMap { session in
                TrackerCalendar.intervals(for: session, in: day, now: now)
                    .map { TimelineItem(session: session, interval: $0) }
            }
            .sorted { $0.interval.start < $1.interval.start }
    }

    private var categoryTotals: [CategoryTotal] {
        Dictionary(grouping: items, by: \.session.category)
            .map { category, records in
                CategoryTotal(
                    category: category,
                    seconds: records.reduce(0) { $0 + $1.interval.duration }
                )
            }
            .sorted { $0.seconds > $1.seconds }
    }

    private var totalSeconds: TimeInterval {
        items.reduce(0) { $0 + $1.interval.duration }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Total tracked")
                        Spacer()
                        Text(TrackerCalendar.formatDuration(totalSeconds))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    if !categoryTotals.isEmpty {
                        Chart(categoryTotals) { item in
                            BarMark(
                                x: .value("Category", item.category),
                                y: .value("Duration", item.seconds)
                            )
                            .foregroundStyle(TrackerPalette.categoryColor(item.category).gradient)
                        }
                        .frame(height: 180)
                        .chartYAxis { TrackerCalendar.durationAxis() }
                    }
                }

                Section("Activity timeline") {
                    if items.isEmpty {
                        TrackerEmptyState(
                            title: "No activity",
                            symbol: "clock",
                            description: "There are no sessions for this day."
                        )
                    } else {
                        ForEach(items) { item in
                            HStack(alignment: .top, spacing: 12) {
                                if isSelectingSessions {
                                    Image(systemName: selectedSessionIDs.contains(item.session.id)
                                        ? "checkmark.circle.fill"
                                        : "circle")
                                        .foregroundStyle(
                                            selectedSessionIDs.contains(item.session.id)
                                                ? TrackerTheme.accent
                                                : Color.secondary
                                        )
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(TrackerCalendar.formatClock(item.interval.start))
                                    Text(TrackerCalendar.formatClock(item.interval.end))
                                }
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.session.activity)
                                        .font(.headline)
                                    Text(item.session.category)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Text(TrackerCalendar.formatDuration(item.interval.duration))
                                    .font(.caption.monospacedDigit())
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if isSelectingSessions, item.session.endedAt != nil {
                                    toggleSessionSelection(item.session.id)
                                }
                            }
                            .onLongPressGesture {
                                guard item.session.endedAt != nil, !isDeletingSessions else { return }
                                isSelectingSessions = true
                                selectedSessionIDs.insert(item.session.id)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityHint("Touch and hold to select for deletion.")
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteSessions([item.session.id])
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .disabled(isSelectingSessions || isDeletingSessions || item.session.endedAt == nil)
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isSelectingSessions {
                    SessionSelectionBar(
                        selectedCount: selectedSessionIDs.count,
                        isDeleting: isDeletingSessions
                    ) {
                        pendingDeletionIDs = selectedSessionIDs
                        isDeleteConfirmationPresented = true
                    }
                }
            }
            .navigationTitle(TrackerCalendar.formatDay(day.start))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingSessions {
                        Button("Cancel", action: cancelSelection)
                            .disabled(isDeletingSessions)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.sessions.map(\.id))
            .alert("Delete sessions?", isPresented: $isDeleteConfirmationPresented) {
                Button("Delete", role: .destructive) {
                    deleteSessions(pendingDeletionIDs)
                }
                Button("Cancel", role: .cancel) {
                    pendingDeletionIDs.removeAll()
                }
            } message: {
                Text("This permanently deletes \(pendingDeletionIDs.count) \(pendingDeletionIDs.count == 1 ? "session" : "sessions") from your Google Sheet.")
            }
            .onDisappear {
                cancelSelection()
            }
        }
    }

    private func toggleSessionSelection(_ sessionID: String) {
        if selectedSessionIDs.contains(sessionID) {
            selectedSessionIDs.remove(sessionID)
            if selectedSessionIDs.isEmpty {
                isSelectingSessions = false
            }
        } else {
            selectedSessionIDs.insert(sessionID)
        }
    }

    private func cancelSelection() {
        selectedSessionIDs.removeAll()
        pendingDeletionIDs.removeAll()
        isSelectingSessions = false
    }

    private func deleteSessions(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty, !isDeletingSessions else { return }
        isDeletingSessions = true
        Task {
            if await store.deleteSessions(sessionIDs) {
                selectedSessionIDs.subtract(sessionIDs)
                pendingDeletionIDs.removeAll()
                if selectedSessionIDs.isEmpty {
                    isSelectingSessions = false
                }
            }
            isDeletingSessions = false
        }
    }
}

private struct SessionMetricCard: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .padding(14)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}

enum DashboardPeriod: String, CaseIterable, Identifiable {
    case today = "Today"
    case yesterday = "Yesterday"
    case week = "This week"
    case custom = "Custom"

    var id: String { rawValue }
}

struct TrackerDashboardView: View {
    @ObservedObject var store: TimerStore
    @Binding var period: DashboardPeriod
    @Binding var customStart: Date
    @Binding var customEnd: Date
    @State private var now = Date()
    @State private var selectedCategoryID: String?
    @State private var selectedAngle: Double?
    @State private var selectedDailyChartDate: Date?
    @State private var activeSheet: DashboardSheet?
    @State private var isSelectingTimelineSessions = false
    @State private var selectedTimelineSessionIDs = Set<String>()
    @State private var timelineSessionsPendingDeletion = Set<String>()
    @State private var isDeletingTimelineSessions = false
    @State private var isTimelineDeleteConfirmationPresented = false

    private var selectedDays: [DateInterval] {
        let calendar = TrackerCalendar.calendar
        switch period {
        case .today:
            return TrackerCalendar.dayInterval(for: now).map { [$0] } ?? []
        case .yesterday:
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  let interval = TrackerCalendar.dayInterval(for: yesterday) else { return [] }
            return [interval]
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return TrackerCalendar.dateIntervals(from: start, through: now)
        case .custom:
            return TrackerCalendar.dateIntervals(from: min(customStart, customEnd), through: max(customStart, customEnd))
        }
    }

    private var categoryTotals: [CategoryTotal] {
        let names = Set(store.categories + allSessions.map(\.category))
        return names.map { name in
            let seconds = selectedDays.reduce(0.0) { total, day in
                total + allSessions
                    .filter { $0.category == name }
                    .reduce(0.0) { $0 + TrackerCalendar.seconds(for: $1, in: day, now: now) }
            }
            return CategoryTotal(category: name, seconds: seconds)
        }
        .filter { $0.seconds > 0 }
        .sorted { $0.seconds > $1.seconds }
    }

    private var dailyTotals: [DayTotal] {
        selectedDays.map { day in
            let seconds = allSessions.reduce(0.0) {
                $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
            }
            return DayTotal(day: day, seconds: seconds)
        }
    }

    private var dailyActivityTotals: [DayTotal] {
        dailyTotals.filter { $0.seconds > 0 }
    }

    private var selectedDailyTotal: DayTotal? {
        guard let selectedDailyChartDate else { return nil }
        return dailyTotals.first {
            TrackerCalendar.calendar.isDate($0.day.start, inSameDayAs: selectedDailyChartDate)
        }
    }

    private var hourlyCategoryTotals: [HourCategoryTotal] {
        guard let selectedDailyTotal else { return [] }
        var totals: [String: TimeInterval] = [:]
        var hourStarts: [String: Date] = [:]
        for item in timelineItems(for: selectedDailyTotal.day) {
            var cursor = item.interval.start
            while cursor < item.interval.end,
                  let hour = TrackerCalendar.calendar.dateInterval(of: .hour, for: cursor) {
                let segmentEnd = min(hour.end, item.interval.end)
                guard segmentEnd > cursor else { break }
                let key = "\(hour.start.timeIntervalSince1970)-\(item.session.category)"
                totals[key, default: 0] += segmentEnd.timeIntervalSince(cursor)
                hourStarts[key] = hour.start
                cursor = segmentEnd
            }
        }
        return totals.compactMap { key, seconds in
            guard let separator = key.firstIndex(of: "-"),
                  let hour = hourStarts[key] else { return nil }
            let category = String(key[key.index(after: separator)...])
            return HourCategoryTotal(hour: hour, category: category, seconds: seconds)
        }
        .sorted {
            $0.hour == $1.hour ? $0.category < $1.category : $0.hour < $1.hour
        }
    }

    private var filteredSessions: [TrackedSession] {
        allSessions
            .filter { session in
                selectedDays.contains { day in
                    TrackerCalendar.seconds(for: session, in: day, now: now) > 0
                }
            }
            .sorted { $0.startedAt > $1.startedAt }
    }

    private var totalSeconds: TimeInterval {
        dailyTotals.reduce(0) { $0 + $1.seconds }
    }

    private var allSessions: [TrackedSession] {
        guard let activeSession = store.activeSession,
              !store.sessions.contains(where: { $0.id == activeSession.id }) else {
            return store.sessions
        }
        return store.sessions + [activeSession]
    }

    private var periodSeconds: TimeInterval {
        switch period {
        case .custom:
            return selectedDays.reduce(0) { $0 + $1.duration }
        case .today, .yesterday, .week:
            return selectedDays.reduce(0) { total, day in
                total + max(0, min(day.end, now).timeIntervalSince(day.start))
            }
        }
    }

    private var selectedCategoryTotal: CategoryTotal? {
        categoryTotals.first { $0.category == selectedCategoryID }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Date range", selection: $period) {
                        ForEach(DashboardPeriod.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if period == .custom {
                        DatePicker("From", selection: $customStart, displayedComponents: .date)
                        DatePicker("To", selection: $customEnd, displayedComponents: .date)
                    }
                }

                Section("Summary") {
                    metricRow("Tracked in period", value: TrackerCalendar.formatDuration(totalSeconds))
                    metricRow("Total time in period", value: TrackerCalendar.formatDuration(periodSeconds))
                    metricRow("Sessions in range", value: "\(filteredSessions.count)")
                }

                Section("Time by category") {
                    if categoryTotals.isEmpty {
                        TrackerEmptyState(title: "No tracked time", symbol: "chart.pie", description: "Start a timer to see your category breakdown.")
                    } else {
                        categoryChart
                        ForEach(categoryTotals) { item in
                            Button {
                                toggleCategorySelection(item)
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(TrackerPalette.categoryColor(item.category))
                                        .frame(width: 8, height: 8)
                                    Text(item.category)
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.seconds))
                                        .fontWeight(.semibold)
                                        .monospacedDigit()
                                        .foregroundStyle(TrackerPalette.categoryColor(item.category))
                                    if selectedCategoryID == item.category {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(TrackerTheme.accent)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if dailyActivityTotals.count >= 2 {
                    Section("Daily time") {
                        if #available(iOS 17.0, *) {
                            Chart(dailyActivityTotals) { item in
                                BarMark(
                                    x: .value("Day", item.day.start, unit: .day),
                                    y: .value("Tracked duration", item.seconds)
                                )
                                .foregroundStyle(
                                    selectedDailyTotal?.id == item.id
                                        ? TrackerTheme.accent
                                        : TrackerTheme.accent.opacity(selectedDailyChartDate == nil ? 1 : 0.35)
                                )
                            }
                            .chartOverlay { proxy in
                                GeometryReader { geometry in
                                    Rectangle()
                                        .fill(.clear)
                                        .contentShape(Rectangle())
                                        .gesture(
                                            SpatialTapGesture().onEnded { value in
                                                guard let plotFrame = proxy.plotFrame,
                                                      let date = proxy.value(
                                                        atX: value.location.x - geometry[plotFrame].minX,
                                                        as: Date.self
                                                      ) else { return }
                                                toggleDailyChartSelection(on: date)
                                            }
                                        )
                                }
                            }
                            .frame(height: 210)
                            .chartYAxis { TrackerCalendar.durationAxis() }
                        } else {
                            Chart(dailyActivityTotals) { item in
                                BarMark(
                                    x: .value("Day", item.day.start, unit: .day),
                                    y: .value("Tracked duration", item.seconds)
                                )
                                .foregroundStyle(TrackerTheme.accent.gradient)
                            }
                            .frame(height: 210)
                            .chartYAxis { TrackerCalendar.durationAxis() }
                            ForEach(dailyActivityTotals) { item in
                                Button {
                                    toggleDailyChartSelection(on: item.day.start)
                                } label: {
                                    HStack {
                                        Text(TrackerCalendar.formatDay(item.day.start))
                                        Spacer()
                                        Text(TrackerCalendar.formatDuration(item.seconds))
                                            .monospacedDigit()
                                        if selectedDailyTotal?.id == item.id {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(TrackerTheme.accent)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        if let selectedDailyTotal {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(TrackerCalendar.formatDay(selectedDailyTotal.day.start))
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Button {
                                        selectedDailyChartDate = nil
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .accessibilityLabel("Clear selected day")
                                }
                                metricRow(
                                    "Total tracked",
                                    value: TrackerCalendar.formatDuration(selectedDailyTotal.seconds)
                                )
                                if hourlyCategoryTotals.isEmpty {
                                    Text("No activity recorded for this day.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Chart(hourlyCategoryTotals) { item in
                                        BarMark(
                                            x: .value("Hour", item.hour, unit: .hour),
                                            y: .value("Tracked duration", item.seconds)
                                        )
                                        .foregroundStyle(by: .value("Category", item.category))
                                    }
                                    .chartXScale(
                                        domain: selectedDailyTotal.day.start...selectedDailyTotal.day.end
                                    )
                                    .chartYScale(domain: 0...3600)
                                    .chartForegroundStyleScale(
                                        domain: Array(Set(hourlyCategoryTotals.map(\.category))).sorted(),
                                        range: Array(Set(hourlyCategoryTotals.map(\.category))).sorted()
                                            .map { TrackerPalette.categoryColor($0) }
                                    )
                                    .chartXAxis {
                                        AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                                            AxisValueLabel(
                                                format: .dateTime.hour(.defaultDigits(amPM: .abbreviated))
                                            )
                                        }
                                    }
                                    .chartYAxis { TrackerCalendar.durationAxis() }
                                    .frame(height: 170)
                                }
                            }
                            .padding(.top, 8)
                        }
                    }
                } else if let dailyTotal = dailyActivityTotals.first {
                    Section {
                        metricRow(
                            "Total tracked",
                            value: TrackerCalendar.formatDuration(dailyTotal.seconds)
                        )
                    }
                }

                Section("Daily activity timeline") {
                    if filteredSessions.isEmpty {
                        TrackerEmptyState(title: "No activity", symbol: "clock", description: "There are no sessions in this date range.")
                    } else {
                        ForEach(selectedDays.reversed(), id: \.start) { day in
                            let items = timelineItems(for: day)
                            if !items.isEmpty {
                                Button {
                                    activeSheet = .day(day)
                                } label: {
                                    HStack {
                                        Text(TrackerCalendar.formatDay(day.start))
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                ForEach(items) { item in
                                    timelineRow(item)
                                }
                            }
                        }
                    }
                }

            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isSelectingTimelineSessions {
                    SessionSelectionBar(
                        selectedCount: selectedTimelineSessionIDs.count,
                        isDeleting: isDeletingTimelineSessions
                    ) {
                        timelineSessionsPendingDeletion = selectedTimelineSessionIDs
                        isTimelineDeleteConfirmationPresented = true
                    }
                }
            }
            .navigationTitle("Time")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingTimelineSessions {
                        Button("Cancel", action: cancelTimelineSelection)
                            .disabled(isDeletingTimelineSessions)
                    }
                }
            }
            .refreshable { await store.synchronize() }
            .animation(.easeInOut(duration: 0.18), value: store.sessions.map(\.id))
            .task(id: store.activeSession?.isPaused) {
                await updateClockWhileTimerRuns()
            }
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .sheet(item: $activeSheet, onDismiss: {
                selectedDailyChartDate = nil
            }) { sheet in
                switch sheet.content {
                case .session(let session):
                    SessionSummarySheet(session: session)
                        .presentationDetents([.medium, .large])
                case .day(let day):
                    DailyActivitySheet(store: store, sessions: allSessions, day: day, now: now)
                        .presentationDetents([.large])
                }
            }
            .alert("Delete sessions?", isPresented: $isTimelineDeleteConfirmationPresented) {
                Button("Delete", role: .destructive, action: deletePendingTimelineSessions)
                Button("Cancel", role: .cancel) {
                    timelineSessionsPendingDeletion.removeAll()
                }
            } message: {
                Text("This permanently deletes \(timelineSessionsPendingDeletion.count) \(timelineSessionsPendingDeletion.count == 1 ? "session" : "sessions") from your Google Sheet.")
            }
            .onChange(of: period) { _ in
                selectedCategoryID = nil
                selectedAngle = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: customStart) { _ in
                selectedCategoryID = nil
                selectedAngle = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: customEnd) { _ in
                selectedCategoryID = nil
                selectedAngle = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: categoryTotals.map(\.category)) { categoryIDs in
                if let selectedCategoryID, !categoryIDs.contains(selectedCategoryID) {
                    self.selectedCategoryID = nil
                    selectedAngle = nil
                }
            }
            .onChange(of: store.sessions.map(\.id)) { sessionIDs in
                selectedTimelineSessionIDs.formIntersection(sessionIDs)
                if selectedTimelineSessionIDs.isEmpty {
                    isSelectingTimelineSessions = false
                }
            }
            .onDisappear {
                cancelTimelineSelection()
            }
        }
    }

    @ViewBuilder
    private var categoryChart: some View {
        if #available(iOS 17.0, *) {
            if let selectedCategoryTotal {
                HStack(spacing: 16) {
                    donutChart
                        .frame(width: 142, height: 142)
                    selectedCategoryDetails(selectedCategoryTotal)
                }
                .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                donutChart
                    .frame(height: 220)
            }
        } else {
            if let selectedCategoryTotal {
                HStack(spacing: 16) {
                    categoryBarChart
                        .frame(width: 142, height: 142)
                    selectedCategoryDetails(selectedCategoryTotal)
                }
                .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                categoryBarChart
                    .frame(height: 210)
            }
        }
    }

    @available(iOS 17.0, *)
    private var donutChart: some View {
        Chart(categoryTotals) { item in
            SectorMark(
                angle: .value("Tracked time", item.seconds),
                innerRadius: .ratio(selectedCategoryID == nil ? 0.62 : 0.7),
                angularInset: 2
            )
            .foregroundStyle(by: .value("Category", item.category))
            .opacity(selectedCategoryID == nil || selectedCategoryID == item.category ? 1 : 0.28)
        }
        .chartLegend(.hidden)
        .chartForegroundStyleScale(
            domain: categoryTotals.map(\.category),
            range: categoryTotals.map { TrackerPalette.categoryColor($0.category) }
        )
        .chartAngleSelection(value: $selectedAngle)
        .onChange(of: selectedAngle) { angle in
            guard let angle else {
                selectedCategoryID = nil
                return
            }
            selectedCategoryID = categoryForAngle(angle)
        }
        .overlay {
            if let selectedCategoryTotal {
                VStack(spacing: 2) {
                    Text("\(categoryPercentage(selectedCategoryTotal))%")
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                    Text(selectedCategoryTotal.category)
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private var categoryBarChart: some View {
        Chart(categoryTotals) { item in
            BarMark(
                x: .value("Category", item.category),
                y: .value("Tracked duration", item.seconds)
            )
            .foregroundStyle(TrackerPalette.categoryColor(item.category).gradient)
        }
        .chartLegend(.hidden)
        .chartYAxis { TrackerCalendar.durationAxis() }
    }

    private func selectedCategoryDetails(_ item: CategoryTotal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TrackerCalendar.formatDuration(item.seconds))
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(categoryPercentage(item))% of logged time")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
            Text("\(categoryPeriodPercentage(item))% of time in period")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func categoryPercentage(_ item: CategoryTotal) -> String {
        guard totalSeconds > 0 else { return "0.0" }
        return String(format: "%.1f", item.seconds / totalSeconds * 100)
    }

    private func categoryPeriodPercentage(_ item: CategoryTotal) -> String {
        guard periodSeconds > 0 else { return "0.0" }
        return String(format: "%.1f", item.seconds / periodSeconds * 100)
    }

    private func categoryForAngle(_ angle: Double) -> String? {
        let total = categoryTotals.reduce(0.0) { $0 + $1.seconds }
        guard total > 0 else { return nil }
        let selectedSeconds = min(max(angle, 0), total)
        var accumulatedSeconds = 0.0
        for item in categoryTotals {
            accumulatedSeconds += item.seconds
            if selectedSeconds < accumulatedSeconds {
                return item.category
            }
        }
        return categoryTotals.last?.category
    }

    private func toggleCategorySelection(_ item: CategoryTotal) {
        if selectedCategoryID == item.category {
            selectedCategoryID = nil
            selectedAngle = nil
            return
        }
        selectedCategoryID = item.category
        let secondsBeforeSelection = categoryTotals
            .prefix { $0.category != item.category }
            .reduce(0.0) { $0 + $1.seconds }
        let total = categoryTotals.reduce(0.0) { $0 + $1.seconds }
        guard total > 0 else { return }
        selectedAngle = secondsBeforeSelection + item.seconds / 2
    }

    private func toggleDailyChartSelection(on date: Date) {
        guard let day = dailyTotals.first(where: {
            TrackerCalendar.calendar.isDate($0.day.start, inSameDayAs: date)
        }) else { return }
        selectedDailyChartDate = selectedDailyChartDate.map {
            TrackerCalendar.calendar.isDate($0, inSameDayAs: day.day.start)
        } == true ? nil : day.day.start
    }

    private func metricRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func timelineItems(for day: DateInterval) -> [TimelineItem] {
        allSessions
            .flatMap { session in
                TrackerCalendar.intervals(for: session, in: day, now: now)
                    .map { TimelineItem(session: session, interval: $0) }
            }
            .sorted { $0.interval.start < $1.interval.start }
    }

    private func timelineRow(_ item: TimelineItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if isSelectingTimelineSessions {
                Image(systemName: selectedTimelineSessionIDs.contains(item.session.id)
                    ? "checkmark.circle.fill"
                    : "circle")
                    .foregroundStyle(
                        selectedTimelineSessionIDs.contains(item.session.id)
                            ? TrackerTheme.accent
                            : Color.secondary
                    )
            }
            VStack(spacing: 3) {
                Text(TrackerCalendar.formatClock(item.interval.start))
                Text(TrackerCalendar.formatClock(item.interval.end))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.session.activity)
                    .font(.headline)
                Text(item.session.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(TrackerCalendar.formatDuration(item.interval.duration))
                .font(.caption.monospacedDigit())
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelectingTimelineSessions {
                if item.session.endedAt != nil {
                    toggleTimelineSessionSelection(item.session.id)
                }
            } else {
                activeSheet = .session(item.session)
            }
        }
        .onLongPressGesture {
            guard item.session.endedAt != nil, !isDeletingTimelineSessions else { return }
            isSelectingTimelineSessions = true
            selectedTimelineSessionIDs.insert(item.session.id)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tap to view details. Touch and hold to select for deletion.")
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                deleteTimelineSessionImmediately(item.session.id)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .disabled(
                isSelectingTimelineSessions ||
                    isDeletingTimelineSessions ||
                    item.session.endedAt == nil
            )
        }
    }

    private func toggleTimelineSessionSelection(_ sessionID: String) {
        if selectedTimelineSessionIDs.contains(sessionID) {
            selectedTimelineSessionIDs.remove(sessionID)
            if selectedTimelineSessionIDs.isEmpty {
                isSelectingTimelineSessions = false
            }
        } else {
            selectedTimelineSessionIDs.insert(sessionID)
        }
    }

    private func cancelTimelineSelection() {
        selectedTimelineSessionIDs.removeAll()
        timelineSessionsPendingDeletion.removeAll()
        isSelectingTimelineSessions = false
    }

    private func deletePendingTimelineSessions() {
        deleteTimelineSessions(timelineSessionsPendingDeletion)
    }

    private func deleteTimelineSessionImmediately(_ sessionID: String) {
        deleteTimelineSessions([sessionID])
    }

    private func deleteTimelineSessions(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty, !isDeletingTimelineSessions else { return }
        isDeletingTimelineSessions = true
        Task {
            if await store.deleteSessions(sessionIDs) {
                selectedTimelineSessionIDs.subtract(sessionIDs)
                timelineSessionsPendingDeletion.removeAll()
                if selectedTimelineSessionIDs.isEmpty {
                    isSelectingTimelineSessions = false
                }
            }
            isDeletingTimelineSessions = false
        }
    }

    private func updateClockWhileTimerRuns() async {
        guard let session = store.activeSession, !session.isPaused else { return }
        while !Task.isCancelled {
            now = Date()
            do {
                try await Task.sleep(nanoseconds: 60_000_000_000)
            } catch {
                return
            }
        }
    }
}

private struct ProductivityDashboardView: View {
    @ObservedObject var store: TimerStore
    @Binding var period: DashboardPeriod
    @Binding var customStart: Date
    @Binding var customEnd: Date
    @State private var now = Date()
    @State private var selectedClassification: ActivityClassification?

    private var selectedDays: [DateInterval] {
        let calendar = TrackerCalendar.calendar
        switch period {
        case .today:
            return TrackerCalendar.dayInterval(for: now).map { [$0] } ?? []
        case .yesterday:
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  let interval = TrackerCalendar.dayInterval(for: yesterday) else { return [] }
            return [interval]
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return TrackerCalendar.dateIntervals(from: start, through: now)
        case .custom:
            return TrackerCalendar.dateIntervals(
                from: min(customStart, customEnd),
                through: max(customStart, customEnd)
            )
        }
    }

    private var allSessions: [TrackedSession] {
        guard let activeSession = store.activeSession,
              !store.sessions.contains(where: { $0.id == activeSession.id }) else {
            return store.sessions
        }
        return store.sessions + [activeSession]
    }

    private var categoryTotals: [CategoryTotal] {
        let names = Set(store.categories + allSessions.map(\.category))
        return names.map { name in
            let seconds = selectedDays.reduce(0.0) { total, day in
                total + allSessions
                    .filter { $0.category == name }
                    .reduce(0.0) { $0 + TrackerCalendar.seconds(for: $1, in: day, now: now) }
            }
            return CategoryTotal(category: name, seconds: seconds)
        }
        .filter { $0.seconds > 0 }
        .sorted { $0.seconds > $1.seconds }
    }

    private var sleepIntervals: [DateInterval] {
        var intervals = store.sleepRecords.compactMap(TrackerCalendar.sleepEntry(from:)).map {
            DateInterval(start: $0.sleepStart, end: $0.wakeUp)
        }
        for session in allSessions where session.category.caseInsensitiveCompare("Sleep") == .orderedSame {
            let interval: DateInterval?
            if let endedAt = session.endedAt, endedAt > session.startedAt {
                interval = DateInterval(start: session.startedAt, end: endedAt)
            } else if session.endedAt == nil, now > session.startedAt {
                interval = DateInterval(start: session.startedAt, end: now)
            } else {
                interval = nil
            }
            guard let interval,
                  !intervals.contains(where: {
                      $0.start == interval.start && $0.end == interval.end
                  }) else { continue }
            intervals.append(interval)
        }
        return intervals
    }

    private var periodSeconds: TimeInterval {
        selectedDays.reduce(0) { total, day in
            total + max(0, min(day.end, now).timeIntervalSince(day.start))
        }
    }

    private var wakingTimeSeconds: TimeInterval {
        let clippedSleep = selectedDays.flatMap { day in
            sleepIntervals.compactMap { interval -> DateInterval? in
                let start = max(day.start, interval.start)
                let end = min(min(day.end, now), interval.end)
                guard end > start else { return nil }
                return DateInterval(start: start, end: end)
            }
        }
        return max(0, periodSeconds - TrackerCalendar.combinedDuration(of: clippedSleep))
    }

    private var classificationTotals: [ClassificationTotal] {
        ActivityClassification.allCases.map { classification in
            let categories = categoryTotals.filter {
                ActivityClassification.forCategory($0.category) == classification
            }
            return ClassificationTotal(
                classification: classification,
                seconds: categories.reduce(0) { $0 + $1.seconds },
                categories: categories
            )
        }
    }

    private var selectedClassificationTotal: ClassificationTotal? {
        classificationTotals.first { $0.classification == selectedClassification }
    }

    private var eligibleProductivityDays: [DateInterval] {
        selectedDays.filter { day in
            allSessions.contains { session in
                ActivityClassification.forCategory(session.category) != nil &&
                    TrackerCalendar.seconds(for: session, in: day, now: now) > 0
            }
        }
    }

    private var averageDailyClassificationTotals: [ClassificationTotal] {
        guard !eligibleProductivityDays.isEmpty else { return [] }
        return ActivityClassification.allCases.map { classification in
            let categories = categoryTotals.filter {
                ActivityClassification.forCategory($0.category) == classification
            }
            let seconds = eligibleProductivityDays.reduce(0.0) { total, day in
                total + allSessions
                    .filter { ActivityClassification.forCategory($0.category) == classification }
                    .reduce(0.0) {
                        $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
                    }
            }
            return ClassificationTotal(
                classification: classification,
                seconds: seconds / Double(eligibleProductivityDays.count),
                categories: categories
            )
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("Date range", selection: $period) {
                    ForEach(DashboardPeriod.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                if period == .custom {
                    DatePicker("From", selection: $customStart, displayedComponents: .date)
                    DatePicker("To", selection: $customEnd, displayedComponents: .date)
                }
            }

            Section("Productivity") {
                if classificationTotals.allSatisfy({ $0.seconds == 0 }) {
                    TrackerEmptyState(
                        title: "No productivity records",
                        symbol: "chart.bar",
                        description: "Your productivity breakdown will appear here when activities are recorded."
                    )
                } else {
                    VStack(spacing: 12) {
                        ForEach(classificationTotals) { total in
                            Button {
                                selectedClassification = selectedClassification == total.classification
                                    ? nil
                                    : total.classification
                            } label: {
                                HStack {
                                    Circle()
                                        .fill(TrackerPalette.classificationColor(total.classification))
                                        .frame(width: 8, height: 8)
                                    Text(total.classification.rawValue)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(total.seconds))
                                        .monospacedDigit()
                                    Text(wakingPercentage(total.seconds))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(TrackerPalette.classificationColor(total.classification))
                                        .frame(minWidth: 55, alignment: .trailing)
                                    if selectedClassification == total.classification {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(TrackerPalette.classificationColor(total.classification))
                                    }
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 8)
                                .background(
                                    selectedClassification == total.classification
                                        ? TrackerPalette.classificationColor(total.classification).opacity(0.13)
                                        : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }

                        productivityDistributionBar
                        HStack(spacing: 14) {
                            ForEach(ActivityClassification.allCases) { classification in
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(TrackerPalette.classificationColor(classification))
                                        .frame(width: 7, height: 7)
                                    Text(classification.rawValue)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let selectedClassificationTotal {
                        Divider()
                        Text(selectedClassificationTotal.classification.rawValue.uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TrackerPalette.classificationColor(selectedClassificationTotal.classification))
                        if selectedClassificationTotal.categories.isEmpty {
                            Text("No activities recorded in this period.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(selectedClassificationTotal.categories) { item in
                                HStack {
                                    Text(item.category)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.seconds))
                                        .monospacedDigit()
                                    Text("\(classificationCategoryPercentage(item.seconds, in: selectedClassificationTotal.seconds))%")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(minWidth: 44, alignment: .trailing)
                                }
                                .font(.subheadline)
                                .padding(.vertical, 3)
                            }
                        }
                        Button("Clear selection") {
                            selectedClassification = nil
                        }
                        .font(.caption)
                    }
                }
            }

            Section("AVERAGE DAILY PRODUCTIVITY") {
                if averageDailyClassificationTotals.isEmpty {
                    Text("No productivity records in this period.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(averageDailyClassificationTotals) { total in
                        metricRow(
                            "Average \(total.classification.rawValue.lowercased())",
                            value: TrackerCalendar.formatDuration(total.seconds)
                        )
                    }
                    Text("\(eligibleProductivityDays.count) \(eligibleProductivityDays.count == 1 ? "day" : "days") included")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .environment(\.calendar, TrackerCalendar.calendar)
        .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
        .task(id: store.activeSession?.isPaused) {
            await updateClockWhileTimerRuns()
        }
        .onChange(of: period) { _ in selectedClassification = nil }
        .onChange(of: customStart) { _ in selectedClassification = nil }
        .onChange(of: customEnd) { _ in selectedClassification = nil }
        .onChange(of: categoryTotals.map(\.category)) { categories in
            if let selectedClassification,
               !classificationTotals.contains(where: {
                   $0.classification == selectedClassification && !$0.categories.isEmpty
               }) {
                self.selectedClassification = nil
            } else if categories.isEmpty {
                selectedClassification = nil
            }
        }
    }

    private var productivityDistributionBar: some View {
        let visibleTotals = classificationTotals.filter { $0.seconds > 0 }
        let classifiedSeconds = visibleTotals.reduce(0.0) { $0 + $1.seconds }
        return GeometryReader { geometry in
            HStack(spacing: 2) {
                ForEach(visibleTotals) { total in
                    Capsule()
                        .fill(TrackerPalette.classificationColor(total.classification))
                        .frame(width: max(
                            3,
                            (geometry.size.width - CGFloat(max(0, visibleTotals.count - 1) * 2))
                                * CGFloat(total.seconds / classifiedSeconds)
                        ))
                }
            }
        }
        .frame(height: 10)
        .accessibilityLabel("Productivity distribution")
    }

    private func wakingPercentage(_ seconds: TimeInterval) -> String {
        guard wakingTimeSeconds > 0 else { return "—" }
        return String(format: "%.1f%%", seconds / wakingTimeSeconds * 100)
    }

    private func classificationCategoryPercentage(
        _ seconds: TimeInterval,
        in classificationSeconds: TimeInterval
    ) -> String {
        guard classificationSeconds > 0 else { return "0.0" }
        return String(format: "%.1f", seconds / classificationSeconds * 100)
    }

    private func metricRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func updateClockWhileTimerRuns() async {
        guard let session = store.activeSession, !session.isPaused else { return }
        while !Task.isCancelled {
            now = Date()
            do {
                try await Task.sleep(nanoseconds: 60_000_000_000)
            } catch {
                return
            }
        }
    }
}

private struct SleepBand: Identifiable {
    let title: String
    let count: Int
    let averageProductiveSeconds: TimeInterval?
    var id: String { title }
}

private enum AnalyticsDashboardPage: String, CaseIterable, Identifiable {
    case sleep = "Sleep"
    case productivity = "Productivity"

    var id: String { rawValue }
}

struct SleepTrackerView: View {
    @ObservedObject var store: TimerStore
    @Binding var period: DashboardPeriod
    @Binding var customStart: Date
    @Binding var customEnd: Date
    @State private var selectedPage = AnalyticsDashboardPage.sleep
    @State private var now = Date()
    @State private var selectedSleepDayID: String?
    @State private var isSelectingSleepSessions = false
    @State private var selectedSleepSessionIDs = Set<String>()
    @State private var pendingSleepDeletionIDs = Set<String>()
    @State private var isDeletingSleepSessions = false
    @State private var isSleepDeleteConfirmationPresented = false

    private var selectedDays: [DateInterval] {
        let calendar = TrackerCalendar.calendar
        switch period {
        case .today:
            return TrackerCalendar.dayInterval(for: now).map { [$0] } ?? []
        case .yesterday:
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  let interval = TrackerCalendar.dayInterval(for: yesterday) else { return [] }
            return [interval]
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return TrackerCalendar.dateIntervals(from: start, through: now)
        case .custom:
            return TrackerCalendar.dateIntervals(
                from: min(customStart, customEnd),
                through: max(customStart, customEnd)
            )
        }
    }

    private var allSessions: [TrackedSession] {
        guard let activeSession = store.activeSession,
              !store.sessions.contains(where: { $0.id == activeSession.id }) else {
            return store.sessions
        }
        return store.sessions + [activeSession]
    }

    private var activeSleepSession: TrackedSession? {
        allSessions.first {
            $0.category.caseInsensitiveCompare("Sleep") == .orderedSame && $0.endedAt == nil
        }
    }

    private var sleepEntries: [SleepEntry] {
        var entries = store.sleepRecords.compactMap(TrackerCalendar.sleepEntry(from:))
        for session in allSessions {
            guard let entry = TrackerCalendar.sleepEntry(from: session) else { continue }
            if entries.contains(where: {
                $0.id == entry.id ||
                    ($0.sleepStart == entry.sleepStart && $0.wakeUp == entry.wakeUp)
            }) {
                continue
            }
            entries.append(entry)
        }
        return entries
    }

    private var sleepDays: [SleepDay] {
        let entries = sleepEntries.filter { entry in
            selectedDays.contains { $0.contains(entry.wakeUp) }
        }
        let grouped = Dictionary(grouping: entries, by: \.wakeUpDateKey)
        return grouped.map { pair in
            let date = TrackerCalendar.date(from: pair.key) ?? pair.value[0].wakeUp
            return SleepDay(
                id: pair.key,
                date: date,
                entries: pair.value.sorted { $0.sleepStart < $1.sleepStart }
            )
        }
        .sorted { $0.date > $1.date }
    }

    private var comparisons: [SleepComparison] {
        sleepDays.map { day in
            SleepComparison(
                day: day,
                productiveSeconds: productiveActivitySeconds(on: day.date)
            )
        }
    }

    private var productiveComparisons: [SleepComparison] {
        comparisons.filter { $0.productiveSeconds > 0 }
    }

    private var selectedSleepDay: SleepDay? {
        sleepDays.first { $0.id == selectedSleepDayID }
    }

    private var routineSleepDay: SleepDay? {
        selectedSleepDay ?? sleepDays.first
    }

    private var eligibleSleepDayCount: Int {
        sleepDays.count
    }

    private var completedSleepEntries: [SleepEntry] {
        sleepDays.flatMap(\.entries)
    }

    private var averageSleepSeconds: TimeInterval? {
        let durations = completedSleepEntries.map(\.duration)
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +) / Double(durations.count)
    }

    private var longestSleepSeconds: TimeInterval? {
        guard eligibleSleepDayCount >= 2 else { return nil }
        return completedSleepEntries.map(\.duration).max()
    }

    private var shortestSleepSeconds: TimeInterval? {
        guard eligibleSleepDayCount >= 2 else { return nil }
        return completedSleepEntries.map(\.duration).min()
    }

    private var bands: [SleepBand] {
        let eligibleComparisons = productiveComparisons
        return [
            band("Less than 6 hours", matching: { $0.day.duration < 6 * 3600 }, from: eligibleComparisons),
            band("6–8 hours", matching: { $0.day.duration >= 6 * 3600 && $0.day.duration <= 8 * 3600 }, from: eligibleComparisons),
            band("More than 8 hours", matching: { $0.day.duration > 8 * 3600 }, from: eligibleComparisons)
        ]
    }

    var body: some View {
        NavigationStack {
            Group {
                if selectedPage == .sleep {
                    sleepForm
                } else {
                    ProductivityDashboardView(
                        store: store,
                        period: $period,
                        customStart: $customStart,
                        customEnd: $customEnd
                    )
                }
            }
            .navigationTitle(selectedPage.rawValue)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if selectedPage == .sleep && isSelectingSleepSessions {
                    SessionSelectionBar(
                        selectedCount: selectedSleepSessionIDs.count,
                        isDeleting: isDeletingSleepSessions
                    ) {
                        pendingSleepDeletionIDs = selectedSleepSessionIDs
                        isSleepDeleteConfirmationPresented = true
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingSleepSessions {
                        Button("Cancel", action: cancelSleepSessionSelection)
                            .disabled(isDeletingSleepSessions)
                    } else {
                        Picker("Analytics page", selection: $selectedPage) {
                            ForEach(AnalyticsDashboardPage.allCases) { page in
                                Text(page.rawValue).tag(page)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 210)
                    }
                }
            }
            .refreshable { await store.synchronize() }
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .task(id: store.activeSession?.id) {
                await updateClockWhileTimerRuns()
            }
            .alert("Delete sleep sessions?", isPresented: $isSleepDeleteConfirmationPresented) {
                Button("Delete", role: .destructive) {
                    deleteSleepSessions(pendingSleepDeletionIDs)
                }
                Button("Cancel", role: .cancel) {
                    pendingSleepDeletionIDs.removeAll()
                }
            } message: {
                Text("This permanently deletes \(pendingSleepDeletionIDs.count) \(pendingSleepDeletionIDs.count == 1 ? "sleep session" : "sleep sessions") from your Google Sheet.")
            }
            .onChange(of: selectedPage) { _ in
                cancelSleepSessionSelection()
            }
            .onChange(of: period) { _ in
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: customStart) { _ in
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: customEnd) { _ in
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: sleepDays.map(\.id)) { sleepDayIDs in
                if let selectedSleepDayID, !sleepDayIDs.contains(selectedSleepDayID) {
                    clearSleepSelection()
                }
            }
            .onDisappear {
                cancelSleepSessionSelection()
            }
        }
    }

    private var sleepForm: some View {
        Form {
                Section {
                    Picker("Date range", selection: $period) {
                        ForEach(DashboardPeriod.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    if period == .custom {
                        DatePicker("From", selection: $customStart, displayedComponents: .date)
                        DatePicker("To", selection: $customEnd, displayedComponents: .date)
                    }
                }

                Section("SLEEP OVERVIEW") {
                    metricRow(
                        "Average sleep",
                        value: averageSleepSeconds.map(TrackerCalendar.formatDuration) ?? "—"
                    )
                    metricRow(
                        "Longest sleep",
                        value: longestSleepSeconds.map(TrackerCalendar.formatDuration) ?? "—"
                    )
                    metricRow(
                        "Shortest sleep",
                        value: shortestSleepSeconds.map(TrackerCalendar.formatDuration) ?? "—"
                    )
                    metricRow("Logged sleep days", value: "\(eligibleSleepDayCount)")
                    if let activeSleepSession {
                        Label {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Sleep in progress")
                                .font(.subheadline.weight(.semibold))
                            Text("Started \(TrackerCalendar.formatTimestamp(activeSleepSession.startedAt))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        } icon: {
                        Image(systemName: "moon.zzz.fill")
                            .foregroundStyle(TrackerTheme.accent)
                        }
                        .padding(.top, 4)
                    }
                }

                Section("SLEEP HISTORY") {
                    if sleepDays.isEmpty {
                        TrackerEmptyState(
                        title: "No sleep records",
                        symbol: "bed.double",
                        description: "Your saved sleep history will appear here."
                        )
                    } else {
                        sleepHistoryChart
                        if let selectedSleepDay {
                        Divider()
                        metricRow("Date", value: TrackerCalendar.formatDay(selectedSleepDay.date))
                        metricRow("Sleep duration", value: TrackerCalendar.formatDuration(selectedSleepDay.duration))
                        metricRow("Sleep started", value: TrackerCalendar.formatClock(selectedSleepDay.sleepStart))
                        metricRow("Woke up", value: TrackerCalendar.formatClock(selectedSleepDay.wakeUp))
                        Button("Clear selection", action: clearSleepSelection)
                            .font(.caption)
                        }
                    }
                }

                Section("MORNING ROUTINE") {
                    if let routineSleepDay {
                        morningRoutineSection(for: routineSleepDay)
                    } else {
                        Text("Your saved sleep history will appear here.")
                        .foregroundStyle(.secondary)
                    }
                }

                Section("SLEEP VS. PRODUCTIVE TIME") {
                    if productiveComparisons.isEmpty {
                        TrackerEmptyState(
                        title: "No productive activity recorded",
                        symbol: "chart.bar.xaxis",
                        description: "Productive time will appear here when activities are recorded."
                        )
                    } else {
                        sleepProductivityChart
                        if let selectedSleepDay,
                           let comparison = productiveComparisons.first(where: { $0.day.id == selectedSleepDay.id }) {
                        Divider()
                        metricRow("Date", value: TrackerCalendar.formatDay(selectedSleepDay.date))
                        metricRow("Sleep", value: TrackerCalendar.formatDuration(selectedSleepDay.duration))
                        metricRow("Productive time", value: TrackerCalendar.formatDuration(comparison.productiveSeconds))
                        metricRow("Wake-up", value: TrackerCalendar.formatClock(selectedSleepDay.wakeUp))
                        metricRow(
                            "Morning routine",
                            value: TrackerCalendar.formatDuration(morningRoutine(for: selectedSleepDay).elapsedSeconds)
                        )
                        Button("Clear selection", action: clearSleepSelection)
                            .font(.caption)
                        } else {
                        Text("Tap a day to see its sleep, productive time, wake-up, and morning routine.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("PRODUCTIVE TIME BY SLEEP RANGE") {
                    let visibleBands = bands.filter { $0.count > 0 }
                    if visibleBands.isEmpty {
                        Text("No productive activity recorded in this period.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(visibleBands) { band in
                        VStack(alignment: .leading, spacing: 6) {
                            metricRow(band.title, value: band.averageProductiveSeconds.map {
                                TrackerCalendar.formatDuration($0)
                            } ?? "—")
                            Text("Average productive time · \(band.count) \(band.count == 1 ? "day" : "days")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                        }
                    }
                }

                Section("RECENT SLEEP RECORDS") {
                    if sleepDays.isEmpty {
                        Text("Your saved sleep history will appear here.")
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(sleepDays.prefix(14)) { day in
                            sleepRecordRow(day)
                        }
                    }
                }
        }
    }

    private func sleepRecordRow(_ day: SleepDay) -> some View {
        let sessionIDs = deletableSleepSessionIDs(for: day)
        let isSelectedForDeletion = !sessionIDs.isDisjoint(with: selectedSleepSessionIDs)
        return HStack {
            if isSelectingSleepSessions {
                Image(systemName: isSelectedForDeletion ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelectedForDeletion ? TrackerTheme.accent : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(TrackerCalendar.formatDay(day.date))
                    .font(.headline)
                Text("\(TrackerCalendar.formatClock(day.sleepStart)) – \(TrackerCalendar.formatClock(day.wakeUp))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(TrackerCalendar.formatDuration(day.duration))
                .font(.subheadline.monospacedDigit())
            if !isSelectingSleepSessions, selectedSleepDayID == day.id {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(TrackerTheme.accent)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelectingSleepSessions {
                toggleSleepSessionSelection(sessionIDs)
            } else {
                toggleSleepDaySelection(day)
            }
        }
        .onLongPressGesture {
            guard !sessionIDs.isEmpty, !isDeletingSleepSessions else { return }
            isSelectingSleepSessions = true
            selectedSleepSessionIDs.formUnion(sessionIDs)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tap to inspect. Touch and hold to select for deletion.")
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                deleteSleepSessions(sessionIDs)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .disabled(sessionIDs.isEmpty || isSelectingSleepSessions || isDeletingSleepSessions)
        }
    }

    private func deletableSleepSessionIDs(for day: SleepDay) -> Set<String> {
        let entryIDs = Set(day.entries.map(\.id))
        return Set(store.sessions.compactMap { session in
            guard entryIDs.contains(session.id), session.endedAt != nil else { return nil }
            return session.id
        })
    }

    private func toggleSleepSessionSelection(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty else { return }
        if sessionIDs.isSubset(of: selectedSleepSessionIDs) {
            selectedSleepSessionIDs.subtract(sessionIDs)
            if selectedSleepSessionIDs.isEmpty {
                isSelectingSleepSessions = false
            }
        } else {
            selectedSleepSessionIDs.formUnion(sessionIDs)
        }
    }

    private func cancelSleepSessionSelection() {
        selectedSleepSessionIDs.removeAll()
        pendingSleepDeletionIDs.removeAll()
        isSelectingSleepSessions = false
    }

    private func deleteSleepSessions(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty, !isDeletingSleepSessions else { return }
        isDeletingSleepSessions = true
        Task {
            if await store.deleteSessions(sessionIDs) {
                selectedSleepSessionIDs.subtract(sessionIDs)
                pendingSleepDeletionIDs.removeAll()
                clearSleepSelection()
                if selectedSleepSessionIDs.isEmpty {
                    isSelectingSleepSessions = false
                }
            }
            isDeletingSleepSessions = false
        }
    }

    @ViewBuilder
    private var sleepHistoryChart: some View {
        if #available(iOS 17.0, *) {
            Chart(sleepDays) { day in
                BarMark(
                    x: .value("Date", day.date, unit: .day),
                    y: .value("Sleep duration", day.duration)
                )
                .foregroundStyle(
                    selectedSleepDayID == nil || selectedSleepDayID == day.id
                        ? TrackerPalette.categoryColor("Sleep")
                        : TrackerPalette.categoryColor("Sleep").opacity(0.35)
                )
            }
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture().onEnded { value in
                                guard let plotFrame = proxy.plotFrame,
                                      let date = proxy.value(
                                        atX: value.location.x - geometry[plotFrame].minX,
                                        as: Date.self
                                      ) else { return }
                                toggleSleepDay(on: date)
                            }
                        )
                }
            }
            .frame(height: 200)
            .chartYAxis { TrackerCalendar.durationAxis() }
            .chartXAxisLabel("Wake-up date")
        } else {
            Chart(sleepDays) { day in
                BarMark(
                    x: .value("Date", day.date, unit: .day),
                    y: .value("Sleep duration", day.duration)
                )
                .foregroundStyle(TrackerPalette.categoryColor("Sleep").gradient)
            }
            .frame(height: 200)
            .chartYAxis { TrackerCalendar.durationAxis() }
            ForEach(sleepDays) { day in
                sleepDaySelectionButton(day)
            }
        }
    }

    @ViewBuilder
    private var sleepProductivityChart: some View {
        if #available(iOS 17.0, *) {
            Chart(productiveComparisons) { point in
                BarMark(
                    x: .value("Date", point.day.date, unit: .day),
                    y: .value("Duration", point.day.duration)
                )
                .position(by: .value("Measure", "Sleep"))
                .foregroundStyle(by: .value("Measure", "Sleep"))
                .opacity(selectedSleepDayID == nil || selectedSleepDayID == point.day.id ? 1 : 0.3)
                BarMark(
                    x: .value("Date", point.day.date, unit: .day),
                    y: .value("Duration", point.productiveSeconds)
                )
                .position(by: .value("Measure", "Productive"))
                .foregroundStyle(by: .value("Measure", "Productive"))
                .opacity(selectedSleepDayID == nil || selectedSleepDayID == point.day.id ? 1 : 0.3)
            }
            .chartForegroundStyleScale(
                domain: ["Sleep", "Productive"],
                range: [
                    TrackerPalette.categoryColor("Sleep"),
                    TrackerPalette.classificationColor(.productive)
                ]
            )
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture().onEnded { value in
                                guard let plotFrame = proxy.plotFrame,
                                      let date = proxy.value(
                                        atX: value.location.x - geometry[plotFrame].minX,
                                        as: Date.self
                                      ) else { return }
                                toggleSleepDay(on: date)
                            }
                        )
                }
            }
            .frame(height: 220)
            .chartYAxis { TrackerCalendar.durationAxis() }
            .chartXAxisLabel("Wake-up date")
        } else {
            Chart(productiveComparisons) { point in
                BarMark(
                    x: .value("Date", point.day.date, unit: .day),
                    y: .value("Sleep duration", point.day.duration)
                )
                .foregroundStyle(TrackerPalette.categoryColor("Sleep"))
                .opacity(selectedSleepDayID == nil || selectedSleepDayID == point.day.id ? 1 : 0.3)
                BarMark(
                    x: .value("Date", point.day.date, unit: .day),
                    y: .value("Productive duration", point.productiveSeconds)
                )
                .foregroundStyle(TrackerTheme.accent)
                .opacity(selectedSleepDayID == nil || selectedSleepDayID == point.day.id ? 1 : 0.3)
            }
            .frame(height: 220)
            .chartYAxis { TrackerCalendar.durationAxis() }
            ForEach(productiveComparisons) { point in
                sleepDaySelectionButton(point.day)
            }
        }
    }

    private func morningRoutineSection(for day: SleepDay) -> some View {
        let summary = morningRoutine(for: day)
        return Group {
            metricRow("Wake-up time", value: TrackerCalendar.formatClock(summary.wakeUp))
            if let firstProductiveAt = summary.firstProductiveAt {
                metricRow("First productive activity", value: TrackerCalendar.formatTimestamp(firstProductiveAt))
            } else {
                Text("Waiting for your first activity.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            metricRow("Morning routine duration", value: TrackerCalendar.formatDuration(summary.elapsedSeconds))

            if summary.categoryTotals.isEmpty {
                Text("No morning routine activities recorded.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(summary.categoryTotals) { category in
                    metricRow(category.category, value: TrackerCalendar.formatDuration(category.seconds))
                }
            }

            if summary.entertainmentSeconds > 0 {
                Divider()
                metricRow(
                    "Entertainment (separate)",
                    value: TrackerCalendar.formatDuration(summary.entertainmentSeconds)
                )
            }
        }
    }

    private func morningRoutine(for day: SleepDay) -> MorningRoutineSummary {
        let maximumEnd = day.wakeUp.addingTimeInterval(24 * 60 * 60)
        let windowEnd = min(now, maximumEnd)
        guard windowEnd > day.wakeUp else {
            return MorningRoutineSummary(
                wakeUp: day.wakeUp,
                firstProductiveAt: nil,
                elapsedSeconds: 0,
                categoryTotals: [],
                entertainmentSeconds: 0
            )
        }
        let availableWindow = DateInterval(start: day.wakeUp, end: windowEnd)
        let firstProductiveAt = allSessions
            .filter { ActivityClassification.forCategory($0.category) == .productive }
            .flatMap { TrackerCalendar.intervals(for: $0, intersecting: availableWindow, now: now) }
            .map(\.start)
            .min()
        let routineEnd = firstProductiveAt ?? windowEnd
        let routineWindow = DateInterval(start: day.wakeUp, end: routineEnd)
        var activitySeconds: [String: TimeInterval] = [:]
        var entertainmentSeconds: TimeInterval = 0
        if routineEnd > day.wakeUp {
            for session in allSessions {
                let category = session.category.trimmingCharacters(in: .whitespacesAndNewlines)
                guard category.caseInsensitiveCompare("Sleep") != .orderedSame else { continue }
                let seconds = TrackerCalendar.intervals(
                    for: session,
                    intersecting: routineWindow,
                    now: now
                ).reduce(0) { $0 + $1.duration }
                guard seconds > 0 else { continue }
                if ActivityClassification.forCategory(category) == .unproductive {
                    entertainmentSeconds += seconds
                } else {
                    activitySeconds[category, default: 0] += seconds
                }
            }
        }
        return MorningRoutineSummary(
            wakeUp: day.wakeUp,
            firstProductiveAt: firstProductiveAt,
            elapsedSeconds: routineEnd.timeIntervalSince(day.wakeUp),
            categoryTotals: activitySeconds.map {
                CategoryTotal(category: $0.key, seconds: $0.value)
            }.sorted { $0.seconds > $1.seconds },
            entertainmentSeconds: entertainmentSeconds
        )
    }

    private func productiveActivitySeconds(on date: Date) -> TimeInterval {
        guard let day = TrackerCalendar.dayInterval(for: date) else { return 0 }
        return allSessions
            .filter { ActivityClassification.forCategory($0.category) == .productive }
            .reduce(0) {
                $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
            }
    }

    private func band(
        _ title: String,
        matching predicate: (SleepComparison) -> Bool,
        from comparisons: [SleepComparison]
    ) -> SleepBand {
        let items = comparisons.filter(predicate)
        let average = items.isEmpty
            ? nil
            : items.reduce(0.0) { $0 + $1.productiveSeconds } / Double(items.count)
        return SleepBand(title: title, count: items.count, averageProductiveSeconds: average)
    }

    private func sleepDaySelectionButton(_ day: SleepDay) -> some View {
        Button {
            toggleSleepDaySelection(day)
        } label: {
            HStack {
                Text(TrackerCalendar.formatDay(day.date))
                Spacer()
                Text(TrackerCalendar.formatDuration(day.duration))
                    .monospacedDigit()
                if selectedSleepDayID == day.id {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(TrackerTheme.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleSleepDay(on date: Date) {
        guard let dayID = sleepDays.first(where: {
            TrackerCalendar.calendar.isDate($0.date, inSameDayAs: date)
        })?.id else { return }
        selectedSleepDayID = selectedSleepDayID == dayID ? nil : dayID
    }

    private func toggleSleepDaySelection(_ day: SleepDay) {
        selectedSleepDayID = selectedSleepDayID == day.id ? nil : day.id
    }

    private func clearSleepSelection() {
        selectedSleepDayID = nil
    }

    private func metricRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
        }
    }

    private func updateClockWhileTimerRuns() async {
        guard let session = store.activeSession, !session.isPaused else { return }
        while !Task.isCancelled {
            now = Date()
            do {
                try await Task.sleep(nanoseconds: 60_000_000_000)
            } catch {
                return
            }
        }
    }
}

struct TrackerSettingsView: View {
    @ObservedObject var store: TimerStore

    var body: some View {
        NavigationStack {
            Form {
                Section("Google Sheets sync") {
                    if store.isSignedIn {
                        Label(store.accountEmail ?? "Signed in with Google", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                        Text(store.syncMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Sync now") {
                            Task { await store.synchronize() }
                        }
                        Button("Sign out", role: .destructive) {
                            store.signOut()
                        }
                    } else {
                        Text("Sign in with the Google account that owns this tracker.")
                            .foregroundStyle(.secondary)
                        Button("Sign in with Google") {
                            store.signIn()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                Section {
                    Text("Timer actions sync to Google Sheets when saved. While Truth is open, the active duration refreshes about every minute; while it is closed, Apps Script refreshes the saved duration about every 10 minutes. Changes still waiting on your iPhone sync when you next open Truth.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .refreshable { await store.synchronize() }
        }
    }
}
