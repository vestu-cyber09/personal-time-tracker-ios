import Charts
import SwiftUI

private enum TrackerCalendar {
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
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func dayInterval(for date: Date) -> DateInterval? {
        calendar.dateInterval(of: .day, for: date)
    }

    static func intervals(for session: TrackedSession, in day: DateInterval, now: Date) -> [DateInterval] {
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
            let start = max(interval.start, day.start)
            let end = min(interval.end, day.end)
            guard end > start else { return nil }
            return DateInterval(start: start, end: end)
        }
    }

    static func seconds(for session: TrackedSession, in day: DateInterval, now: Date) -> TimeInterval {
        intervals(for: session, in: day, now: now)
            .reduce(0) { $0 + $1.duration }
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
        let totalMinutes = max(0, Int(seconds / 60))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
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

private struct TimelineItem: Identifiable {
    let session: TrackedSession
    let interval: DateInterval

    var id: String { "\(session.id)-\(interval.start.timeIntervalSince1970)" }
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
        session.estimatedDurationMinutes.map { TimeInterval($0 * 60) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.activity)
                            .font(.title2.weight(.bold))
                        Text("\(session.category) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened))")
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
                            title: "Total elapsed",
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
                            Text("\(difference >= 0 ? "+" : "−")\(TrackerCalendar.formatDuration(abs(difference)))")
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
        if seconds > 0 && seconds < 60 {
            return "\(Int(seconds.rounded()))s"
        }
        return TrackerCalendar.formatDuration(seconds)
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

private enum DashboardPeriod: String, CaseIterable, Identifiable {
    case today = "Today"
    case yesterday = "Yesterday"
    case week = "This week"
    case custom = "Custom"

    var id: String { rawValue }
}

struct TrackerDashboardView: View {
    @ObservedObject var store: TimerStore
    @State private var period: DashboardPeriod = .today
    @State private var customStart = Date()
    @State private var customEnd = Date()
    @State private var now = Date()
    @State private var selectedCategoryID: String?
    @State private var selectedAngle: Angle?
    @State private var selectedSession: TrackedSession?

    private var selectedDays: [DateInterval] {
        let calendar = TrackerCalendar.calendar
        let now = Date()
        switch period {
        case .today:
            return TrackerCalendar.dayInterval(for: now).map { [$0] } ?? []
        case .yesterday:
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  let interval = TrackerCalendar.dayInterval(for: yesterday) else { return [] }
            return [interval]
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            guard let lastDay = calendar.date(byAdding: .day, value: -1, to: now) else { return [] }
            return TrackerCalendar.dateIntervals(from: start, through: lastDay)
        case .custom:
            return TrackerCalendar.dateIntervals(from: min(customStart, customEnd), through: max(customStart, customEnd))
        }
    }

    private var categoryTotals: [CategoryTotal] {
        let names = Set(store.categories + store.sessions.map(\.category))
        return names.map { name in
            let seconds = selectedDays.reduce(0.0) { total, day in
                total + store.sessions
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
            let seconds = store.sessions.reduce(0.0) {
                $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
            }
            return DayTotal(day: day, seconds: seconds)
        }
    }

    private var filteredSessions: [TrackedSession] {
        store.sessions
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

    private var selectedCategoryTotal: CategoryTotal? {
        categoryTotals.first { $0.category == selectedCategoryID }
    }

    private var todaySeconds: TimeInterval {
        guard let day = TrackerCalendar.dayInterval(for: now) else { return 0 }
        return store.sessions.reduce(0) {
            $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
        }
    }

    private var weekSeconds: TimeInterval {
        let calendar = TrackerCalendar.calendar
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        guard let lastDay = calendar.date(byAdding: .day, value: -1, to: now) else { return 0 }
        return TrackerCalendar.dateIntervals(from: start, through: lastDay).reduce(0) { total, day in
            total + store.sessions.reduce(0) {
                $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
            }
        }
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
                    metricRow("Tracked today", value: TrackerCalendar.formatDuration(todaySeconds))
                    metricRow("Tracked this week", value: TrackerCalendar.formatDuration(weekSeconds))
                    metricRow("Sessions in range", value: "\(filteredSessions.count)")
                    metricRow("Time in range", value: TrackerCalendar.formatDuration(totalSeconds))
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
                                    Text(item.category)
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.seconds))
                                        .fontWeight(.semibold)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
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

                Section("Daily time") {
                    if totalSeconds == 0 {
                        TrackerEmptyState(title: "No tracked time", symbol: "chart.bar", description: "Choose another date range or track an activity.")
                    } else {
                        Chart(dailyTotals) { item in
                            BarMark(
                                x: .value("Day", item.day.start, unit: .day),
                                y: .value("Tracked minutes", item.seconds / 60)
                            )
                            .foregroundStyle(TrackerTheme.accent.gradient)
                        }
                        .frame(height: 210)
                        .chartYAxisLabel("Minutes")
                    }
                }

                Section("Daily activity timeline") {
                    if filteredSessions.isEmpty {
                        TrackerEmptyState(title: "No activity", symbol: "clock", description: "There are no sessions in this date range.")
                    } else {
                        ForEach(selectedDays.reversed(), id: \.start) { day in
                            let items = timelineItems(for: day)
                            if !items.isEmpty {
                                Text(TrackerCalendar.formatDay(day.start))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ForEach(items) { item in
                                    timelineRow(item)
                                }
                            }
                        }
                    }
                }

            }
            .navigationTitle("Time")
            .refreshable { await store.synchronize() }
            .task(id: store.activeSession?.isPaused) {
                await updateClockWhileTimerRuns()
            }
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .sheet(item: $selectedSession) { session in
                SessionSummarySheet(session: session)
                    .presentationDetents([.medium, .large])
            }
            .onChange(of: categoryTotals.map(\.category)) { categoryIDs in
                if let selectedCategoryID, !categoryIDs.contains(selectedCategoryID) {
                    self.selectedCategoryID = nil
                    selectedAngle = nil
                }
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
                y: .value("Tracked minutes", item.seconds / 60)
            )
            .foregroundStyle(TrackerTheme.accent.gradient)
        }
        .chartLegend(.hidden)
    }

    private func selectedCategoryDetails(_ item: CategoryTotal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TrackerCalendar.formatDuration(item.seconds))
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(categoryPercentage(item))% of total time")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
            Text("Selected category duration")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Clear selection") {
                selectedCategoryID = nil
                selectedAngle = nil
            }
            .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func categoryPercentage(_ item: CategoryTotal) -> Int {
        guard totalSeconds > 0 else { return 0 }
        return Int((item.seconds / totalSeconds * 100).rounded())
    }

    private func categoryForAngle(_ angle: Angle) -> String? {
        let total = categoryTotals.reduce(0.0) { $0 + $1.seconds }
        guard total > 0 else { return nil }
        let revolution = 2 * Double.pi
        let rawAngle = angle.radians.truncatingRemainder(dividingBy: revolution)
        let normalizedAngle = rawAngle >= 0 ? rawAngle : rawAngle + revolution
        let selectedSeconds = normalizedAngle / revolution * total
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
        selectedAngle = Angle(
            radians: (secondsBeforeSelection + item.seconds / 2) / total * 2 * Double.pi
        )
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
        store.sessions
            .flatMap { session in
                TrackerCalendar.intervals(for: session, in: day, now: now)
                    .map { TimelineItem(session: session, interval: $0) }
            }
            .sorted { $0.interval.start < $1.interval.start }
    }

    private func timelineRow(_ item: TimelineItem) -> some View {
        Button {
            selectedSession = item.session
        } label: {
            HStack(alignment: .top, spacing: 12) {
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
        }
        .buttonStyle(.plain)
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

private enum SleepPeriod: String, CaseIterable, Identifiable {
    case week = "This week"
    case month = "This month"

    var id: String { rawValue }
}

private struct SleepComparison: Identifiable {
    let record: CloudSleepRecord
    let productiveHours: Double
    var sleepHours: Double { record.durationMinutes / 60 }
    var id: String { record.wakeUpDate }
}

private struct SleepBand: Identifiable {
    let title: String
    let count: Int
    let averageProductiveHours: Double?
    var id: String { title }
}

struct SleepTrackerView: View {
    @ObservedObject var store: TimerStore
    @State private var period: SleepPeriod = .week
    @State private var now = Date()

    private var comparisons: [SleepComparison] {
        let calendar = TrackerCalendar.calendar
        let start: Date
        if period == .month {
            let components = calendar.dateComponents([.year, .month], from: now)
            start = calendar.date(from: components) ?? now
        } else {
            start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        }
        let end = calendar.startOfDay(for: now)
        let startKey = TrackerCalendar.dateKey(start)
        let endKey = TrackerCalendar.dateKey(end)
        return store.sleepRecords
            .filter { $0.wakeUpDate >= startKey && $0.wakeUpDate <= endKey }
            .map { record in
                let productiveSeconds = store.sessions
                    .filter { store.productiveCategories.contains($0.category) }
                    .reduce(0.0) { total, session in
                        guard let date = TrackerCalendar.date(from: record.wakeUpDate),
                              let day = TrackerCalendar.dayInterval(for: date) else { return total }
                        return total + TrackerCalendar.seconds(for: session, in: day, now: now)
                    }
                return SleepComparison(record: record, productiveHours: productiveSeconds / 3600)
            }
            .sorted { $0.record.wakeUpDate < $1.record.wakeUpDate }
    }

    private var bands: [SleepBand] {
        [
            band("Less than 6 hours", matching: { $0.sleepHours < 6 }),
            band("6–8 hours", matching: { $0.sleepHours >= 6 && $0.sleepHours <= 8 }),
            band("More than 8 hours", matching: { $0.sleepHours > 8 })
        ]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Comparison period", selection: $period) {
                        ForEach(SleepPeriod.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Sleep & productivity") {
                    metricRow("Average sleep", value: averageDuration(\.sleepHours))
                    metricRow("Average productive time", value: averageDuration(\.productiveHours))
                    Text("\(comparisons.count) logged \(comparisons.count == 1 ? "day" : "days")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Sleep vs. productive time") {
                    if comparisons.isEmpty {
                        TrackerEmptyState(title: "No sleep records", symbol: "bed.double", description: "Saved sleep history will appear here when available.")
                    } else {
                        Chart(comparisons) { point in
                            PointMark(
                                x: .value("Sleep hours", point.sleepHours),
                                y: .value("Productive hours", point.productiveHours)
                            )
                            .foregroundStyle(TrackerTheme.accent)
                        }
                        .frame(height: 220)
                        .chartXAxisLabel("Sleep hours")
                        .chartYAxisLabel("Productive hours")
                    }
                }

                Section("Productive time by sleep range") {
                    let visibleBands = bands.filter { $0.count > 0 }
                    if visibleBands.isEmpty {
                        Text("No sleep records in this period.")
                            .foregroundStyle(.secondary)
                    } else {
                        Chart(visibleBands) { band in
                            if let average = band.averageProductiveHours {
                                BarMark(
                                    x: .value("Sleep range", band.title),
                                    y: .value("Average productive hours", average)
                                )
                                .foregroundStyle(TrackerTheme.accent.gradient)
                            }
                        }
                        .frame(height: 210)
                        ForEach(visibleBands) { band in
                            metricRow(
                                band.title,
                                value: band.averageProductiveHours.map {
                                    "\(TrackerCalendar.formatDuration($0 * 3600)) · \(band.count) \(band.count == 1 ? "day" : "days")"
                                } ?? "—"
                            )
                        }
                    }
                }

                Section("Recent sleep records") {
                    if store.sleepRecords.isEmpty {
                        Text("Saved sleep records will appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.sleepRecords.prefix(14)) { record in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(TrackerCalendar.date(from: record.wakeUpDate)?.formatted(date: .abbreviated, time: .omitted) ?? record.wakeUpDate)
                                        .font(.headline)
                                    Text("\(record.sleepStartTime) – \(record.wakeUpTime)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(TrackerCalendar.formatDuration(record.durationMinutes * 60))
                                    .font(.subheadline.monospacedDigit())
                            }
                        }
                    }
                }
            }
            .navigationTitle("Sleep")
            .refreshable { await store.synchronize() }
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .task(id: store.activeSession?.isPaused) {
                await updateClockWhileTimerRuns()
            }
        }
    }

    private func band(_ title: String, matching predicate: (SleepComparison) -> Bool) -> SleepBand {
        let items = comparisons.filter(predicate)
        let average = items.isEmpty
            ? nil
            : items.reduce(0.0) { $0 + $1.productiveHours } / Double(items.count)
        return SleepBand(title: title, count: items.count, averageProductiveHours: average)
    }

    private func averageDuration(_ keyPath: KeyPath<SleepComparison, Double>) -> String {
        guard !comparisons.isEmpty else { return "—" }
        let average = comparisons.reduce(0.0) { $0 + $1[keyPath: keyPath] } / Double(comparisons.count)
        return TrackerCalendar.formatDuration(average * 3600)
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
                    Text("Your timer sessions are stored in Google Sheets, and the dashboard is built from that data. Changes sync when you use the app and when it refreshes.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .refreshable { await store.synchronize() }
        }
    }
}
