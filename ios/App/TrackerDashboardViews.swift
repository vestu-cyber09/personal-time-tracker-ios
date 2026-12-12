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
            return color(hex: 0x22C55E)
        case .unproductive:
            return color(hex: 0xF28C28)
        case .personal:
            return color(hex: 0x929296)
        }
    }

    static var untrackedColor: Color { color(hex: 0x4B5563) }
}

struct SwipeToDeleteRow<Content: View>: View {
    private enum DragAxis {
        case horizontal
        case vertical
    }

    private let actionWidth: CGFloat = 84
    let id: String
    @Binding var openRowID: String?
    let isEnabled: Bool
    let deleteColor: Color
    let onDelete: () -> Void
    let content: Content

    @State private var dragAxis: DragAxis?
    @State private var dragStartOffset: CGFloat = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isDraggingHorizontally = false

    init(
        id: String,
        openRowID: Binding<String?>,
        isEnabled: Bool = true,
        deleteColor: Color = .red,
        onDelete: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self._openRowID = openRowID
        self.isEnabled = isEnabled
        self.deleteColor = deleteColor
        self.onDelete = onDelete
        self.content = content()
    }

    private var isOpen: Bool {
        openRowID == id
    }

    private var displayedOffset: CGFloat {
        isDraggingHorizontally ? dragOffset : (isOpen ? -actionWidth : 0)
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteButton

            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .offset(x: displayedOffset)
                .contentShape(Rectangle())
                .simultaneousGesture(dragGesture)
        }
        .clipped()
        .animation(.easeOut(duration: 0.18), value: openRowID)
        .simultaneousGesture(
            TapGesture().onEnded {
                if openRowID != nil {
                    openRowID = nil
                }
            }
        )
        .onChange(of: isEnabled) { enabled in
            if !enabled && isOpen {
                openRowID = nil
            }
        }
    }

    private var deleteButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) {
                openRowID = nil
            }
            onDelete()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "trash")
                    .font(.body.weight(.semibold))
                Text("Delete")
                    .font(.caption)
            }
            .foregroundStyle(.white)
            .frame(width: actionWidth)
            .frame(maxHeight: .infinity)
            .background(deleteColor)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel("Delete")
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard isEnabled else { return }
                let horizontal = abs(value.translation.width)
                let vertical = abs(value.translation.height)

                if dragAxis == nil {
                    guard max(horizontal, vertical) >= 8 else { return }
                    if horizontal > vertical * 1.15 {
                        dragAxis = .horizontal
                        dragStartOffset = isOpen ? -actionWidth : 0
                        dragOffset = dragStartOffset
                        isDraggingHorizontally = true
                    } else if vertical > horizontal * 1.15 {
                        dragAxis = .vertical
                    } else {
                        return
                    }
                }

                guard dragAxis == .horizontal else { return }
                dragOffset = min(0, max(-actionWidth, dragStartOffset + value.translation.width))
            }
            .onEnded { _ in
                guard dragAxis == .horizontal else {
                    dragAxis = nil
                    isDraggingHorizontally = false
                    return
                }
                let shouldOpen = dragOffset <= -actionWidth * 0.45
                withAnimation(.easeOut(duration: 0.18)) {
                    openRowID = shouldOpen ? id : nil
                    isDraggingHorizontally = false
                }
                dragAxis = nil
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

    static func formatDateTimeRange(on date: Date, start: Date, end: Date?) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy"
        let endingTime = end.map(formatClock) ?? "In progress"
        return "\(formatter.string(from: date)) · \(formatClock(start)) – \(endingTime)"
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
        guard let interval = SleepIntervalResolver.validInterval(start: sleepStart, end: wakeUp) else {
            return nil
        }
        return SleepEntry(
            id: record.sessionId ?? "\(record.wakeUpDate)-\(record.sleepStartTime)-\(record.wakeUpTime)",
            sleepStart: interval.start,
            wakeUp: interval.end
        )
    }

    fileprivate static func sleepEntry(from session: TrackedSession) -> SleepEntry? {
        guard session.category.caseInsensitiveCompare("Sleep") == .orderedSame,
              let interval = SleepIntervalResolver.validInterval(
                  start: session.startedAt,
                  end: session.endedAt
              ) else {
            return nil
        }
        return SleepEntry(
            id: session.id,
            sleepStart: interval.start,
            wakeUp: interval.end
        )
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

private struct DonutSlice: Identifiable {
    let id: String
    let name: String
    let seconds: TimeInterval
    let color: Color
}

private struct DonutDistributionChart: View {
    let slices: [DonutSlice]
    @Binding var selectedID: String?
    let percentageBase: TimeInterval
    @State private var selectedAngle: Double?

    private var visibleSlices: [DonutSlice] {
        slices.filter { $0.seconds > 0 }
    }

    private var selectedSlice: DonutSlice? {
        slices.first { $0.id == selectedID }
    }

    var body: some View {
        Group {
            if #available(iOS 17.0, *) {
                donutChart
            } else {
                fallbackChart
            }
        }
        .onChange(of: selectedID) { id in
            selectedAngle = angle(for: id)
        }
        .onChange(of: slices.map { "\($0.id):\($0.seconds)" }) { _ in
            selectedAngle = angle(for: selectedID)
        }
    }

    @available(iOS 17.0, *)
    private var donutChart: some View {
        Chart(visibleSlices) { item in
            SectorMark(
                angle: .value("Tracked time", item.seconds),
                innerRadius: .ratio(selectedID == nil ? 0.62 : 0.7),
                angularInset: 2
            )
            .foregroundStyle(by: .value("Category", item.name))
            .opacity(selectedID == nil || selectedID == item.id ? 1 : 0.28)
        }
        .chartLegend(.hidden)
        .chartForegroundStyleScale(
            domain: visibleSlices.map(\.name),
            range: visibleSlices.map(\.color)
        )
        .chartAngleSelection(value: $selectedAngle)
        .onChange(of: selectedAngle) { angle in
            guard let angle else {
                selectedID = nil
                return
            }
            selectedID = id(for: angle)
        }
        .overlay {
            if let selectedSlice, percentageBase > 0 {
                VStack(spacing: 2) {
                    Text(percentage(selectedSlice.seconds, of: percentageBase))
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                    Text(selectedSlice.name)
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private var fallbackChart: some View {
        Chart(visibleSlices) { item in
            BarMark(
                x: .value("Category", item.name),
                y: .value("Duration", item.seconds)
            )
            .foregroundStyle(item.color.gradient)
        }
        .chartLegend(.hidden)
        .chartYAxis { TrackerCalendar.durationAxis() }
    }

    private func id(for angle: Double) -> String? {
        let total = visibleSlices.reduce(0.0) { $0 + $1.seconds }
        guard total > 0 else { return nil }
        let selectedSeconds = min(max(angle, 0), total)
        var accumulatedSeconds = 0.0
        for item in visibleSlices {
            accumulatedSeconds += item.seconds
            if selectedSeconds < accumulatedSeconds {
                return item.id
            }
        }
        return visibleSlices.last?.id
    }

    private func angle(for id: String?) -> Double? {
        guard let id else { return nil }
        var accumulatedSeconds = 0.0
        for item in visibleSlices {
            if item.id == id {
                return accumulatedSeconds + item.seconds / 2
            }
            accumulatedSeconds += item.seconds
        }
        return nil
    }

    private func percentage(_ seconds: TimeInterval, of total: TimeInterval) -> String {
        String(format: "%.1f%%", seconds / total * 100)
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

private struct ClassificationTotal: Identifiable {
    let classification: ActivityClassification
    let seconds: TimeInterval
    let categories: [CategoryTotal]
    var id: String { classification.id }
}

private enum ProductivityTimeView: String, CaseIterable, Identifiable {
    case tracked = "Tracked Time"
    case total = "Total Time"

    var id: String { rawValue }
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
                        Text(TrackerCalendar.formatDateTimeRange(
                            on: session.startedAt,
                            start: session.startedAt,
                            end: session.endedAt
                        ))
                            .font(.caption)
                            .fontWeight(.regular)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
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
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(session.category)
                        .font(.headline)
                        .foregroundStyle(TrackerPalette.categoryColor(session.category))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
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

private struct SleepDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: SleepEntry
    let routine: MorningRoutineSummary

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(TrackerCalendar.formatDateTimeRange(
                        on: entry.wakeUp,
                        start: entry.sleepStart,
                        end: entry.wakeUp
                    ))
                    .font(.caption)
                    .fontWeight(.regular)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                    LazyVGrid(columns: columns, spacing: 12) {
                        SessionMetricCard(
                            title: "Sleep duration",
                            value: TrackerCalendar.formatDuration(entry.duration)
                        )
                        SessionMetricCard(
                            title: "Sleep started",
                            value: TrackerCalendar.formatTimestamp(entry.sleepStart)
                        )
                        SessionMetricCard(
                            title: "Sleep ended",
                            value: TrackerCalendar.formatTimestamp(entry.wakeUp)
                        )
                        SessionMetricCard(
                            title: "Morning routine start",
                            value: TrackerCalendar.formatTimestamp(routine.wakeUp)
                        )
                        SessionMetricCard(
                            title: "Morning routine end",
                            value: routine.firstActivityAt.map(TrackerCalendar.formatTimestamp)
                                ?? "Waiting for your first activity"
                        )
                        SessionMetricCard(
                            title: "Morning routine duration",
                            value: routine.duration.map(TrackerCalendar.formatDuration) ?? "—"
                        )
                    }
                }
                .padding()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Sleep")
                        .font(.headline)
                        .foregroundStyle(TrackerPalette.categoryColor("Sleep"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct DailyActivitySheet: View {
    @ObservedObject var store: TimerStore
    let sessions: [TrackedSession]
    let day: DateInterval
    let now: Date
    @State private var openSwipeRowID: String?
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
                            SwipeToDeleteRow(
                                id: item.id,
                                openRowID: $openSwipeRowID,
                                isEnabled: item.session.endedAt != nil &&
                                    !isSelectingSessions &&
                                    !isDeletingSessions,
                                onDelete: {
                                    deleteSessions([item.session.id])
                                }
                            ) {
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
                .lineLimit(2)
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
    @State private var selectedDailyChartDate: Date?
    @State private var activeSheet: DashboardSheet?
    @State private var openTimelineSwipeRowID: String?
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
                openTimelineSwipeRowID = nil
                selectedCategoryID = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: customStart) { _ in
                openTimelineSwipeRowID = nil
                selectedCategoryID = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: customEnd) { _ in
                openTimelineSwipeRowID = nil
                selectedCategoryID = nil
                selectedDailyChartDate = nil
                cancelTimelineSelection()
            }
            .onChange(of: categoryTotals.map(\.category)) { categoryIDs in
                if let selectedCategoryID, !categoryIDs.contains(selectedCategoryID) {
                    self.selectedCategoryID = nil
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
        if let selectedCategoryTotal {
            HStack(spacing: 16) {
                DonutDistributionChart(
                    slices: categoryDonutSlices,
                    selectedID: $selectedCategoryID,
                    percentageBase: totalSeconds
                )
                .frame(width: 142, height: 142)
                selectedCategoryDetails(selectedCategoryTotal)
            }
            .frame(maxWidth: .infinity, minHeight: 150)
        } else {
            DonutDistributionChart(
                slices: categoryDonutSlices,
                selectedID: $selectedCategoryID,
                percentageBase: totalSeconds
            )
            .frame(height: 220)
        }
    }

    private var categoryDonutSlices: [DonutSlice] {
        categoryTotals.map { item in
            DonutSlice(
                id: item.category,
                name: item.category,
                seconds: item.seconds,
                color: TrackerPalette.categoryColor(item.category)
            )
        }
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

    private func toggleCategorySelection(_ item: CategoryTotal) {
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedCategoryID = selectedCategoryID == item.category ? nil : item.category
        }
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
        SwipeToDeleteRow(
            id: item.id,
            openRowID: $openTimelineSwipeRowID,
            isEnabled: item.session.endedAt != nil &&
                !isSelectingTimelineSessions &&
                !isDeletingTimelineSessions,
            onDelete: {
                deleteTimelineSessionImmediately(item.session.id)
            }
        ) {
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
    @State private var selectedTimeView = ProductivityTimeView.tracked
    @State private var now = Date()
    @State private var selectedSliceID: String?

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

    private var sleepSeconds: TimeInterval {
        let clippedSleep = selectedDays.flatMap { day in
            sleepIntervals.compactMap { interval -> DateInterval? in
                let start = max(day.start, interval.start)
                let end = min(min(day.end, now), interval.end)
                guard end > start else { return nil }
                return DateInterval(start: start, end: end)
            }
        }
        return TrackerCalendar.combinedDuration(of: clippedSleep)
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

    private var trackedClassificationSeconds: TimeInterval {
        classificationTotals.reduce(0) { $0 + $1.seconds }
    }

    private var untrackedSeconds: TimeInterval {
        max(0, periodSeconds - trackedClassificationSeconds - sleepSeconds)
    }

    private var trackedDistributionSlices: [DonutSlice] {
        classificationTotals.map { total in
            DonutSlice(
                id: total.classification.id,
                name: total.classification.rawValue,
                seconds: total.seconds,
                color: TrackerPalette.classificationColor(total.classification)
            )
        }
    }

    private var totalTimeDistributionSlices: [DonutSlice] {
        trackedDistributionSlices + [
            DonutSlice(
                id: "Sleep",
                name: "Sleep",
                seconds: sleepSeconds,
                color: TrackerPalette.categoryColor("Sleep")
            ),
            DonutSlice(
                id: "Untracked",
                name: "Untracked",
                seconds: untrackedSeconds,
                color: TrackerPalette.untrackedColor
            )
        ]
    }

    private var distributionSlices: [DonutSlice] {
        selectedTimeView == .tracked ? trackedDistributionSlices : totalTimeDistributionSlices
    }

    private var distributionDenominator: TimeInterval {
        selectedTimeView == .tracked ? trackedClassificationSeconds : periodSeconds
    }

    private var selectedDistributionSlice: DonutSlice? {
        distributionSlices.first { $0.id == selectedSliceID }
    }

    private var selectedClassificationTotal: ClassificationTotal? {
        guard let selectedSliceID,
              let classification = ActivityClassification(rawValue: selectedSliceID) else {
            return nil
        }
        return classificationTotals.first { $0.classification == classification }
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
                Picker("Time view", selection: $selectedTimeView) {
                    ForEach(ProductivityTimeView.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                if distributionDenominator <= 0 {
                    TrackerEmptyState(
                        title: selectedTimeView == .tracked
                            ? "No productivity records"
                            : "No time in this period",
                        symbol: "chart.bar",
                        description: selectedTimeView == .tracked
                            ? "Your productivity breakdown will appear here when activities are recorded."
                            : "Choose a period with available calendar time to see its distribution."
                    )
                } else {
                    VStack(spacing: 12) {
                        if let selectedDistributionSlice {
                            HStack(spacing: 16) {
                                distributionChart
                                    .frame(width: 142, height: 142)
                                selectedDistributionDetails(selectedDistributionSlice)
                            }
                            .frame(maxWidth: .infinity, minHeight: 150)
                        } else {
                            distributionChart
                                .frame(height: 220)
                        }

                        ForEach(distributionSlices) { item in
                            distributionRow(item)
                        }
                    }

                    if let selectedClassificationTotal,
                       !selectedClassificationTotal.categories.isEmpty {
                        Divider()
                        Text("\(selectedClassificationTotal.classification.rawValue.uppercased()) ACTIVITIES")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TrackerPalette.classificationColor(selectedClassificationTotal.classification))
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
                        Button("Clear selection") {
                            selectedSliceID = nil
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
        .onAppear(perform: selectLargestDistributionSlice)
        .onChange(of: selectedTimeView) { _ in selectLargestDistributionSlice() }
        .onChange(of: distributionSignature) { _ in
            if let selectedSliceID,
               distributionSlices.contains(where: { $0.id == selectedSliceID && $0.seconds > 0 }) {
                return
            }
            selectLargestDistributionSlice()
        }
    }

    private var distributionSignature: [String] {
        distributionSlices.map { "\($0.id):\($0.seconds)" }
    }

    @ViewBuilder
    private var distributionChart: some View {
        DonutDistributionChart(
            slices: distributionSlices,
            selectedID: $selectedSliceID,
            percentageBase: distributionDenominator
        )
    }

    private func distributionRow(_ item: DonutSlice) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSliceID = selectedSliceID == item.id ? nil : item.id
            }
        } label: {
            HStack {
                Circle()
                    .fill(item.color)
                    .frame(width: 8, height: 8)
                Text(item.name)
                    .fontWeight(.medium)
                Spacer()
                Text(TrackerCalendar.formatDuration(item.seconds))
                    .monospacedDigit()
                    .foregroundStyle(item.color)
                Text(distributionPercentage(item.seconds, of: distributionDenominator))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.color)
                    .frame(minWidth: 55, alignment: .trailing)
                if selectedSliceID == item.id {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(item.color)
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(
                selectedSliceID == item.id ? item.color.opacity(0.13) : Color.clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(item.seconds <= 0)
    }

    private func selectedDistributionDetails(_ item: DonutSlice) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TrackerCalendar.formatDuration(item.seconds))
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(distributionPercentage(item.seconds, of: distributionDenominator)) of \(selectedTimeView == .tracked ? "tracked time" : "total time")")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(item.color)
            if selectedTimeView == .tracked {
                Text("\(distributionPercentage(item.seconds, of: periodSeconds)) of time in period")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func selectLargestDistributionSlice() {
        selectedSliceID = distributionSlices
            .filter { $0.seconds > 0 }
            .max(by: { $0.seconds < $1.seconds })?.id
    }

    private func distributionPercentage(_ seconds: TimeInterval, of total: TimeInterval) -> String {
        guard total > 0 else { return "—" }
        return String(format: "%.1f%%", seconds / total * 100)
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
    @State private var selectedSleepEntryID: String?
    @State private var activeSleepEntry: SleepEntry?
    @State private var openSleepSwipeRowID: String?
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

    private var sleepHistoryEntries: [SleepEntry] {
        sleepEntries.filter { entry in
            selectedDays.contains { $0.contains(entry.wakeUp) }
        }
        .sorted { $0.wakeUp > $1.wakeUp }
    }

    private var sleepDays: [SleepDay] {
        let grouped = Dictionary(grouping: sleepHistoryEntries, by: \.wakeUpDateKey)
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
            .sheet(item: $activeSleepEntry) { entry in
                SleepDetailSheet(entry: entry, routine: morningRoutine(for: entry))
                    .presentationDetents([.medium, .large])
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
                openSleepSwipeRowID = nil
                cancelSleepSessionSelection()
            }
            .onChange(of: period) { _ in
                openSleepSwipeRowID = nil
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: customStart) { _ in
                openSleepSwipeRowID = nil
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: customEnd) { _ in
                openSleepSwipeRowID = nil
                clearSleepSelection()
                cancelSleepSessionSelection()
            }
            .onChange(of: sleepDays.map(\.id)) { sleepDayIDs in
                if let selectedSleepDayID, !sleepDayIDs.contains(selectedSleepDayID) {
                    clearSleepSelection()
                }
            }
            .onChange(of: sleepHistoryEntries.map(\.id)) { entryIDs in
                if let selectedSleepEntryID, !entryIDs.contains(selectedSleepEntryID) {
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
                    if sleepHistoryEntries.isEmpty {
                        TrackerEmptyState(
                        title: "No sleep records",
                        symbol: "bed.double",
                        description: "Your saved sleep history will appear here."
                        )
                    } else {
                        sleepHistoryChart
                        if selectedSleepEntryID != nil {
                            Button("Clear selection", action: clearSleepSelection)
                                .font(.caption)
                        }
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
                        Button("Clear selection", action: clearSleepSelection)
                            .font(.caption)
                        } else {
                        Text("Tap a day to see its sleep, productive time, and wake-up.")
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
                    if sleepHistoryEntries.isEmpty {
                        Text("Your saved sleep history will appear here.")
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(sleepHistoryEntries.prefix(14)) { entry in
                            sleepRecordRow(entry)
                        }
                    }
                }
        }
    }

    private func sleepRecordRow(_ entry: SleepEntry) -> some View {
        let sessionIDs = deletableSleepSessionIDs(for: entry)
        let isSelectedForDeletion = !sessionIDs.isDisjoint(with: selectedSleepSessionIDs)
        return SwipeToDeleteRow(
            id: entry.id,
            openRowID: $openSleepSwipeRowID,
            isEnabled: !sessionIDs.isEmpty &&
                !isSelectingSleepSessions &&
                !isDeletingSleepSessions,
            onDelete: {
                deleteSleepSessions(sessionIDs)
            }
        ) {
            HStack {
                if isSelectingSleepSessions {
                    Image(systemName: isSelectedForDeletion ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelectedForDeletion ? TrackerTheme.accent : Color.secondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(TrackerCalendar.formatDay(entry.wakeUp))
                        .font(.headline)
                    Text("\(TrackerCalendar.formatClock(entry.sleepStart)) – \(TrackerCalendar.formatClock(entry.wakeUp))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(TrackerCalendar.formatDuration(entry.duration))
                    .font(.subheadline.monospacedDigit())
                if !isSelectingSleepSessions, selectedSleepEntryID == entry.id {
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
                    selectSleepEntry(entry)
                }
            }
            .onLongPressGesture {
                guard !sessionIDs.isEmpty, !isDeletingSleepSessions else { return }
                isSelectingSleepSessions = true
                selectedSleepSessionIDs.formUnion(sessionIDs)
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to inspect. Touch and hold to select for deletion.")
        }
    }

    private func deletableSleepSessionIDs(for entry: SleepEntry) -> Set<String> {
        return Set(store.sessions.compactMap { session in
            guard session.id == entry.id, session.endedAt != nil else { return nil }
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
            Chart(sleepHistoryEntries) { entry in
                BarMark(
                    x: .value("Wake-up", entry.wakeUp),
                    y: .value("Sleep duration", entry.duration),
                    width: .fixed(14)
                )
                .foregroundStyle(
                    selectedSleepEntryID == nil || selectedSleepEntryID == entry.id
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
                                selectSleepEntry(on: date)
                            }
                        )
                }
            }
            .frame(height: 200)
            .chartYAxis { TrackerCalendar.durationAxis() }
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartXAxisLabel("Wake-up date")
        } else {
            Chart(sleepHistoryEntries) { entry in
                BarMark(
                    x: .value("Wake-up", entry.wakeUp),
                    y: .value("Sleep duration", entry.duration),
                    width: .fixed(14)
                )
                .foregroundStyle(
                    selectedSleepEntryID == nil || selectedSleepEntryID == entry.id
                        ? TrackerPalette.categoryColor("Sleep")
                        : TrackerPalette.categoryColor("Sleep").opacity(0.35)
                )
            }
            .frame(height: 200)
            .chartYAxis { TrackerCalendar.durationAxis() }
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            ForEach(sleepHistoryEntries) { entry in
                sleepEntrySelectionButton(entry)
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

    private func morningRoutine(for entry: SleepEntry) -> MorningRoutineSummary {
        MorningRoutineResolver.resolve(after: entry.wakeUp, sessions: allSessions, now: Date())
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

    private func sleepEntrySelectionButton(_ entry: SleepEntry) -> some View {
        Button {
            selectSleepEntry(entry)
        } label: {
            HStack {
                Text(TrackerCalendar.formatDateTimeRange(
                    on: entry.wakeUp,
                    start: entry.sleepStart,
                    end: entry.wakeUp
                ))
                Spacer()
                Text(TrackerCalendar.formatDuration(entry.duration))
                    .monospacedDigit()
                if selectedSleepEntryID == entry.id {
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
        selectedSleepEntryID = nil
        activeSleepEntry = nil
    }

    private func toggleSleepDaySelection(_ day: SleepDay) {
        selectedSleepDayID = selectedSleepDayID == day.id ? nil : day.id
        selectedSleepEntryID = nil
        activeSleepEntry = nil
    }

    private func selectSleepEntry(on date: Date) {
        let entries = sleepHistoryEntries.filter {
            TrackerCalendar.calendar.isDate($0.wakeUp, inSameDayAs: date)
        }
        guard let entry = entries.min(by: {
            abs($0.wakeUp.timeIntervalSince(date)) < abs($1.wakeUp.timeIntervalSince(date))
        }) else { return }
        selectSleepEntry(entry)
    }

    private func selectSleepEntry(_ entry: SleepEntry) {
        guard sleepHistoryEntries.contains(where: { $0.id == entry.id }) else { return }
        selectedSleepDayID = entry.wakeUpDateKey
        selectedSleepEntryID = entry.id
        activeSleepEntry = entry
    }

    private func clearSleepSelection() {
        selectedSleepDayID = nil
        selectedSleepEntryID = nil
        activeSleepEntry = nil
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
