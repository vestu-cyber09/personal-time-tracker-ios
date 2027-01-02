import Charts
import SwiftUI

enum SessionContinuationGeometryID {
    static func timerRecent(sessionID: String) -> String {
        "session-continuation-timer-recent-\(sessionID)"
    }

    static func timeActivity(intervalID: String) -> String {
        "session-continuation-time-activity-\(intervalID)"
    }

    static func timeDaily(itemID: String) -> String {
        "session-continuation-time-daily-\(itemID)"
    }

    static func timeTimeline(itemID: String) -> String {
        "session-continuation-time-timeline-\(itemID)"
    }

    static func timeProductivity(sessionID: String) -> String {
        "session-continuation-time-productivity-\(sessionID)"
    }

}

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
            return color(hex: 0xE53935)
        case .personal:
            return color(hex: 0x2563EB)
        }
    }
}

struct CategoryOutlineBadge: View {
    let category: String
    let font: Font
    var scale: CGFloat = 0.8

    private var color: Color {
        TrackerPalette.categoryColor(category)
    }

    var body: some View {
        Text(category.uppercased())
            .font(font)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 0)
            .overlay {
                Capsule()
                    .stroke(color, lineWidth: 1)
            }
            .fixedSize()
            .scaleEffect(scale, anchor: .leading)
    }
}

struct SwipeToDeleteRow<Content: View>: View {
    let isEnabled: Bool
    let onDelete: () -> Void
    let onContinue: (() -> Void)?
    let continueLabel: String
    let continueSystemImage: String
    let deleteTint: Color
    let backgroundColor: Color
    let content: Content

    init(
        isEnabled: Bool = true,
        onDelete: @escaping () -> Void,
        onContinue: (() -> Void)? = nil,
        continueLabel: String = "Continue",
        continueSystemImage: String = "play.fill",
        deleteTint: Color = .green,
        backgroundColor: Color = TrackerTheme.cardSurface,
        @ViewBuilder content: () -> Content
    ) {
        self.isEnabled = isEnabled
        self.onDelete = onDelete
        self.onContinue = onContinue
        self.continueLabel = continueLabel
        self.continueSystemImage = continueSystemImage
        self.deleteTint = deleteTint
        self.backgroundColor = backgroundColor
        self.content = content()
    }

    @ViewBuilder
    var body: some View {
        if isEnabled {
            if let onContinue {
                deletableRow
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button(action: onContinue) {
                            Label(continueLabel, systemImage: continueSystemImage)
                        }
                        .tint(TrackerTheme.accent)
                    }
            } else {
                deletableRow
            }
        } else {
            rowContent
        }
    }

    private var deletableRow: some View {
        rowContent
            .listRowBackground(Color.clear)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 48, height: 48)
                        .accessibilityLabel("Delete")
                }
                .tint(deleteTint)
            }
    }

    private var rowContent: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                backgroundColor,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func trackerListSectionBackground(_ color: Color) -> some View {
        listRowBackground(color)
            .background(color)
    }

    func onTapOrLongPress(
        onTap: @escaping () -> Void,
        onLongPress: @escaping () -> Void
    ) -> some View {
        simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .exclusively(before: TapGesture())
                .onEnded { value in
                    switch value {
                    case .first(true):
                        onLongPress()
                    case .first(false):
                        break
                    case .second(_):
                        onTap()
                    }
                }
        )
    }
}

struct SessionDeletionUndoBar: View {
    @ObservedObject var store: TimerStore
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        if store.isDeletionStatusVisible {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(TrackerTheme.accent)
                    .accessibilityHidden(true)
                Text("\(store.undoableDeletionCount) deleted")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Button("Undo", action: store.undoPendingSessionDeletion)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TrackerTheme.accent)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .offset(y: dragOffset)
            .opacity(CGFloat(1) - min(CGFloat(1), dragOffset / CGFloat(80)))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 40 {
                            store.dismissDeletionStatus()
                        }
                        withAnimation(.easeOut(duration: 0.2)) {
                            dragOffset = 0
                        }
                    }
            )
        }
    }

}

struct SessionSelectionBar: View {
    let selectedCount: Int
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
            .disabled(selectedCount == 0)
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

    static func formatSleepRecordDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEEE, MMMM d, yyyy"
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

    static func formatActivityTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, h:mm a"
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

        if session.category.caseInsensitiveCompare("Sleep") == .orderedSame {
            let wakeUp = session.endedAt ?? (session.isPaused ? session.pausedAt : now)
            guard let wakeUp,
                  wakeUp >= window.start,
                  wakeUp < window.end else {
                return []
            }
            return sourceIntervals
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
                        .foregroundStyle(selectedSlice.color)
                    Text(selectedSlice.name)
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(selectedSlice.color)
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
        String(format: "%.2f%%", seconds / total * 100)
    }
}

private struct TrackerEmptyState: View {
    let title: String
    let symbol: String
    let description: String

    var body: some View {
        VStack(spacing: 8) {
            Label {
                Text(title)
            } icon: {
                if symbol == "no-tracked-time" {
                    Image("NoTrackedTimeIcon")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(TrackerTheme.accent)
                        .frame(width: 24, height: 24)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: symbol)
                }
            }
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

private struct CategoryTotal: Identifiable, Sendable {
    let category: String
    let seconds: TimeInterval
    var id: String { category }
}

private struct DayTotal: Identifiable, Sendable {
    let day: DateInterval
    let seconds: TimeInterval
    let dominantCategory: String?
    var id: Date { day.start }

    init(day: DateInterval, seconds: TimeInterval, dominantCategory: String? = nil) {
        self.day = day
        self.seconds = seconds
        self.dominantCategory = dominantCategory
    }
}

private struct HourCategoryTotal: Identifiable {
    let hour: Date
    let category: String
    let seconds: TimeInterval
    var id: String { "\(hour.timeIntervalSince1970)-\(category)" }
}

private struct CategoryBarItem: Identifiable {
    let category: String
    let seconds: TimeInterval
    let index: Int

    var id: String { category }
}

struct ChartInteractionOverlay: View {
    let proxy: ChartProxy
    let plotFrame: CGRect
    @Binding var zoom: ChartZoomState
    let domainStart: Double
    let domainEnd: Double
    let minimumSpan: Double
    let onDateTap: ((Date) -> Void)?
    let onNumericTap: ((Double) -> Void)?
    @State private var lastMagnification: CGFloat = 1
    @State private var panOriginOffset: Double?

    var body: some View {
        Rectangle()
            .fill(.clear)
            .contentShape(Rectangle())
            .simultaneousGesture(
                SpatialTapGesture().onEnded { value in
                    let plotX = value.location.x - plotFrame.minX
                    guard plotFrame.width > 0,
                          plotX >= 0,
                          plotX <= plotFrame.width else { return }
                    if let onDateTap,
                       let date = proxy.value(atX: plotX, as: Date.self) {
                        onDateTap(date)
                    } else if let onNumericTap,
                              let index = proxy.value(atX: plotX, as: Double.self) {
                        onNumericTap(index)
                    }
                }
            )
            .simultaneousGesture(
                MagnificationGesture(minimumScaleDelta: 0.005)
                    .onChanged { magnification in
                        let factor = Double(magnification / lastMagnification)
                        zoom.magnify(
                            by: factor,
                            start: domainStart,
                            end: domainEnd,
                            minimumSpan: minimumSpan
                        )
                        lastMagnification = magnification
                    }
                    .onEnded { _ in
                        lastMagnification = 1
                    },
                including: .all
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        guard zoom.scale > 1.001,
                              abs(value.translation.width) > abs(value.translation.height),
                              plotFrame.width > 0 else { return }
                        if panOriginOffset == nil {
                            panOriginOffset = zoom.offset
                        }
                        zoom.pan(
                            by: Double(value.translation.width),
                            plotWidth: Double(plotFrame.width),
                            originOffset: panOriginOffset ?? zoom.offset,
                            start: domainStart,
                            end: domainEnd,
                            minimumSpan: minimumSpan
                        )
                    }
                    .onEnded { _ in
                        panOriginOffset = nil
                    }
            )
    }
}

struct ChartZoomResetButton: View {
    @Binding var zoom: ChartZoomState

    var body: some View {
        if zoom.isZoomed {
            HStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        zoom.reset()
                    }
                } label: {
                    Label("Reset view", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.semibold))
                }
                .accessibilityLabel("Reset chart zoom")
            }
        }
    }
}

private enum TimeChartResolution {
    case sixHours
    case oneHour
    case fifteenMinutes
    case oneMinute

    var bucketSeconds: TimeInterval {
        switch self {
        case .sixHours, .oneHour: return 60 * 60
        case .fifteenMinutes: return 15 * 60
        case .oneMinute: return 60
        }
    }

    var axisComponent: Calendar.Component {
        switch self {
        case .sixHours, .oneHour: return .hour
        case .fifteenMinutes, .oneMinute: return .minute
        }
    }

    func axisCount(for visibleSpan: TimeInterval) -> Int {
        switch self {
        case .sixHours: return 6
        case .oneHour: return 1
        case .fifteenMinutes: return 15
        case .oneMinute: return visibleSpan > 5 * 60 ? 5 : 1
        }
    }

    static func forVisibleSpan(_ span: TimeInterval) -> Self {
        if span > 6 * 60 * 60 { return .sixHours }
        if span >= 60 * 60 { return .oneHour }
        if span >= 15 * 60 { return .fifteenMinutes }
        return .oneMinute
    }
}

extension View {
    func zoomableDateChart(
        zoom: Binding<ChartZoomState>,
        fullRange: DateInterval,
        minimumSpan: TimeInterval,
        onTap: ((Date) -> Void)? = nil
    ) -> some View {
        let start = fullRange.start.timeIntervalSinceReferenceDate
        let end = fullRange.end.timeIntervalSinceReferenceDate
        let visible = zoom.wrappedValue.visibleDomain(
            start: start,
            end: end,
            minimumSpan: minimumSpan
        )
        let lowerBound = Date(timeIntervalSinceReferenceDate: visible.lowerBound)
        let upperBound = Date(timeIntervalSinceReferenceDate: visible.upperBound)
        return chartXScale(domain: lowerBound...upperBound)
        .chartOverlay { proxy in
            GeometryReader { geometry in
                ChartInteractionOverlay(
                    proxy: proxy,
                    plotFrame: chartPlotFrame(proxy: proxy, geometry: geometry),
                    zoom: zoom,
                    domainStart: start,
                    domainEnd: end,
                    minimumSpan: minimumSpan,
                    onDateTap: onTap,
                    onNumericTap: nil
                )
            }
        }
    }

    func zoomableNumericChart(
        zoom: Binding<ChartZoomState>,
        domain: ClosedRange<Double>,
        minimumSpan: Double,
        onTap: @escaping (Double) -> Void
    ) -> some View {
        let visible = zoom.wrappedValue.visibleDomain(
            start: domain.lowerBound,
            end: domain.upperBound,
            minimumSpan: minimumSpan
        )
        return chartXScale(domain: visible)
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    ChartInteractionOverlay(
                        proxy: proxy,
                        plotFrame: chartPlotFrame(proxy: proxy, geometry: geometry),
                        zoom: zoom,
                        domainStart: domain.lowerBound,
                        domainEnd: domain.upperBound,
                        minimumSpan: minimumSpan,
                        onDateTap: nil,
                        onNumericTap: onTap
                    )
                }
            }
    }
}

func chartPlotFrame(proxy: ChartProxy, geometry: GeometryProxy) -> CGRect {
    if #available(iOS 17.0, *) {
        guard let plotFrame = proxy.plotFrame else { return .zero }
        return geometry[plotFrame]
    }
    return geometry[proxy.plotAreaFrame]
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

    var wakeUp: Date { entries.map(\.wakeUp).max() ?? date }
    var duration: TimeInterval {
        TrackerCalendar.combinedDuration(of: entries.map {
            DateInterval(start: $0.sleepStart, end: $0.wakeUp)
        })
    }
}

private struct SleepDetail: Identifiable {
    let id: String
    let wakeUp: Date
    let duration: TimeInterval
    let routine: MorningRoutineSummary
}

private struct ClassificationTotal: Identifiable, Sendable {
    let classification: TrackedTimeClassification
    let seconds: TimeInterval
    let categories: [CategoryTotal]
    var id: String { classification.id }
}

private enum TrackedTimeClassification: String, CaseIterable, Identifiable, Hashable, Sendable {
    case productive = "Productive"
    case unproductive = "Unproductive"
    case personal = "Personal"
    case sleep = "Sleep"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .productive:
            return TrackerPalette.classificationColor(.productive)
        case .unproductive:
            return TrackerPalette.classificationColor(.unproductive)
        case .personal:
            return TrackerPalette.classificationColor(.personal)
        case .sleep:
            return TrackerPalette.categoryColor("Sleep")
        }
    }

    static func forCategory(_ category: String) -> Self {
        if category.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare("Sleep") == .orderedSame {
            return .sleep
        }
        switch ActivityClassification.forCategory(category) {
        case .some(.productive):
            return .productive
        case .some(.unproductive):
            return .unproductive
        case .some(.personal), .none:
            return .personal
        }
    }
}

private enum ProductivityDashboardSheet: Identifiable {
    case average(
        classification: TrackedTimeClassification?,
        averageSeconds: TimeInterval,
        dayCount: Int,
        productivityPercentage: String,
        categoryAverages: [CategoryTotal]
    )

    var id: String {
        switch self {
        case .average(let classification, _, _, _, _):
            return "average-\(classification?.id ?? "untracked")"
        }
    }
}

private struct SleepCategoryDetailView: View {
    let entries: [SleepEntry]
    let selectedDays: [DateInterval]
    let trackedSeconds: TimeInterval

    private var visibleEntries: [SleepEntry] {
        entries
            .filter { entry in
                selectedDays.contains { $0.start <= entry.wakeUp && entry.wakeUp < $0.end }
            }
            .sorted { $0.wakeUp > $1.wakeUp }
    }

    private var dailyTotals: [DayTotal] {
        selectedDays.map { day in
            let intervals = visibleEntries
                .filter { day.start <= $0.wakeUp && $0.wakeUp < day.end }
                .map { DateInterval(start: $0.sleepStart, end: $0.wakeUp) }
            return DayTotal(
                day: day,
                seconds: TrackerCalendar.combinedDuration(of: intervals)
            )
        }
    }

    private var totalSeconds: TimeInterval {
        dailyTotals.reduce(0) { $0 + $1.seconds }
    }

    private var averageSleep: TimeInterval? {
        guard !visibleEntries.isEmpty else { return nil }
        return visibleEntries.reduce(0) { $0 + $1.duration } / Double(visibleEntries.count)
    }

    private var longestSleep: TimeInterval? {
        visibleEntries.map(\.duration).max()
    }

    private var shortestSleep: TimeInterval? {
        visibleEntries.map(\.duration).min()
    }

    private var percentageOfTrackedTime: String {
        guard trackedSeconds > 0 else { return "0.00%" }
        return String(format: "%.2f%%", totalSeconds / trackedSeconds * 100)
    }

    var body: some View {
        Form {
            Section {
                metricRow("Total sleep time", value: TrackerCalendar.formatDuration(totalSeconds))
                metricRow("Percentage of tracked time", value: percentageOfTrackedTime)
                metricRow("Sleep sessions", value: "\(visibleEntries.count)")
                metricRow("Logged sleep days", value: "\(Set(visibleEntries.map(\.wakeUpDateKey)).count)")
                metricRow(
                    "Average sleep",
                    value: averageSleep.map(TrackerCalendar.formatDuration) ?? "—"
                )
                metricRow(
                    "Longest sleep",
                    value: longestSleep.map(TrackerCalendar.formatDuration) ?? "—"
                )
                metricRow(
                    "Shortest sleep",
                    value: shortestSleep.map(TrackerCalendar.formatDuration) ?? "—"
                )
            } header: {
                TrackerSectionHeader(title: "Sleep summary")
            }

            Section {
                if totalSeconds == 0 {
                    TrackerEmptyState(
                        title: "No sleep",
                        symbol: "bed.double",
                        description: "There is no sleep activity in this date range."
                    )
                } else {
                    Chart(dailyTotals) { item in
                        BarMark(
                            x: .value("Date", item.day.start, unit: .day),
                            y: .value("Sleep duration", item.seconds)
                        )
                        .foregroundStyle(TrackerPalette.categoryColor("Sleep"))
                    }
                    .chartYScale(domain: 0...max(1, dailyTotals.map(\.seconds).max() ?? 0))
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: min(6, dailyTotals.count))) {
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    .chartYAxis { TrackerCalendar.durationAxis() }
                    .frame(height: 190)
                }
            } header: {
                TrackerSectionHeader(title: "Sleep activity timeline")
            }

            Section {
                if visibleEntries.isEmpty {
                    Text("There are no sleep sessions in this date range.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(ProgressiveRowItem.indexed(visibleEntries)) { row in
                        let entry = row.item
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(TrackerCalendar.formatSleepRecordDay(entry.wakeUp))
                                    .font(.headline)
                                Text("\(TrackerCalendar.formatClock(entry.sleepStart)) – \(TrackerCalendar.formatClock(entry.wakeUp))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Text(TrackerCalendar.formatDuration(entry.duration))
                                .font(.caption.monospacedDigit())
                        }
                        .padding(.vertical, 4)
                        .progressiveRowAppearance(index: row.index)
                    }
                }
            } header: {
                TrackerSectionHeader(title: "Sleep sessions")
            }
        }
        .navigationTitle("Sleep")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.calendar, TrackerCalendar.calendar)
        .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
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
}

private struct TimelineItem: Identifiable, Sendable {
    let session: TrackedSession
    let interval: DateInterval

    var id: String { "\(session.id)-\(interval.start.timeIntervalSince1970)" }
    var deletionKey: String {
        SessionIntervalDeletion(
            sessionID: session.id,
            start: interval.start,
            end: interval.end
        ).id
    }
}

private struct TimelineDaySection: Identifiable {
    let day: DateInterval
    let items: [TimelineItem]
    var id: Date { day.start }
}

private struct TimeBinActivity: Identifiable {
    let session: TrackedSession
    let start: Date
    let end: Date

    var id: String { "\(session.id)-\(start.timeIntervalSince1970)" }
    var duration: TimeInterval { end.timeIntervalSince(start) }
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
    @ScaledMetric(relativeTo: .subheadline) private var sessionTitleFontSize = 18
    @ObservedObject var store: TimerStore
    let session: TrackedSession
    var otherSessions: [TrackedSession] = []
    @State private var interruptionSession: TrackedSession?
    @State private var interruptionOverrides: [String: Int] = [:]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]
    private let metricCardBackground = TrackerTheme.metricCardSurface

    private var taskSessions: [TrackedSession] {
        var seenIDs = Set<String>()
        let taskSessions = ([session] + otherSessions)
            .filter { $0.taskIdentifier == session.taskIdentifier }
            .filter { seenIDs.insert($0.id).inserted }
            .map { taskSession in
                guard let override = interruptionOverrides[taskSession.id] else {
                    return taskSession
                }
                var updatedSession = taskSession
                updatedSession.interruptionOverrideSeconds = override
                let totalDuration = updatedSession.totalElapsed(
                    at: updatedSession.endedAt ?? Date()
                )
                let otherActivity = updatedSession.otherActivityDuringPauses(
                    at: updatedSession.endedAt ?? Date(),
                    excluding: otherSessions
                )
                let boundedOtherActivity = min(
                    otherActivity,
                    max(0, totalDuration - TimeInterval(override))
                )
                updatedSession.actualWorkOverrideSeconds = max(
                    0,
                    totalDuration - TimeInterval(override) - boundedOtherActivity
                )
                return updatedSession
            }
        return SessionDisplayOrder.prioritizing(session.id, among: taskSessions)
    }

    private var taskSessionNumbers: [String: Int] {
        SessionDisplayOrder.chronologicalNumbers(in: taskSessions)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(ProgressiveRowItem.indexed(taskSessions)) { row in
                            let index = row.index
                            let taskSession = row.item
                            VStack(spacing: 0) {
                                sessionCard(
                                    taskSession,
                                    at: context.date,
                                    sessionNumber: taskSessions.count > 1
                                        ? taskSessionNumbers[taskSession.id]
                                        : nil
                                )
                                if index < taskSessions.count - 1 {
                                    Divider()
                                }
                            }
                            .progressiveRowAppearance(index: row.index)
                        }

                        if SessionDisplayOrder.shouldDisplayTaskMetrics(
                            sessionCount: taskSessions.count
                        ) {
                            let totalMetrics = metrics(for: taskSessions, at: context.date)
                            let taskEstimateDifference = estimateDifference(
                                for: taskSessions,
                                at: context.date
                            )
                            VStack(alignment: .leading, spacing: 12) {
                                Divider()
                                Text("Total Task Metrics")
                                    .font(.headline)
                                LazyVGrid(columns: columns, spacing: 10) {
                                    if let taskEstimatedWork {
                                        SessionMetricCard(
                                            title: "Total Estimated Work",
                                            value: summaryDuration(taskEstimatedWork),
                                            backgroundColor: metricCardBackground
                                        )
                                    }
                                    SessionMetricCard(
                                        title: "Actual work",
                                        value: summaryDuration(totalMetrics.actualWork),
                                        backgroundColor: metricCardBackground
                                    )
                                    SessionMetricCard(
                                        title: "Interruption",
                                        value: summaryDuration(totalMetrics.interruption),
                                        backgroundColor: metricCardBackground
                                    )
                                    SessionMetricCard(
                                        title: "Total duration",
                                        value: summaryDuration(totalMetrics.totalDuration),
                                        backgroundColor: metricCardBackground
                                    )
                                }
                                if let taskEstimateDifference {
                                    let differenceTitle = taskEstimateDifference > 0
                                        ? "Time over estimate"
                                        : taskEstimateDifference < 0
                                            ? "Time under estimate"
                                            : "On estimate"
                                    let differenceValue =
                                        "\(taskEstimateDifference >= 0 ? "+" : "−")" +
                                        summaryDuration(abs(taskEstimateDifference))
                                    HStack {
                                        Text(differenceTitle)
                                            .font(.headline)
                                        Spacer()
                                        Text(differenceValue)
                                            .font(.headline)
                                            .foregroundStyle(
                                                taskEstimateDifference > 0
                                                    ? .red
                                                    : TrackerTheme.accent
                                            )
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .sheet(item: $interruptionSession) { editingSession in
            InterruptionDurationEditor(
                store: store,
                session: editingSession
            ) { seconds in
                interruptionOverrides[editingSession.id] = seconds
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    private func sessionDateTime(_ session: TrackedSession) -> String {
        TrackerCalendar.formatDateTimeRange(
            on: session.startedAt,
            start: session.startedAt,
            end: session.endedAt ?? (session.isPaused ? session.pausedAt : nil)
        )
    }

    private func metrics(for sessions: [TrackedSession], at date: Date) -> SessionMetricValues {
        sessions.reduce(into: SessionMetricValues()) { result, session in
            let metricDate = session.endedAt ?? (session.isPaused ? session.pausedAt ?? date : date)
            result.actualWork += session.elapsed(at: metricDate)
            result.interruption += session.interruption(at: metricDate, excluding: otherSessions)
            result.totalDuration += session.totalElapsed(at: metricDate)
        }
    }

    private func sessionCard(
        _ session: TrackedSession,
        at date: Date,
        sessionNumber: Int?
    ) -> some View {
        let sessionMetrics = metrics(for: [session], at: date)
        let interruptionActivities = store.sessionsForDisplay
            .filter { $0.interruptionParentSessionID == session.id }
            .sorted { $0.startedAt < $1.startedAt }
        let estimateSeconds = session.estimatedDurationSeconds.map { TimeInterval($0) }
        let difference = estimateSeconds.map { sessionMetrics.actualWork - $0 }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(sessionNumber.map { "\($0)) \(session.activity)" } ?? session.activity)
                    .font(.system(size: sessionTitleFontSize, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                CategoryOutlineBadge(
                    category: session.category,
                    font: .subheadline.weight(.semibold)
                )
                Spacer(minLength: 0)
            }
            if let details = session.details?.trimmingCharacters(in: .whitespacesAndNewlines),
               !details.isEmpty {
                Text(details)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            Text(sessionDateTime(session))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let parentID = session.interruptionParentSessionID,
               let parent = store.sessions.first(where: { $0.id == parentID }) {
                Text("During interruption of \(parent.activityListTitle)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                if let estimateSeconds {
                    SessionMetricCard(
                        title: "Estimated work",
                        value: summaryDuration(estimateSeconds),
                        backgroundColor: metricCardBackground
                    )
                }
                SessionMetricCard(
                    title: "Actual work",
                    value: summaryDuration(sessionMetrics.actualWork),
                    backgroundColor: metricCardBackground
                )
                if session.endedAt != nil && session.interruptionParentSessionID == nil {
                    Button {
                        interruptionSession = session
                    } label: {
                        SessionMetricCard(
                            title: "Interruption",
                            value: summaryDuration(sessionMetrics.interruption),
                            backgroundColor: metricCardBackground
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit interruption duration.")
                } else {
                    SessionMetricCard(
                        title: "Interruption",
                        value: summaryDuration(sessionMetrics.interruption),
                        backgroundColor: metricCardBackground
                    )
                }
                SessionMetricCard(
                    title: "Total duration",
                    value: summaryDuration(sessionMetrics.totalDuration),
                    backgroundColor: metricCardBackground
                )
            }
            if session.endedAt != nil && session.interruptionParentSessionID == nil {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Activities during interruption")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button {
                            interruptionSession = session
                        } label: {
                            Label("Add", systemImage: "plus")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.plain)
                    }
                    if interruptionActivities.isEmpty {
                        Text("Add the activities that made up this interruption.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(interruptionActivities) { activity in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(activity.activityListTitle)
                                        .font(.subheadline)
                                    Text(activity.category)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(TrackerCalendar.formatDuration(activity.duration))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(10)
                .background(
                    TrackerTheme.metricCardSurface,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
            }
            if let difference {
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
            }
        }
        .padding(12)
    }

    private struct InterruptionDurationEditor: View {
        @Environment(\.dismiss) private var dismiss
        @ObservedObject var store: TimerStore
        let session: TrackedSession
        let onSave: (Int) -> Void
        @State private var hours = 0
        @State private var minutes = 0
        @State private var seconds = 0
        @State private var activity = ""
        @State private var details = ""
        @State private var category = ActivityCategory.business.rawValue
        @State private var activityHours = 0
        @State private var activityMinutes = 0
        @State private var activitySeconds = 0

        private var maximumDurationSeconds: Int {
            max(0, Int(session.totalElapsed(at: session.endedAt ?? Date()).rounded(.down)))
        }

        private var selectedDurationSeconds: Int {
            hours * 3_600 + minutes * 60 + seconds
        }

        private var interruptionActivities: [TrackedSession] {
            store.sessionsForDisplay
                .filter { $0.interruptionParentSessionID == session.id }
                .sorted { $0.startedAt < $1.startedAt }
        }

        private var allocatedDurationSeconds: Int {
            store.sessions
                .filter { $0.interruptionParentSessionID == session.id }
                .reduce(0) {
                    $0 + Int($1.duration.rounded(.up))
                }
        }

        private var hasPendingActivityDeletion: Bool {
            store.sessions.contains {
                $0.interruptionParentSessionID == session.id &&
                    store.pendingSessionDeletionIDs.contains($0.id)
            }
        }

        private var selectedActivityDurationSeconds: Int {
            activityHours * 3_600 + activityMinutes * 60 + activitySeconds
        }

        private var isSleepCategory: Bool {
            category.caseInsensitiveCompare(ActivityCategory.sleep.rawValue) == .orderedSame
        }

        private var canAddActivity: Bool {
            (isSleepCategory ||
                !activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) &&
                !session.pausedIntervals(at: session.endedAt ?? Date()).isEmpty &&
                selectedActivityDurationSeconds > 0 &&
                allocatedDurationSeconds + selectedActivityDurationSeconds <=
                    selectedDurationSeconds
        }

        var body: some View {
            NavigationStack {
                Form {
                    Section("Total interruption") {
                        TimerView.DurationWheel(
                            hours: $hours,
                            minutes: $minutes,
                            seconds: $seconds,
                            maximumDurationSeconds: maximumDurationSeconds
                        )
                        .frame(height: 150)
                        .listRowInsets(EdgeInsets())
                        if allocatedDurationSeconds > selectedDurationSeconds {
                            Text("Remove or shorten activities before reducing the interruption.")
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }

                    Section("Activities during interruption") {
                        if hasPendingActivityDeletion {
                            Text("A removed activity is still syncing. Wait for it to finish before using that time again.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if session.pausedIntervals(at: session.endedAt ?? Date()).isEmpty {
                            Text("This session has no recorded pause intervals, so activities cannot be placed within its interruption.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if interruptionActivities.isEmpty {
                            Text("No activities added yet.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(interruptionActivities) { item in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.activityListTitle)
                                            .font(.headline)
                                        Text(item.category)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.duration))
                                        .font(.caption.monospacedDigit())
                                    Button(role: .destructive) {
                                        store.queueSessionDeletion([item.id])
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .accessibilityLabel("Remove \(item.activityListTitle)")
                                }
                            }
                        }
                    }

                    Section("Add activity") {
                        Picker("Category", selection: $category) {
                            ForEach(store.categories, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                        if isSleepCategory {
                            LabeledContent("Activity", value: ActivityCategory.sleepActivityTitle)
                        } else {
                            TextField("What did you do?", text: $activity)
                        }
                        TextField("Details (optional)", text: $details, axis: .vertical)
                            .lineLimit(2...4)
                        TimerView.DurationWheel(
                            hours: $activityHours,
                            minutes: $activityMinutes,
                            seconds: $activitySeconds,
                            maximumDurationSeconds: maximumDurationSeconds
                        )
                        .frame(height: 150)
                        .listRowInsets(EdgeInsets())
                        Button("Add activity") {
                            guard store.updateSessionInterruption(
                                session,
                                seconds: selectedDurationSeconds
                            ) else {
                                return
                            }
                            onSave(selectedDurationSeconds)
                            guard store.addInterruptionActivity(
                                to: session.id,
                                activity: isSleepCategory
                                    ? ActivityCategory.sleepActivityTitle
                                    : activity,
                                details: details,
                                category: category,
                                durationSeconds: selectedActivityDurationSeconds
                            ) != nil else {
                                return
                            }
                            activity = ""
                            details = ""
                            activityHours = 0
                            activityMinutes = 0
                            activitySeconds = 0
                        }
                        .disabled(!canAddActivity)
                    }
                }
                .navigationTitle("Interruption")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") {
                            guard allocatedDurationSeconds <= selectedDurationSeconds,
                                  store.updateSessionInterruption(
                                    session,
                                    seconds: selectedDurationSeconds
                                  ) else {
                                return
                            }
                            onSave(selectedDurationSeconds)
                            dismiss()
                        }
                        .fontWeight(.semibold)
                        .disabled(allocatedDurationSeconds > selectedDurationSeconds)
                    }
                }
            }
            .onAppear {
                let initialDuration = min(
                    maximumDurationSeconds,
                    Int(session.interruption(at: session.endedAt ?? Date()).rounded(.down))
                )
                hours = initialDuration / 3_600
                minutes = (initialDuration % 3_600) / 60
                seconds = initialDuration % 60
            }
        }
    }

    private func summaryDuration(_ seconds: TimeInterval) -> String {
        return TrackerCalendar.formatDuration(seconds)
    }

    private var taskEstimatedWork: TimeInterval? {
        let estimates = taskSessions.compactMap {
            $0.estimatedDurationSeconds.map { TimeInterval($0) }
        }
        guard !estimates.isEmpty else { return nil }
        return estimates.reduce(0, +)
    }

    private func estimateDifference(
        for sessions: [TrackedSession],
        at date: Date
    ) -> TimeInterval? {
        let estimatedSessions = sessions.compactMap { session -> (TrackedSession, TimeInterval)? in
            guard let estimate = session.estimatedDurationSeconds else { return nil }
            return (session, TimeInterval(estimate))
        }
        guard !estimatedSessions.isEmpty else { return nil }
        return estimatedSessions.reduce(0) { total, item in
            let (session, estimate) = item
            let metricDate = session.endedAt ??
                (session.isPaused ? session.pausedAt ?? date : date)
            return total + session.elapsed(at: metricDate) - estimate
        }
    }

}

private struct SessionMetricValues {
    var actualWork: TimeInterval = 0
    var interruption: TimeInterval = 0
    var totalDuration: TimeInterval = 0
}

private struct DailyTimeChartView: View {
    let totals: [DayTotal]
    let fullRange: DateInterval
    let chartHeight: CGFloat
    let barColor: Color?
    let onSelectDay: (Date) -> Void

    @State private var chartZoom = ChartZoomState()

    private var chartAxisDayStride: Int {
        let visible = chartZoom.visibleDomain(
            start: fullRange.start.timeIntervalSinceReferenceDate,
            end: fullRange.end.timeIntervalSinceReferenceDate,
            minimumSpan: 24 * 60 * 60
        )
        let visibleDays = (visible.upperBound - visible.lowerBound) / (24 * 60 * 60)
        return max(1, Int(ceil(visibleDays / 6)))
    }

    private var shortBarThreshold: TimeInterval {
        max(1, (totals.map(\.seconds).max() ?? 0) * 0.02)
    }

    var body: some View {
        VStack(spacing: 8) {
            Chart(totals) { item in
                let color = barColor
                    ?? item.dominantCategory.map(TrackerPalette.categoryColor)
                    ?? TrackerTheme.accent
                BarMark(
                    x: .value("Day", item.day.start, unit: .day),
                    y: .value("Tracked duration", item.seconds)
                )
                .foregroundStyle(color)
                if item.seconds < shortBarThreshold {
                    PointMark(
                        x: .value("Day", item.day.start, unit: .day),
                        y: .value("Tracked duration", item.seconds)
                    )
                    .symbolSize(20)
                    .foregroundStyle(color)
                }
            }
            .zoomableDateChart(
                zoom: $chartZoom,
                fullRange: fullRange,
                minimumSpan: 24 * 60 * 60,
                onTap: onSelectDay
            )
            .frame(height: chartHeight)
            .chartYAxis { TrackerCalendar.durationAxis() }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: chartAxisDayStride)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .padding(.vertical, 8)

            ChartZoomResetButton(zoom: $chartZoom)
        }
    }
}

private struct DailyTimeChartDetailView: View {
    @ObservedObject var store: TimerStore
    let totals: [DayTotal]
    let fullRange: DateInterval
    let sessions: [TrackedSession]
    let now: Date
    let continuationNamespace: Namespace.ID
    let title: String
    let summaryLabel: String

    @State private var selectedDay: DayTotal?
    @State private var isDailyDetailPresented = false

    private var totalSeconds: TimeInterval {
        totals.reduce(0) { $0 + $1.seconds }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(summaryLabel)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(TrackerCalendar.formatDuration(totalSeconds))
                        .font(.headline.monospacedDigit())
                }

                DailyTimeChartView(
                    totals: totals,
                    fullRange: fullRange,
                    chartHeight: 360,
                    barColor: nil,
                    onSelectDay: showDailyDetail(for:)
                )

                VStack(spacing: 0) {
                    ForEach(ProgressiveRowItem.indexed(Array(totals.reversed()))) { row in
                        let item = row.item
                        Button {
                            showDailyDetail(for: item.day.start)
                        } label: {
                            HStack {
                                Text(TrackerCalendar.formatDay(item.day.start))
                                Spacer()
                                Text(TrackerCalendar.formatDuration(item.seconds))
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                                    .foregroundStyle(
                                        item.dominantCategory.map(TrackerPalette.categoryColor)
                                            ?? TrackerTheme.accent
                                    )
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .padding(.leading, 4)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .progressiveRowAppearance(index: row.index)
                        if item.id != totals.first?.id {
                            Divider()
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(isPresented: $isDailyDetailPresented) {
            if let selectedDay {
                DailyTimeDetailView(
                    store: store,
                    day: selectedDay.day,
                    sessions: sessions,
                    now: now,
                    summaryLabel: summaryLabel,
                    continuationNamespace: continuationNamespace
                )
            }
        }
    }

    private func showDailyDetail(for date: Date) {
        guard let day = totals.first(where: {
            TrackerCalendar.calendar.isDate($0.day.start, inSameDayAs: date)
        }) else { return }
        selectedDay = day
        isDailyDetailPresented = true
    }
}

private struct DailyTimeDetailView: View {
    @ObservedObject var store: TimerStore
    let day: DateInterval
    let sessions: [TrackedSession]
    let now: Date
    let summaryLabel: String
    let continuationNamespace: Namespace.ID

    @State private var chartZoom = ChartZoomState()
    @State private var selectedBinStart: Date?
    @State private var selectedSession: TrackedSession?
    @State private var isSelectingSessions = false
    @State private var selectedDeletionIntervals = [String: SessionIntervalDeletion]()
    @State private var pendingIntervalDeletionItemIDs = Set<String>()
    @State private var isDeleteConfirmationPresented = false

    private var timelineItems: [TimelineItem] {
        visibleSessions
            .flatMap { session in
                TrackerCalendar.intervals(for: session, in: day, now: now)
                    .map { TimelineItem(session: session, interval: $0) }
            }
            .filter { !store.pendingIntervalDeletionKeys.contains($0.deletionKey) }
            .sorted { $0.interval.start < $1.interval.start }
    }

    private var visibleSessions: [TrackedSession] {
        sessions.filter { !store.pendingSessionDeletionIDs.contains($0.id) }
    }

    private var visibleTotalSeconds: TimeInterval {
        visibleSessions.reduce(0) {
            $0 + TrackerCalendar.seconds(for: $1, in: day, now: now)
        }
    }

    private var chartResolution: TimeChartResolution {
        let visible = chartZoom.visibleDomain(
            start: day.start.timeIntervalSinceReferenceDate,
            end: day.end.timeIntervalSinceReferenceDate,
            minimumSpan: 60
        )
        return .forVisibleSpan(visible.upperBound - visible.lowerBound)
    }

    private var chartVisibleRange: ClosedRange<Date> {
        let visible = chartZoom.visibleDomain(
            start: day.start.timeIntervalSinceReferenceDate,
            end: day.end.timeIntervalSinceReferenceDate,
            minimumSpan: 60
        )
        let lowerBound = Date(timeIntervalSinceReferenceDate: visible.lowerBound)
        let upperBound = Date(timeIntervalSinceReferenceDate: visible.upperBound)
        return lowerBound...upperBound
    }

    private var hourlyCategoryTotals: [HourCategoryTotal] {
        var totals: [String: TimeInterval] = [:]
        var bucketStarts: [String: Date] = [:]
        let bucketSeconds = chartResolution.bucketSeconds
        for item in timelineItems {
            for interval in chartIntervals(for: item) {
                var cursor = interval.start
                while cursor < interval.end {
                    let elapsed = cursor.timeIntervalSince(day.start)
                    let bucketOffset = floor(elapsed / bucketSeconds) * bucketSeconds
                    let bucketStart = day.start.addingTimeInterval(bucketOffset)
                    let bucketEnd = min(bucketStart.addingTimeInterval(bucketSeconds), day.end)
                    let segmentEnd = min(bucketEnd, interval.end)
                    guard segmentEnd > cursor else { break }
                    let key = "\(bucketStart.timeIntervalSince1970)|\(item.session.category)"
                    totals[key, default: 0] += segmentEnd.timeIntervalSince(cursor)
                    bucketStarts[key] = bucketStart
                    cursor = segmentEnd
                }
            }
        }
        return totals.compactMap { key, seconds in
            guard let separator = key.firstIndex(of: "|"),
                  let hour = bucketStarts[key] else { return nil }
            let category = String(key[key.index(after: separator)...])
            return HourCategoryTotal(hour: hour, category: category, seconds: seconds)
        }
        .sorted {
            $0.hour == $1.hour ? $0.category < $1.category : $0.hour < $1.hour
        }
    }

    private var selectedBinRange: DateInterval? {
        guard let selectedBinStart else { return nil }
        let bucketSeconds = chartResolution.bucketSeconds
        let elapsed = max(0, selectedBinStart.timeIntervalSince(day.start))
        let bucketOffset = floor(elapsed / bucketSeconds) * bucketSeconds
        let start = day.start.addingTimeInterval(bucketOffset)
        return DateInterval(start: start, end: min(start.addingTimeInterval(bucketSeconds), day.end))
    }

    private var selectedBinActivities: [TimeBinActivity] {
        guard let selectedBinRange else { return [] }
        return timelineItems.flatMap { item in
            chartIntervals(for: item).compactMap { interval in
                let start = max(interval.start, selectedBinRange.start)
                let end = min(interval.end, selectedBinRange.end)
                guard end > start else { return nil }
                return TimeBinActivity(session: item.session, start: start, end: end)
            }
        }
    }

    private func chartIntervals(for item: TimelineItem) -> [DateInterval] {
        guard item.session.category.caseInsensitiveCompare("Sleep") == .orderedSame else {
            return [item.interval]
        }

        let calendar = TrackerCalendar.calendar
        var cursor = item.interval.start
        var intervals: [DateInterval] = []
        while cursor < item.interval.end {
            guard let sourceDay = calendar.dateInterval(of: .day, for: cursor) else { break }
            let sourceEnd = min(item.interval.end, sourceDay.end)
            let clockOffset = cursor.timeIntervalSince(sourceDay.start)
            let mappedStart = day.start.addingTimeInterval(clockOffset)
            let mappedEnd = mappedStart.addingTimeInterval(sourceEnd.timeIntervalSince(cursor))
            guard mappedEnd > mappedStart else { break }
            intervals.append(DateInterval(start: mappedStart, end: mappedEnd))
            cursor = sourceEnd
        }
        return intervals
    }

    var body: some View {
        List {
            Section {
                TrackerSectionHeader(title: "Daily summary")
                    .listRowSeparator(.hidden)
                HStack {
                    Text(summaryLabel)
                    Spacer()
                    Text(TrackerCalendar.formatDuration(visibleTotalSeconds))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(title: "Activity by time")
                    .listRowSeparator(.hidden)
                if hourlyCategoryTotals.isEmpty {
                    TrackerEmptyState(
                        title: "No activity",
                        symbol: "chart.bar",
                        description: "There is no tracked activity for this day."
                    )
                } else {
                    Chart(hourlyCategoryTotals) { item in
                        let isSelected = selectedBinRange.map {
                            item.hour >= $0.start && item.hour < $0.end
                        } ?? true
                        BarMark(
                            x: .value("Time", item.hour),
                            y: .value("Tracked duration", item.seconds)
                        )
                        .foregroundStyle(by: .value("Category", item.category))
                        .opacity(isSelected ? 1 : 0.35)
                        if item.seconds < chartResolution.bucketSeconds * 0.02 {
                            PointMark(
                                x: .value("Time", item.hour),
                                y: .value("Tracked duration", item.seconds)
                            )
                            .symbolSize(20)
                            .foregroundStyle(by: .value("Category", item.category))
                            .opacity(isSelected ? 1 : 0.35)
                        }
                    }
                    .zoomableDateChart(
                        zoom: $chartZoom,
                        fullRange: day,
                        minimumSpan: 60,
                        onTap: selectChartBin(on:)
                    )
                    .chartYScale(
                        domain: 0...max(
                            chartResolution.bucketSeconds,
                            hourlyCategoryTotals.map(\.seconds).max() ?? 0
                        )
                    )
                    .chartForegroundStyleScale(
                        domain: Array(Set(hourlyCategoryTotals.map(\.category))).sorted(),
                        range: Array(Set(hourlyCategoryTotals.map(\.category))).sorted()
                            .map { TrackerPalette.categoryColor($0) }
                    )
                    .chartXAxis {
                        AxisMarks(values: .stride(
                            by: chartResolution.axisComponent,
                            count: chartResolution.axisCount(
                                for: chartVisibleRange.upperBound.timeIntervalSince(
                                    chartVisibleRange.lowerBound
                                )
                            )
                        )) { _ in
                            AxisValueLabel(
                                format: .dateTime.hour(.defaultDigits(amPM: .abbreviated)).minute()
                            )
                        }
                    }
                    .chartYAxis { TrackerCalendar.durationAxis() }
                    .frame(height: 190)

                    ChartZoomResetButton(zoom: $chartZoom)

                    if let selectedBinRange {
                        Text(
                            "\(TrackerCalendar.formatClock(selectedBinRange.start)) – " +
                                TrackerCalendar.formatClock(selectedBinRange.end)
                        )
                        .font(.caption.weight(.semibold))

                        if selectedBinActivities.isEmpty {
                            Text("No activity recorded in this time range.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(ProgressiveRowItem.indexed(selectedBinActivities)) { row in
                                let item = row.item
                                activityRecordRow(
                                    item.session,
                                    start: item.start,
                                    end: item.end,
                                    duration: item.duration
                                )
                                .progressiveRowAppearance(index: row.index)
                            }
                        }
                    }
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(title: "All activity")
                    .listRowSeparator(.hidden)
                if timelineItems.isEmpty {
                    TrackerEmptyState(
                        title: "No activity",
                        symbol: "clock",
                        description: "There are no sessions for this day."
                    )
                } else {
                    ForEach(ProgressiveRowItem.indexed(timelineItems)) { row in
                        let item = row.item
                        activityRecordRow(
                            item.session,
                            start: item.interval.start,
                            end: item.interval.end,
                            duration: item.interval.duration
                        )
                        .progressiveRowAppearance(index: row.index)
                    }
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)
        }
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if store.isSessionDeletionUndoAvailable {
                    SessionDeletionUndoBar(store: store)
                }
                if isSelectingSessions {
                    SessionSelectionBar(selectedCount: selectedDeletionIntervals.count) {
                        pendingIntervalDeletionItemIDs = Set(selectedDeletionIntervals.keys)
                        isDeleteConfirmationPresented = true
                    }
                }
            }
        }
        .navigationTitle(TrackerCalendar.formatDay(day.start))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSelectingSessions {
                    Button("Cancel", action: cancelSessionSelection)
                }
            }
        }
        .sheet(item: $selectedSession) { session in
            SessionSummarySheet(
                store: store,
                session: session,
                otherSessions: visibleSessions
            )
                .presentationDetents([.medium, .large])
        }
        .alert("Delete activity intervals?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive, action: deletePendingSessions)
            Button("Cancel", role: .cancel) {
                pendingIntervalDeletionItemIDs.removeAll()
            }
        } message: {
            Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
        }
        .onChange(of: visibleSessions.map(\.id)) { sessionIDs in
            for key in Array(selectedDeletionIntervals.keys)
            where !sessionIDs.contains(selectedDeletionIntervals[key]?.sessionID ?? "") {
                selectedDeletionIntervals.removeValue(forKey: key)
            }
            if selectedDeletionIntervals.isEmpty {
                isSelectingSessions = false
            }
        }
        .onDisappear(perform: cancelSessionSelection)
    }

    private func activityRow(
        _ session: TrackedSession,
        start: Date,
        end: Date,
        duration: TimeInterval,
        continuationGeometryID: String
    ) -> some View {
        let crossesDate = !TrackerCalendar.calendar.isDate(start, inSameDayAs: end)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 3) {
                Text(crossesDate
                    ? TrackerCalendar.formatActivityTimestamp(start)
                    : TrackerCalendar.formatClock(start))
                Text(crossesDate
                    ? TrackerCalendar.formatActivityTimestamp(end)
                    : TrackerCalendar.formatClock(end))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(session.activity)
                    .font(.headline)
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                    .matchedGeometryEffect(
                        id: continuationGeometryID,
                        in: continuationNamespace
                    )
                Text(session.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(TrackerCalendar.formatDuration(duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func activityRecordRow(
        _ session: TrackedSession,
        start: Date,
        end: Date,
        duration: TimeInterval
    ) -> some View {
        let isDeletable = session.endedAt != nil
        let deletion = SessionIntervalDeletion(sessionID: session.id, start: start, end: end)
        return SwipeToDeleteRow(
            isEnabled: isDeletable && !isSelectingSessions,
            onDelete: {
                store.queueSessionIntervalDeletion([deletion])
            },
            onContinue: isDeletable && store.activeSession == nil
                ? {
                    store.continueCompletedSession(
                        session,
                        sourceGeometryID:
                            SessionContinuationGeometryID.timeActivity(
                                intervalID: deletion.id
                            )
                    )
                }
                : nil
        ) {
            HStack(spacing: 12) {
                if isSelectingSessions {
                    Image(systemName: selectedDeletionIntervals[deletion.id] != nil
                        ? "checkmark.circle.fill"
                        : "circle")
                        .foregroundStyle(
                            selectedDeletionIntervals[deletion.id] != nil
                                ? TrackerTheme.accent
                                : Color.secondary
                        )
                }
                activityRow(
                    session,
                    start: start,
                    end: end,
                    duration: duration,
                    continuationGeometryID:
                        SessionContinuationGeometryID.timeActivity(
                            intervalID: deletion.id
                        )
                )
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
            .onTapOrLongPress(
                onTap: {
                    if isSelectingSessions {
                        if isDeletable {
                            toggleSessionSelection(deletion)
                        }
                    } else {
                        selectedSession = session
                    }
                },
                onLongPress: {
                    guard isDeletable else { return }
                    isSelectingSessions = true
                    selectedDeletionIntervals[deletion.id] = deletion
                }
            )
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to view details. Touch and hold to select for deletion.")
        }
    }

    private func toggleSessionSelection(_ interval: SessionIntervalDeletion) {
        if selectedDeletionIntervals[interval.id] != nil {
            selectedDeletionIntervals.removeValue(forKey: interval.id)
            if selectedDeletionIntervals.isEmpty {
                isSelectingSessions = false
            }
        } else {
            selectedDeletionIntervals[interval.id] = interval
        }
    }

    private func cancelSessionSelection() {
        selectedDeletionIntervals.removeAll()
        pendingIntervalDeletionItemIDs.removeAll()
        isSelectingSessions = false
    }

    private func deletePendingSessions() {
        let intervals = pendingIntervalDeletionItemIDs.compactMap {
            selectedDeletionIntervals[$0]
        }
        store.queueSessionIntervalDeletion(intervals)
        pendingIntervalDeletionItemIDs.removeAll()
        for interval in intervals {
            selectedDeletionIntervals.removeValue(forKey: interval.id)
        }
        if selectedDeletionIntervals.isEmpty {
            isSelectingSessions = false
        }
    }

    private func selectChartBin(on date: Date) {
        let bucketSeconds = chartResolution.bucketSeconds
        let elapsed = max(0, date.timeIntervalSince(day.start))
        let bucketOffset = floor(elapsed / bucketSeconds) * bucketSeconds
        selectedBinStart = day.start.addingTimeInterval(bucketOffset)
    }
}

private struct SleepDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let detail: SleepDetail

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(TrackerCalendar.formatSleepRecordDay(detail.wakeUp))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    LazyVGrid(columns: columns, spacing: 12) {
                        SessionMetricCard(
                            title: "Sleep duration",
                            value: TrackerCalendar.formatDuration(detail.duration)
                        )
                        SessionMetricCard(
                            title: "Morning routine start",
                            value: TrackerCalendar.formatClock(detail.routine.wakeUp)
                        )
                        SessionMetricCard(
                            title: "Morning routine end",
                            value: detail.routine.firstActivityAt.map(TrackerCalendar.formatClock)
                                ?? "Waiting for your first activity"
                        )
                        SessionMetricCard(
                            title: "Morning routine duration",
                            value: detail.routine.duration.map(TrackerCalendar.formatDuration) ?? "—"
                        )
                    }
                }
                .padding()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct SleepHistoryChartDetailView: View {
    let days: [SleepDay]
    let fullRange: DateInterval
    let onSelectDay: (Date) -> Void

    @State private var chartZoom = ChartZoomState()

    private var chartAxisDayStride: Int {
        let visible = chartZoom.visibleDomain(
            start: fullRange.start.timeIntervalSinceReferenceDate,
            end: fullRange.end.timeIntervalSinceReferenceDate,
            minimumSpan: 24 * 60 * 60
        )
        let visibleDays = (visible.upperBound - visible.lowerBound) / (24 * 60 * 60)
        return max(1, Int(ceil(visibleDays / 6)))
    }

    private var shortBarThreshold: TimeInterval {
        max(1, (days.map(\.duration).max() ?? 0) * 0.02)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Chart(days) { day in
                    let color = TrackerPalette.categoryColor("Sleep")
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        y: .value("Sleep duration", day.duration)
                    )
                    .foregroundStyle(color)
                    if day.duration < shortBarThreshold {
                        PointMark(
                            x: .value("Day", day.date, unit: .day),
                            y: .value("Sleep duration", day.duration)
                        )
                        .symbolSize(20)
                        .foregroundStyle(color)
                    }
                }
                .zoomableDateChart(
                    zoom: $chartZoom,
                    fullRange: fullRange,
                    minimumSpan: 24 * 60 * 60,
                    onTap: onSelectDay
                )
                .frame(height: 360)
                .chartYAxis { TrackerCalendar.durationAxis() }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: chartAxisDayStride)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }

                ChartZoomResetButton(zoom: $chartZoom)

                VStack(spacing: 0) {
                    ForEach(ProgressiveRowItem.indexed(days)) { row in
                        let day = row.item
                        Button {
                            onSelectDay(day.date)
                        } label: {
                            HStack {
                                Text(TrackerCalendar.formatDay(day.date))
                                Spacer()
                                Text(TrackerCalendar.formatDuration(day.duration))
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                                    .foregroundStyle(TrackerPalette.categoryColor("Sleep"))
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .padding(.leading, 4)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .progressiveRowAppearance(index: row.index)
                        if day.id != days.last?.id {
                            Divider()
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Sleep history")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

private struct DailyActivitySheet: View {
    @ObservedObject var store: TimerStore
    let sessions: [TrackedSession]
    let day: DateInterval
    let now: Date
    let continuationNamespace: Namespace.ID
    @State private var isSelectingSessions = false
    @State private var selectedTimelineItemIDs = Set<String>()
    @State private var pendingIntervalDeletionItemIDs = Set<String>()
    @State private var isDeleteConfirmationPresented = false
    @State private var categoryChartZoom = ChartZoomState()
    @State private var selectedChartCategoryID: String?

    private var items: [TimelineItem] {
        sessions
            .filter { !store.pendingSessionDeletionIDs.contains($0.id) }
            .flatMap { session in
                TrackerCalendar.intervals(for: session, in: day, now: now)
                    .map { TimelineItem(session: session, interval: $0) }
            }
            .filter { !store.pendingIntervalDeletionKeys.contains($0.deletionKey) }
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

    private var categoryChartItems: [CategoryBarItem] {
        categoryTotals.enumerated().map { index, item in
            CategoryBarItem(category: item.category, seconds: item.seconds, index: index)
        }
    }

    private var selectedChartCategory: CategoryTotal? {
        categoryTotals.first { $0.category == selectedChartCategoryID }
    }

    private var selectedChartCategoryItems: [TimelineItem] {
        guard let selectedChartCategoryID else { return [] }
        return items.filter { $0.session.category == selectedChartCategoryID }
    }

    private var totalSeconds: TimeInterval {
        items.reduce(0) { $0 + $1.interval.duration }
    }

    private var shortCategoryBarThreshold: TimeInterval {
        max(1, (categoryTotals.map(\.seconds).max() ?? 0) * 0.02)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Tracked time")
                        Spacer()
                        Text(TrackerCalendar.formatDuration(totalSeconds))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    if !categoryTotals.isEmpty {
                        Chart(categoryChartItems) { item in
                            let color = TrackerPalette.categoryColor(item.category)
                                .opacity(
                                    selectedChartCategoryID == nil ||
                                        selectedChartCategoryID == item.category ? 1 : 0.35
                                )
                            BarMark(
                                x: .value("Category", Double(item.index)),
                                y: .value("Duration", item.seconds)
                            )
                            .foregroundStyle(color.gradient)
                            if item.seconds < shortCategoryBarThreshold {
                                PointMark(
                                    x: .value("Category", Double(item.index)),
                                    y: .value("Duration", item.seconds)
                                )
                                .symbolSize(20)
                                .foregroundStyle(color)
                            }
                        }
                        .chartXAxis {
                            AxisMarks(values: categoryChartItems.map { Double($0.index) }) { value in
                                AxisValueLabel {
                                    if let index = value.as(Double.self) {
                                        let itemIndex = Int(index.rounded())
                                        if categoryChartItems.indices.contains(itemIndex) {
                                            Text(categoryChartItems[itemIndex].category)
                                                .font(.caption2)
                                        }
                                    }
                                }
                            }
                        }
                        .zoomableNumericChart(
                            zoom: $categoryChartZoom,
                            domain: (-0.5)...(Double(categoryChartItems.count) - 0.5),
                            minimumSpan: 1,
                            onTap: selectCategory(at:)
                        )
                        .frame(height: 180)
                        .chartYAxis { TrackerCalendar.durationAxis() }
                        ChartZoomResetButton(zoom: $categoryChartZoom)
                        if let selectedChartCategory {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(selectedChartCategory.category)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(
                                            TrackerPalette.categoryColor(selectedChartCategory.category)
                                        )
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(selectedChartCategory.seconds))
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                }
                                ForEach(ProgressiveRowItem.indexed(selectedChartCategoryItems)) { row in
                                    let item = row.item
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.session.activityListTitle)
                                            .font(.subheadline)
                                            .lineLimit(2)
                                        HStack {
                                            Text("\(TrackerCalendar.formatClock(item.interval.start)) – \(TrackerCalendar.formatClock(item.interval.end))")
                                            Spacer()
                                            Text(TrackerCalendar.formatDuration(item.interval.duration))
                                                .monospacedDigit()
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    }
                                    .progressiveRowAppearance(index: row.index)
                                }
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                Section {
                    if items.isEmpty {
                        TrackerEmptyState(
                            title: "No activity",
                            symbol: "clock",
                            description: "There are no sessions for this day."
                        )
                    } else {
                        ForEach(ProgressiveRowItem.indexed(items)) { row in
                            let item = row.item
                            SwipeToDeleteRow(
                                isEnabled: item.session.endedAt != nil && !isSelectingSessions,
                                onDelete: {
                                    store.queueSessionIntervalDeletion([
                                        SessionIntervalDeletion(
                                            sessionID: item.session.id,
                                            start: item.interval.start,
                                            end: item.interval.end
                                        )
                                    ])
                                },
                                onContinue: item.session.endedAt != nil && store.activeSession == nil
                                    ? {
                                        store.continueCompletedSession(
                                            item.session,
                                            sourceGeometryID:
                                                SessionContinuationGeometryID.timeDaily(
                                                    itemID: item.id
                                                )
                                        )
                                    }
                                    : nil
                            ) {
                                HStack(alignment: .top, spacing: 12) {
                                    if isSelectingSessions {
                                        Image(systemName: selectedTimelineItemIDs.contains(item.id)
                                            ? "checkmark.circle.fill"
                                            : "circle")
                                            .foregroundStyle(
                                                selectedTimelineItemIDs.contains(item.id)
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
                                        Text(item.session.activityListTitle)
                                            .font(.headline)
                                            .lineLimit(2)
                                            .matchedGeometryEffect(
                                                id: SessionContinuationGeometryID.timeDaily(
                                                    itemID: item.id
                                                ),
                                                in: continuationNamespace
                                            )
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
                                .onTapOrLongPress(
                                    onTap: {
                                        if isSelectingSessions, item.session.endedAt != nil {
                                            toggleTimelineItemSelection(item.id)
                                        }
                                    },
                                    onLongPress: {
                                        guard item.session.endedAt != nil else { return }
                                        isSelectingSessions = true
                                        selectedTimelineItemIDs.insert(item.id)
                                    }
                                )
                                .accessibilityElement(children: .combine)
                                .accessibilityHint("Touch and hold to select for deletion.")
                            }
                            .progressiveRowAppearance(index: row.index)
                        }
                    }
                } header: {
                    TrackerSectionHeader(title: "Activity timeline")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if store.isSessionDeletionUndoAvailable {
                        SessionDeletionUndoBar(store: store)
                    }
                    if isSelectingSessions {
                        SessionSelectionBar(selectedCount: selectedTimelineItemIDs.count) {
                            pendingIntervalDeletionItemIDs = selectedTimelineItemIDs
                            isDeleteConfirmationPresented = true
                        }
                    }
                }
            }
            .navigationTitle(TrackerCalendar.formatDay(day.start))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingSessions {
                        Button("Cancel", action: cancelSelection)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: items.map(\.id))
            .alert("Delete activity intervals?", isPresented: $isDeleteConfirmationPresented) {
                Button("Delete", role: .destructive) {
                    deletePendingTimelineItems()
                }
                Button("Cancel", role: .cancel) {
                    pendingIntervalDeletionItemIDs.removeAll()
                }
            } message: {
                Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
            }
            .onChange(of: categoryChartItems.map(\.id)) { categoryIDs in
                categoryChartZoom.reset()
                if let selectedChartCategoryID, !categoryIDs.contains(selectedChartCategoryID) {
                    self.selectedChartCategoryID = nil
                }
            }
            .onDisappear {
                cancelSelection()
            }
        }
    }

    private func selectCategory(at value: Double) {
        let index = Int(value.rounded())
        guard categoryChartItems.indices.contains(index) else { return }
        let category = categoryChartItems[index].category
        selectedChartCategoryID = selectedChartCategoryID == category ? nil : category
    }

    private func toggleTimelineItemSelection(_ itemID: String) {
        if selectedTimelineItemIDs.contains(itemID) {
            selectedTimelineItemIDs.remove(itemID)
            if selectedTimelineItemIDs.isEmpty {
                isSelectingSessions = false
            }
        } else {
            selectedTimelineItemIDs.insert(itemID)
        }
    }

    private func deletePendingTimelineItems() {
        let intervals = items.filter {
            pendingIntervalDeletionItemIDs.contains($0.id)
        }.map {
            SessionIntervalDeletion(
                sessionID: $0.session.id,
                start: $0.interval.start,
                end: $0.interval.end
            )
        }
        store.queueSessionIntervalDeletion(intervals)
        selectedTimelineItemIDs.subtract(pendingIntervalDeletionItemIDs)
        pendingIntervalDeletionItemIDs.removeAll()
        if selectedTimelineItemIDs.isEmpty {
            isSelectingSessions = false
        }
    }

    private func cancelSelection() {
        selectedTimelineItemIDs.removeAll()
        pendingIntervalDeletionItemIDs.removeAll()
        isSelectingSessions = false
    }
}

struct SessionMetricCard: View {
    let title: String
    let value: String
    var backgroundColor: Color = TrackerTheme.metricCardSurface
    var valueColor: Color = .primary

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
                .foregroundStyle(valueColor)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .padding(14)
        .background(backgroundColor, in: RoundedRectangle(cornerRadius: 16))
    }
}

enum DashboardPeriod: String, CaseIterable, Identifiable, Hashable, Sendable {
    case today = "Today"
    case yesterday = "Yesterday"
    case week = "This week"
    case custom = "Custom"

    var id: String { rawValue }
}

private struct DashboardAggregationRangeKey: Equatable, Sendable {
    let period: DashboardPeriod
    let customStart: Date
    let customEnd: Date
    let now: Date

    init(period: DashboardPeriod, customStart: Date, customEnd: Date, now: Date) {
        self.period = period
        self.customStart = customStart
        self.customEnd = customEnd
        self.now = Date(timeIntervalSince1970: floor(now.timeIntervalSince1970 / 60) * 60)
    }
}

private struct ProductivityDashboardRequest: Equatable, Sendable {
    let period: DashboardPeriod
    let customStart: Date
    let customEnd: Date
    let sessions: [TrackedSession]
    let now: Date

    init(
        period: DashboardPeriod,
        customStart: Date,
        customEnd: Date,
        sessions: [TrackedSession],
        now: Date
    ) {
        self.period = period
        self.customStart = customStart
        self.customEnd = customEnd
        self.sessions = sessions
        self.now = now
    }

    var rangeKey: DashboardAggregationRangeKey {
        let hasRunningSession = sessions.contains { $0.endedAt == nil && !$0.isPaused }
        return DashboardAggregationRangeKey(
            period: period,
            customStart: customStart,
            customEnd: customEnd,
            now: period == .custom && !hasRunningSession ? .distantPast : now
        )
    }

    static func == (
        lhs: ProductivityDashboardRequest,
        rhs: ProductivityDashboardRequest
    ) -> Bool {
        lhs.rangeKey == rhs.rangeKey && lhs.sessions == rhs.sessions
    }
}

private struct ProductivityDashboardSnapshot: Sendable {
    let request: ProductivityDashboardRequest
    let days: [DateInterval]
    let categoryTotals: [CategoryTotal]
    let dailyTotals: [DayTotal]
    let dailyActivityTotals: [DayTotal]
    let dailyTotalsByCategory: [String: [DayTotal]]
    let sessionsInRange: [TrackedSession]
    let timelineItemsByDay: [Date: [TimelineItem]]
    let totalSeconds: TimeInterval
    let classificationTotals: [ClassificationTotal]
    let dailyTotalsByClassification: [TrackedTimeClassification: [DayTotal]]
    let periodSeconds: TimeInterval
    let progress: Double
    let isComplete: Bool
}

@MainActor
private final class DashboardAggregationStore: ObservableObject {
    static let shared = DashboardAggregationStore()

    @Published private(set) var snapshot: ProductivityDashboardSnapshot?

    private var activeRequest: ProductivityDashboardRequest?
    private var worker: Task<Void, Never>?
    private var cachedSnapshots: [ProductivityDashboardSnapshot] = []

    func load(_ request: ProductivityDashboardRequest) {
        if activeRequest == request,
           worker != nil || snapshot?.isComplete == true {
            return
        }

        worker?.cancel()
        activeRequest = request

        if let cached = cachedSnapshots.first(where: { $0.request == request }) {
            snapshot = cached
            worker = nil
            return
        }

        snapshot = nil
        let publishProgress: @Sendable (ProductivityDashboardSnapshot) async -> Void = {
            [weak self] update in
            await MainActor.run {
                guard let self, self.activeRequest == request else { return }
                self.snapshot = update
            }
        }
        worker = Task.detached(priority: .userInitiated) { [weak self] in
            let result = await ProductivityDashboardCalculator.makeSnapshot(
                for: request,
                onProgress: publishProgress
            )
            await MainActor.run {
                guard let self, self.activeRequest == request else { return }
                self.worker = nil
                guard let result else { return }
                self.snapshot = result
                self.cachedSnapshots.removeAll { $0.request == request }
                self.cachedSnapshots.insert(result, at: 0)
                if self.cachedSnapshots.count > 3 {
                    self.cachedSnapshots.removeLast()
                }
            }
        }
    }
}

private enum ProductivityDashboardCalculator {
    static func makeSnapshot(
        for request: ProductivityDashboardRequest,
        onProgress: @escaping @Sendable (ProductivityDashboardSnapshot) async -> Void
    ) async -> ProductivityDashboardSnapshot? {
        guard let days = await selectedDays(for: request) else { return nil }
        let periodSeconds = days.reduce(0) { total, day in
            switch request.period {
            case .custom:
                total + day.duration
            case .today, .yesterday, .week:
                total + max(0, min(day.end, request.now).timeIntervalSince(day.start))
            }
        }

        guard let firstDay = days.first, let lastDay = days.last else {
            let emptySnapshot = ProductivityDashboardSnapshot(
                request: request,
                days: [],
                categoryTotals: [],
                dailyTotals: [],
                dailyActivityTotals: [],
                dailyTotalsByCategory: [:],
                sessionsInRange: [],
                timelineItemsByDay: [:],
                totalSeconds: 0,
                classificationTotals: TrackedTimeClassification.allCases.map {
                    ClassificationTotal(classification: $0, seconds: 0, categories: [])
                },
                dailyTotalsByClassification: [:],
                periodSeconds: 0,
                progress: 1,
                isComplete: true
            )
            await onProgress(emptySnapshot)
            return emptySnapshot
        }

        let fullRange = DateInterval(start: firstDay.start, end: lastDay.end)
        let selectedDayStarts = Set(days.map(\.start))
        var secondsByClassification: [TrackedTimeClassification: TimeInterval] = [:]
        var categoriesByClassification: [TrackedTimeClassification: [String: TimeInterval]] = [:]
        var dailyCategories: [TrackedTimeClassification: [Date: [String: TimeInterval]]] = [:]
        var secondsByCategory: [String: TimeInterval] = [:]
        var dailyCategorySeconds: [Date: [String: TimeInterval]] = [:]
        var sessionsInRange: [TrackedSession] = []
        var timelineItemsByDay: [Date: [TimelineItem]] = [:]

        let makeSnapshot = { (progress: Double, isComplete: Bool) in
            let categoryTotals = secondsByCategory
                .map { CategoryTotal(category: $0.key, seconds: $0.value) }
                .sorted { $0.seconds > $1.seconds }
            let dailyTotals = days.map { day in
                let categorySeconds = dailyCategorySeconds[day.start] ?? [:]
                return DayTotal(
                    day: day,
                    seconds: categorySeconds.values.reduce(0, +)
                )
            }
            let dailyActivityTotals = days.compactMap { day -> DayTotal? in
                let categorySeconds = dailyCategorySeconds[day.start] ?? [:]
                let seconds = categorySeconds.values.reduce(0, +)
                guard seconds > 0 else { return nil }
                let dominantCategory = categorySeconds
                    .filter { $0.key.caseInsensitiveCompare("Sleep") != .orderedSame }
                    .sorted { lhs, rhs in
                        lhs.value == rhs.value
                            ? lhs.key.localizedCaseInsensitiveCompare(rhs.key) == .orderedAscending
                            : lhs.value > rhs.value
                    }
                    .first?.key
                return DayTotal(
                    day: day,
                    seconds: seconds,
                    dominantCategory: dominantCategory
                )
            }
            let dailyTotalsByCategory = Dictionary(
                uniqueKeysWithValues: secondsByCategory.keys.map { category in
                    let totals = days.compactMap { day -> DayTotal? in
                        guard let seconds = dailyCategorySeconds[day.start]?[category],
                              seconds > 0 else { return nil }
                        return DayTotal(
                            day: day,
                            seconds: seconds,
                            dominantCategory: category
                        )
                    }
                    return (category, totals)
                }
            )
            let classificationTotals = TrackedTimeClassification.allCases.map { classification in
                let categories = (categoriesByClassification[classification] ?? [:])
                    .map { CategoryTotal(category: $0.key, seconds: $0.value) }
                    .sorted { $0.seconds > $1.seconds }
                return ClassificationTotal(
                    classification: classification,
                    seconds: secondsByClassification[classification] ?? 0,
                    categories: categories
                )
            }
            let dailyTotalsByClassification = Dictionary(
                uniqueKeysWithValues: TrackedTimeClassification.allCases.map { classification in
                    let totals = days.compactMap { day -> DayTotal? in
                        let categoryTotals = dailyCategories[classification]?[day.start] ?? [:]
                        let seconds = categoryTotals.values.reduce(0, +)
                        guard seconds > 0 else { return nil }
                        let dominantCategory = categoryTotals.sorted { lhs, rhs in
                            lhs.value == rhs.value
                                ? lhs.key.localizedCaseInsensitiveCompare(rhs.key) == .orderedAscending
                                : lhs.value > rhs.value
                        }.first?.key
                        return DayTotal(
                            day: day,
                            seconds: seconds,
                            dominantCategory: dominantCategory
                        )
                    }
                    return (classification, totals)
                }
            )

            return ProductivityDashboardSnapshot(
                request: request,
                days: days,
                categoryTotals: categoryTotals,
                dailyTotals: dailyTotals,
                dailyActivityTotals: dailyActivityTotals,
                dailyTotalsByCategory: dailyTotalsByCategory,
                sessionsInRange: sessionsInRange.sorted { $0.startedAt > $1.startedAt },
                timelineItemsByDay: timelineItemsByDay,
                totalSeconds: dailyTotals.reduce(0) { $0 + $1.seconds },
                classificationTotals: classificationTotals,
                dailyTotalsByClassification: dailyTotalsByClassification,
                periodSeconds: periodSeconds,
                progress: progress,
                isComplete: isComplete
            )
        }

        let batchSize = max(1, (request.sessions.count + 39) / 40)
        for (index, session) in request.sessions.enumerated() {
            guard !Task.isCancelled else { return nil }
            let classification = TrackedTimeClassification.forCategory(session.category)
            let intervals = TrackerCalendar.intervals(
                for: session,
                intersecting: fullRange,
                now: request.now
            )

            if classification == .sleep {
                let wakeUp = session.endedAt ??
                    (session.isPaused ? session.pausedAt : request.now)
                guard let wakeUp,
                      let day = TrackerCalendar.dayInterval(for: wakeUp),
                      selectedDayStarts.contains(day.start) else {
                    if (index + 1).isMultiple(of: batchSize) ||
                        index == request.sessions.count - 1 {
                        await onProgress(makeSnapshot(
                            Double(index + 1) / Double(max(1, request.sessions.count)),
                            index == request.sessions.count - 1
                        ))
                        await Task.yield()
                    }
                    continue
                }
                let seconds = intervals.reduce(0) { $0 + $1.duration }
                if seconds > 0 {
                    sessionsInRange.append(session)
                    for interval in intervals {
                        timelineItemsByDay[day.start, default: []].append(
                            TimelineItem(session: session, interval: interval)
                        )
                    }
                    record(
                        seconds,
                        for: session.category,
                        classification: classification,
                        on: day.start,
                        secondsByClassification: &secondsByClassification,
                        categoriesByClassification: &categoriesByClassification,
                        dailyCategories: &dailyCategories,
                        secondsByCategory: &secondsByCategory,
                        dailyCategorySeconds: &dailyCategorySeconds
                    )
                }
            } else {
                var sessionHasTimeInRange = false
                for interval in intervals {
                    var cursor = interval.start
                    while cursor < interval.end {
                        guard let day = TrackerCalendar.dayInterval(for: cursor) else { break }
                        let end = min(interval.end, day.end)
                        guard end > cursor else { break }
                        let seconds = end.timeIntervalSince(cursor)
                        sessionHasTimeInRange = true
                        timelineItemsByDay[day.start, default: []].append(
                            TimelineItem(
                                session: session,
                                interval: DateInterval(start: cursor, end: end)
                            )
                        )
                        record(
                            seconds,
                            for: session.category,
                            classification: classification,
                            on: day.start,
                            secondsByClassification: &secondsByClassification,
                            categoriesByClassification: &categoriesByClassification,
                            dailyCategories: &dailyCategories,
                            secondsByCategory: &secondsByCategory,
                            dailyCategorySeconds: &dailyCategorySeconds
                        )
                        cursor = end
                    }
                }
                if sessionHasTimeInRange {
                    sessionsInRange.append(session)
                }
            }

            if (index + 1).isMultiple(of: batchSize) ||
                index == request.sessions.count - 1 {
                await onProgress(makeSnapshot(
                    Double(index + 1) / Double(max(1, request.sessions.count)),
                    index == request.sessions.count - 1
                ))
                await Task.yield()
            }
        }

        guard !Task.isCancelled else { return nil }
        return makeSnapshot(1, true)
    }

    private static func selectedDays(
        for request: ProductivityDashboardRequest
    ) async -> [DateInterval]? {
        let calendar = TrackerCalendar.calendar
        switch request.period {
        case .today:
            return TrackerCalendar.dayInterval(for: request.now).map { [$0] } ?? []
        case .yesterday:
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: request.now),
                  let interval = TrackerCalendar.dayInterval(for: yesterday) else { return [] }
            return [interval]
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: request.now)?.start
                ?? request.now
            return TrackerCalendar.dateIntervals(from: start, through: request.now)
        case .custom:
            let start = calendar.startOfDay(for: min(request.customStart, request.customEnd))
            let lastDay = calendar.startOfDay(for: max(request.customStart, request.customEnd))
            var days: [DateInterval] = []
            var cursor = start
            while cursor <= lastDay {
                guard !Task.isCancelled else { return nil }
                guard let interval = TrackerCalendar.dayInterval(for: cursor) else { break }
                days.append(interval)
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: cursor) else {
                    break
                }
                cursor = nextDay
                if days.count.isMultiple(of: 512) {
                    await Task.yield()
                }
            }
            return days
        }
    }

    private static func record(
        _ seconds: TimeInterval,
        for category: String,
        classification: TrackedTimeClassification,
        on day: Date,
        secondsByClassification: inout [TrackedTimeClassification: TimeInterval],
        categoriesByClassification: inout [TrackedTimeClassification: [String: TimeInterval]],
        dailyCategories: inout [TrackedTimeClassification: [Date: [String: TimeInterval]]],
        secondsByCategory: inout [String: TimeInterval],
        dailyCategorySeconds: inout [Date: [String: TimeInterval]]
    ) {
        guard seconds > 0 else { return }
        secondsByClassification[classification, default: 0] += seconds
        secondsByCategory[category, default: 0] += seconds
        var classificationCategories = categoriesByClassification[classification] ?? [:]
        classificationCategories[category, default: 0] += seconds
        categoriesByClassification[classification] = classificationCategories

        var dayCategories = dailyCategorySeconds[day] ?? [:]
        dayCategories[category, default: 0] += seconds
        dailyCategorySeconds[day] = dayCategories

        var classificationDays = dailyCategories[classification] ?? [:]
        var classificationDayCategories = classificationDays[day] ?? [:]
        classificationDayCategories[category, default: 0] += seconds
        classificationDays[day] = classificationDayCategories
        dailyCategories[classification] = classificationDays
    }
}

struct TrackerDashboardView: View {
    @ObservedObject var store: TimerStore
    @ObservedObject private var dashboardAggregation = DashboardAggregationStore.shared
    @Binding var period: DashboardPeriod
    @Binding var customStart: Date
    @Binding var customEnd: Date
    let continuationNamespace: Namespace.ID
    @State private var now = Date()
    @State private var selectedCategoryID: String?
    @State private var isDailyChartDetailPresented = false
    @State private var activeSheet: DashboardSheet?
    @State private var isSelectingTimelineSessions = false
    @State private var selectedTimelineItemIDs = Set<String>()
    @State private var timelineItemsPendingDeletion = Set<String>()
    @State private var isTimelineDeleteConfirmationPresented = false
    @State private var visibleTimelineItemCount = 10

    private var dashboardRequest: ProductivityDashboardRequest {
        ProductivityDashboardRequest(
            period: period,
            customStart: customStart,
            customEnd: customEnd,
            sessions: allSessions,
            now: now
        )
    }

    private var dashboardRangeKey: DashboardAggregationRangeKey {
        DashboardAggregationRangeKey(
            period: period,
            customStart: customStart,
            customEnd: customEnd,
            now: period == .custom && store.activeSession?.isPaused != false
                ? .distantPast
                : now
        )
    }

    private var dashboardSnapshot: ProductivityDashboardSnapshot? {
        guard let snapshot = dashboardAggregation.snapshot,
              snapshot.request.rangeKey == dashboardRangeKey else {
            return nil
        }
        return snapshot
    }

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

    private var timelineItemCount: Int {
        guard let snapshot = dashboardSnapshot else { return 0 }
        return snapshot.timelineItemsByDay.values.reduce(0) { count, items in
            count + items.reduce(0) { itemCount, item in
                let matchesCategory = selectedCategoryID == nil ||
                    item.session.category == selectedCategoryID
                let isPendingDeletion = store.pendingIntervalDeletionKeys.contains(item.deletionKey)
                return itemCount + (matchesCategory && !isPendingDeletion ? 1 : 0)
            }
        }
    }

    private var visibleTimelineSections: [TimelineDaySection] {
        let shouldLimit = selectedDays.count > 1
        var remaining = shouldLimit ? visibleTimelineItemCount : Int.max
        var sections: [TimelineDaySection] = []
        for day in selectedDays.reversed() {
            let items = timelineItems(for: day)
            guard !items.isEmpty else { continue }
            let visibleItems = Array(items.prefix(remaining))
            sections.append(TimelineDaySection(day: day, items: visibleItems))
            if shouldLimit {
                remaining -= visibleItems.count
                if remaining == 0 { break }
            }
        }
        return sections
    }

    private var timelineMoreItemCount: Int {
        guard selectedDays.count > 1 else { return 0 }
        return min(10, max(0, timelineItemCount - visibleTimelineItemCount))
    }

    private var categoryTotals: [CategoryTotal] {
        dashboardSnapshot?.categoryTotals ?? []
    }

    private var dailyTotals: [DayTotal] {
        dashboardSnapshot?.dailyTotals ?? []
    }

    private var dailyActivityTotals: [DayTotal] {
        guard let snapshot = dashboardSnapshot else { return [] }
        guard let selectedCategoryID else { return snapshot.dailyActivityTotals }
        return snapshot.dailyTotalsByCategory[selectedCategoryID] ?? []
    }

    private var selectedCategorySessions: [TrackedSession] {
        let sessions = dashboardSnapshot?.sessionsInRange ?? []
        guard let selectedCategoryID else { return sessions }
        return sessions.filter { $0.category == selectedCategoryID }
    }

    private var dailyChartFullRange: DateInterval? {
        guard let firstDay = selectedDays.first, let lastDay = selectedDays.last else { return nil }
        return DateInterval(start: firstDay.start, end: lastDay.end)
    }

    private var filteredSessions: [TrackedSession] {
        dashboardSnapshot?.sessionsInRange ?? []
    }

    private var filteredTimelineSessions: [TrackedSession] {
        filteredSessions.filter { session in
            selectedCategoryID == nil || session.category == selectedCategoryID
        }
    }

    private var totalSeconds: TimeInterval {
        dashboardSnapshot?.totalSeconds ?? 0
    }

    private var averageTrackedSeconds: TimeInterval {
        guard !selectedDays.isEmpty else { return 0 }
        return totalSeconds / Double(selectedDays.count)
    }

    private var allSessions: [TrackedSession] {
        let currentSessions: [TrackedSession]
        if let activeSession = store.activeSession {
            currentSessions = store.sessionsForDisplay.filter { $0.id != activeSession.id } + [activeSession]
        } else {
            currentSessions = store.sessionsForDisplay
        }
        var seenIDs = Set<String>()
        return currentSessions.filter { seenIDs.insert($0.id).inserted }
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
                    .background(
                        TrackerTheme.cardSurface,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )

                    if period == .custom {
                        DatePicker("From", selection: $customStart, displayedComponents: .date)
                            .tint(TrackerTheme.accent)
                        DatePicker("To", selection: $customEnd, displayedComponents: .date)
                            .tint(TrackerTheme.accent)
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
                    TrackerSectionHeader(title: "Summary")
                        .listRowSeparator(.hidden)
                    metricRow(
                        "Tracked time",
                        value: dashboardSnapshot == nil
                            ? "Calculating..."
                            : TrackerCalendar.formatDuration(totalSeconds)
                    )
                    metricRow(
                        "Average tracked time",
                        value: dashboardSnapshot == nil
                            ? "Calculating..."
                            : TrackerCalendar.formatDuration(averageTrackedSeconds)
                    )
                    metricRow(
                        "Total time",
                        value: TrackerCalendar.formatDuration(periodSeconds)
                    )
                    metricRow(
                        "Sessions in range",
                        value: dashboardSnapshot == nil
                            ? "Calculating..."
                            : "\(filteredSessions.count)"
                    )
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
                    TrackerSectionHeader(title: "Time by category")
                        .listRowSeparator(.hidden)
                    if let dashboardSnapshot, !categoryTotals.isEmpty {
                        categoryChart
                        ForEach(ProgressiveRowItem.indexed(categoryTotals)) { row in
                            let item = row.item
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
                            .progressiveRowAppearance(index: row.index)
                        }
                        if !dashboardSnapshot.isComplete {
                            ProgressView(value: dashboardSnapshot.progress) {
                                Text("Loading category totals…")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else if dashboardSnapshot?.isComplete == true {
                        TrackerEmptyState(title: "No tracked time", symbol: "no-tracked-time", description: "Start a timer to see your category breakdown.")
                    } else {
                        ProgressView("Calculating time by category…")
                            .frame(maxWidth: .infinity)
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                if !dailyActivityTotals.isEmpty {
                    Section {
                        TrackerSectionHeader(title: "Daily time")
                            .listRowSeparator(.hidden)
                        Button {
                            isDailyChartDetailPresented = true
                        } label: {
                            HStack {
                                Text("View detailed chart")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }

                Section {
                    TrackerSectionHeader(title: "Daily activity timeline")
                        .listRowSeparator(.hidden)
                    if filteredTimelineSessions.isEmpty {
                        if dashboardSnapshot?.isComplete == true {
                            TrackerEmptyState(title: "No activity", symbol: "clock", description: "There are no sessions in this date range.")
                        } else {
                            ProgressView("Loading activity…")
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach(ProgressiveRowItem.indexed(visibleTimelineSections)) { sectionRow in
                            let section = sectionRow.item
                            HStack {
                                Text(TrackerCalendar.formatDay(section.day.start))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                            }
                            .foregroundStyle(.secondary)
                            .progressiveRowAppearance(index: sectionRow.index)
                            ForEach(ProgressiveRowItem.indexed(section.items)) { row in
                                let item = row.item
                                timelineRow(item)
                                    .progressiveRowAppearance(index: row.index)
                            }
                        }
                        if timelineMoreItemCount > 0 {
                            Button(action: showMoreTimelineItems) {
                                Text("Show \(timelineMoreItemCount) more")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .foregroundStyle(TrackerTheme.accent)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id("time-timeline-show-more")
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                if let nextOffset = store.sessionHistoryNextOffset {
                    Section {
                        HistoryPageLoadingFooter(
                            pageKey: nextOffset,
                            title: "Loading more sessions…",
                            isLoading: store.isLoadingSessionHistory,
                            error: store.sessionHistoryLoadError,
                            loadMore: { await store.loadMoreSessionHistory() }
                        )
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.insetGrouped)
            .background(TrackerTheme.surface)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if store.isSessionDeletionUndoAvailable {
                        SessionDeletionUndoBar(store: store)
                    }
                    if isSelectingTimelineSessions {
                        SessionSelectionBar(selectedCount: selectedTimelineItemIDs.count) {
                            timelineItemsPendingDeletion = selectedTimelineItemIDs
                            isTimelineDeleteConfirmationPresented = true
                        }
                    }
                }
            }
            .navigationTitle("Time")
            .navigationDestination(isPresented: $isDailyChartDetailPresented) {
                if let dailyChartFullRange {
                    DailyTimeChartDetailView(
                        store: store,
                        totals: dailyActivityTotals,
                        fullRange: dailyChartFullRange,
                        sessions: selectedCategorySessions,
                        now: now,
                        continuationNamespace: continuationNamespace,
                        title: "Daily time",
                        summaryLabel: "Tracked time"
                    )
                } else {
                    TrackerEmptyState(
                        title: "No activity",
                        symbol: "chart.bar",
                        description: "There is no tracked activity in this date range."
                    )
                    .navigationTitle("Daily time")
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingTimelineSessions {
                        Button("Cancel", action: cancelTimelineSelection)
                    }
                }
            }
            .refreshable { await store.synchronize() }
            .task(id: dashboardRequest) {
                dashboardAggregation.load(dashboardRequest)
            }
            .task(id: store.activeSession?.isPaused) {
                await updateClockWhileTimerRuns()
            }
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .sheet(item: $activeSheet) { sheet in
                switch sheet.content {
                case .session(let session):
                    SessionSummarySheet(
                        store: store,
                        session: session,
                        otherSessions: allSessions
                    )
                        .presentationDetents([.medium, .large])
                case .day(let day):
                    DailyActivitySheet(
                        store: store,
                        sessions: allSessions,
                        day: day,
                        now: now,
                        continuationNamespace: continuationNamespace
                    )
                    .presentationDetents([.large])
                }
            }
            .alert("Delete activity intervals?", isPresented: $isTimelineDeleteConfirmationPresented) {
                Button("Delete", role: .destructive, action: deletePendingTimelineSessions)
                Button("Cancel", role: .cancel) {
                    timelineItemsPendingDeletion.removeAll()
                }
            } message: {
                Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
            }
            .onChange(of: period) { _ in
                selectedCategoryID = nil
                visibleTimelineItemCount = 10
                cancelTimelineSelection()
            }
            .onChange(of: customStart) { _ in
                selectedCategoryID = nil
                visibleTimelineItemCount = 10
                cancelTimelineSelection()
            }
            .onChange(of: customEnd) { _ in
                selectedCategoryID = nil
                visibleTimelineItemCount = 10
                cancelTimelineSelection()
            }
            .onChange(of: selectedCategoryID) { _ in
                visibleTimelineItemCount = 10
                cancelTimelineSelection()
            }
            .onChange(of: categoryTotals.map(\.category)) { categoryIDs in
                guard dashboardSnapshot?.isComplete == true else { return }
                if let selectedCategoryID, !categoryIDs.contains(selectedCategoryID) {
                    self.selectedCategoryID = nil
                }
            }
            .onChange(of: allSessions.map(\.id)) { _ in
                let visibleSessionIDs = Set(filteredSessions.map(\.id))
                selectedTimelineItemIDs = Set(selectedTimelineItemIDs.filter { itemID in
                    visibleSessionIDs.contains { itemID.hasPrefix("\($0)-") }
                })
                if selectedTimelineItemIDs.isEmpty {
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
            Text("\(categoryPercentage(item))% of tracked time")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerPalette.categoryColor(item.category))
            Text("\(categoryPeriodPercentage(item))% of total time")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func categoryPercentage(_ item: CategoryTotal) -> String {
        guard totalSeconds > 0 else { return "0.00" }
        return String(format: "%.2f", item.seconds / totalSeconds * 100)
    }

    private func categoryPeriodPercentage(_ item: CategoryTotal) -> String {
        guard periodSeconds > 0 else { return "0.00" }
        return String(format: "%.2f", item.seconds / periodSeconds * 100)
    }

    private func toggleCategorySelection(_ item: CategoryTotal) {
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedCategoryID = selectedCategoryID == item.category ? nil : item.category
        }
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
        (dashboardSnapshot?.timelineItemsByDay[day.start] ?? [])
            .filter {
                (selectedCategoryID == nil || $0.session.category == selectedCategoryID) &&
                    !store.pendingIntervalDeletionKeys.contains($0.deletionKey)
            }
            .sorted { $0.interval.start < $1.interval.start }
    }

    private func timelineRow(_ item: TimelineItem) -> some View {
        let start = item.interval.start
        let end = item.interval.end
        let crossesDate = !TrackerCalendar.calendar.isDate(start, inSameDayAs: end)

        return SwipeToDeleteRow(
            isEnabled: item.session.endedAt != nil && !isSelectingTimelineSessions,
            onDelete: {
                store.queueSessionIntervalDeletion([
                    SessionIntervalDeletion(
                        sessionID: item.session.id,
                        start: item.interval.start,
                        end: item.interval.end
                    )
                ])
            },
            onContinue: item.session.endedAt != nil && store.activeSession == nil
                ? {
                    store.continueCompletedSession(
                        item.session,
                        sourceGeometryID:
                            SessionContinuationGeometryID.timeTimeline(
                                itemID: item.id
                            )
                    )
                }
                : nil
        ) {
            HStack(alignment: .top, spacing: 12) {
                if isSelectingTimelineSessions {
                    Image(systemName: selectedTimelineItemIDs.contains(item.id)
                        ? "checkmark.circle.fill"
                        : "circle")
                        .foregroundStyle(
                            selectedTimelineItemIDs.contains(item.id)
                                ? TrackerTheme.accent
                                : Color.secondary
                        )
                }
                VStack(spacing: 3) {
                    Text(crossesDate
                        ? TrackerCalendar.formatActivityTimestamp(start)
                        : TrackerCalendar.formatClock(start))
                    Text(crossesDate
                        ? TrackerCalendar.formatActivityTimestamp(end)
                        : TrackerCalendar.formatClock(end))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.session.activityListTitle)
                        .font(.headline)
                        .lineLimit(2)
                        .foregroundStyle(.primary)
                        .matchedGeometryEffect(
                            id: SessionContinuationGeometryID.timeTimeline(
                                itemID: item.id
                            ),
                            in: continuationNamespace
                        )
                    Text(item.session.category)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text(TrackerCalendar.formatDuration(item.interval.duration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.primary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapOrLongPress(
                onTap: {
                    if isSelectingTimelineSessions {
                        if item.session.endedAt != nil {
                            toggleTimelineItemSelection(item.id)
                        }
                    } else {
                        activeSheet = .session(item.session)
                    }
                },
                onLongPress: {
                    guard item.session.endedAt != nil else { return }
                    isSelectingTimelineSessions = true
                    selectedTimelineItemIDs.insert(item.id)
                }
            )
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to view details. Touch and hold to select for deletion.")
        }
    }

    private func toggleTimelineItemSelection(_ itemID: String) {
        if selectedTimelineItemIDs.contains(itemID) {
            selectedTimelineItemIDs.remove(itemID)
            if selectedTimelineItemIDs.isEmpty {
                isSelectingTimelineSessions = false
            }
        } else {
            selectedTimelineItemIDs.insert(itemID)
        }
    }

    private func cancelTimelineSelection() {
        selectedTimelineItemIDs.removeAll()
        timelineItemsPendingDeletion.removeAll()
        isSelectingTimelineSessions = false
    }

    private func showMoreTimelineItems() {
        withAnimation(.easeInOut(duration: 0.18)) {
            visibleTimelineItemCount = min(
                visibleTimelineItemCount + 10,
                timelineItemCount
            )
        }
    }

    private func deletePendingTimelineSessions() {
        let intervals = selectedDays.flatMap { timelineItems(for: $0) }
            .filter { timelineItemsPendingDeletion.contains($0.id) }
            .map {
                SessionIntervalDeletion(
                    sessionID: $0.session.id,
                    start: $0.interval.start,
                    end: $0.interval.end
                )
            }
        store.queueSessionIntervalDeletion(intervals)
        selectedTimelineItemIDs.subtract(timelineItemsPendingDeletion)
        timelineItemsPendingDeletion.removeAll()
        if selectedTimelineItemIDs.isEmpty {
            isSelectingTimelineSessions = false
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
    @ObservedObject private var dashboardAggregation = DashboardAggregationStore.shared
    @Binding var period: DashboardPeriod
    @Binding var customStart: Date
    @Binding var customEnd: Date
    let continuationNamespace: Namespace.ID
    @State private var now = Date()
    @State private var selectedSliceID: String?
    @State private var presentedSheet: ProductivityDashboardSheet?
    @State private var selectedDetailDestination: ProductivityDetailDestination?
    @State private var isDetailPresented = false
    @State private var isDailyChartDetailPresented = false

    private var allSessions: [TrackedSession] {
        let currentSessions: [TrackedSession]
        if let activeSession = store.activeSession {
            currentSessions = store.sessionsForDisplay.filter { $0.id != activeSession.id } + [activeSession]
        } else {
            currentSessions = store.sessionsForDisplay
        }
        var seenIDs = Set<String>()
        return currentSessions.filter { seenIDs.insert($0.id).inserted }
    }

    var body: some View {
        let request = ProductivityDashboardRequest(
            period: period,
            customStart: customStart,
            customEnd: customEnd,
            sessions: allSessions,
            now: now
        )
        let snapshot = dashboardAggregation.snapshot.flatMap { cachedSnapshot in
            cachedSnapshot.request.rangeKey == request.rangeKey ? cachedSnapshot : nil
        }
        let days = snapshot?.days ?? []
        let classificationTotals = snapshot?.classificationTotals ?? []
        let distributionSlices = classificationTotals
            .filter { $0.seconds > 0 }
            .map { total in
                DonutSlice(
                    id: total.id,
                    name: total.classification.rawValue,
                    seconds: total.seconds,
                    color: total.classification.color
                )
            }
        let distributionDenominator = classificationTotals.reduce(0) { $0 + $1.seconds }
        let averageTrackedSeconds = days.isEmpty
            ? 0
            : distributionDenominator / Double(days.count)
        let selectedDistributionSlice = distributionSlices.first { $0.id == selectedSliceID }
        let selectedClassificationTotal = classificationTotals.first { $0.id == selectedSliceID }
        let productiveSeconds = classificationTotals.first {
            $0.classification == .productive
        }?.seconds ?? 0
        let productivityPercentage = distributionPercentage(
            productiveSeconds,
            of: distributionDenominator
        )
        let dailyChartClassification = selectedClassificationTotal?.classification ?? .productive
        let dailyChartSessions = snapshot?.sessionsInRange.filter {
            TrackedTimeClassification.forCategory($0.category) == dailyChartClassification
        } ?? []
        let dailyChartTotals =
            snapshot?.dailyTotalsByClassification[dailyChartClassification] ?? []
        let dailyChartFullRange: DateInterval? = {
            guard let firstDay = days.first, let lastDay = days.last else { return nil }
            return DateInterval(start: firstDay.start, end: lastDay.end)
        }()
        let periodSeconds = snapshot?.periodSeconds ?? 0
        let averageDailyTimeSummary: (
            secondsByClassification: [TrackedTimeClassification: TimeInterval],
            untrackedSeconds: TimeInterval,
            dayCount: Int
        )? = {
            guard !days.isEmpty else { return nil }
            let divisor = Double(days.count)
            let secondsByClassification = Dictionary(
                uniqueKeysWithValues: classificationTotals.map {
                    ($0.classification, $0.seconds / divisor)
                }
            )
            let untrackedSeconds = max(0, periodSeconds - distributionDenominator) / divisor
            return (
                secondsByClassification,
                untrackedSeconds,
                days.count
            )
        }()
        let distributionSignature = distributionSlices.map { "\($0.id):\($0.seconds)" }
        Form {
            Section {
                Picker("Date range", selection: $period) {
                    ForEach(DashboardPeriod.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .background(
                    TrackerTheme.cardSurface,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                if period == .custom {
                    DatePicker("From", selection: $customStart, displayedComponents: .date)
                        .tint(TrackerTheme.accent)
                    DatePicker("To", selection: $customEnd, displayedComponents: .date)
                        .tint(TrackerTheme.accent)
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(title: "Summary")
                    .listRowSeparator(.hidden)
                metricRow(
                    "Tracked time",
                    value: snapshot == nil
                        ? "Loading..."
                        : TrackerCalendar.formatDuration(distributionDenominator)
                )
                metricRow(
                    "Average tracked time",
                    value: snapshot == nil
                        ? "Loading..."
                        : TrackerCalendar.formatDuration(averageTrackedSeconds)
                )
                metricRow(
                    "Total time",
                    value: snapshot == nil
                        ? "Loading..."
                        : TrackerCalendar.formatDuration(periodSeconds)
                )
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(title: "Productivity")
                    .listRowSeparator(.hidden)
                VStack(spacing: 8) {
                    if snapshot == nil {
                        ProgressView("Calculating productivity...")
                            .frame(maxWidth: .infinity)
                    } else if distributionDenominator <= 0, snapshot?.isComplete == true {
                        TrackerEmptyState(
                            title: "No productive time",
                            symbol: "no-tracked-time",
                            description: "Your productive-time breakdown will appear here when activities are recorded."
                        )
                    } else if distributionDenominator <= 0 {
                        ProgressView(value: snapshot?.progress ?? 0) {
                            Text("Loading productivity totals…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        if let selectedDistributionSlice {
                            HStack(spacing: 16) {
                                distributionChart(
                                    slices: distributionSlices,
                                    percentageBase: distributionDenominator
                                )
                                    .frame(width: 142, height: 142)
                                selectedDistributionDetails(
                                    selectedDistributionSlice,
                                    distributionDenominator: distributionDenominator,
                                    periodSeconds: periodSeconds
                                )
                            }
                            .frame(maxWidth: .infinity, minHeight: 150)
                        } else {
                            distributionChart(
                                slices: distributionSlices,
                                percentageBase: distributionDenominator
                            )
                                .frame(height: 220)
                        }
                    }

                    ForEach(ProgressiveRowItem.indexed(classificationTotals)) { row in
                        let item = row.item
                        distributionRow(item)
                            .progressiveRowAppearance(index: row.index)
                    }

                    if let snapshot, !snapshot.isComplete, distributionDenominator > 0 {
                        ProgressView(value: snapshot.progress) {
                            Text("Loading productivity totals…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let selectedClassificationTotal {
                        Divider()
                            .padding(.vertical, 2)
                        classificationActivitiesSection(selectedClassificationTotal)
                    }
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(
                    title: "Daily \(dailyChartClassification.rawValue.lowercased()) time"
                )
                    .listRowSeparator(.hidden)
                if snapshot == nil || (dailyChartTotals.isEmpty && snapshot?.isComplete != true) {
                    ProgressView("Preparing daily chart...")
                        .frame(maxWidth: .infinity)
                } else if dailyChartTotals.isEmpty {
                    TrackerEmptyState(
                        title: "No \(dailyChartClassification.rawValue.lowercased()) time",
                        symbol: "chart.bar",
                        description:
                            "Daily \(dailyChartClassification.rawValue.lowercased()) activity will appear here when recorded."
                    )
                } else {
                    Button {
                        isDailyChartDetailPresented = true
                    } label: {
                        HStack {
                            Text("View detailed chart")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            Section {
                TrackerSectionHeader(title: "AVERAGE DAILY TIME")
                    .listRowSeparator(.hidden)
                if snapshot == nil {
                    ProgressView("Calculating averages...")
                } else if let averageDailyTimeSummary {
                    ForEach(TrackedTimeClassification.allCases, id: \.self) { classification in
                        let averageSeconds = averageDailyTimeSummary
                            .secondsByClassification[classification] ?? 0
                        Button {
                            let categoryTotalsForClassification = classificationTotals
                                .first { $0.classification == classification }?
                                .categories ?? []
                            let categoryAverages = categoryTotalsForClassification
                                .map {
                                    CategoryTotal(
                                        category: $0.category,
                                        seconds: $0.seconds / Double(averageDailyTimeSummary.dayCount)
                                    )
                                }
                            presentedSheet = .average(
                                classification: classification,
                                averageSeconds: averageSeconds,
                                dayCount: averageDailyTimeSummary.dayCount,
                                productivityPercentage: productivityPercentage,
                                categoryAverages: categoryAverages
                            )
                        } label: {
                            metricRow(
                                classification.rawValue,
                                value: TrackerCalendar.formatDuration(averageSeconds)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Show average time and activities for \(classification.rawValue).")
                    }
                    Button {
                        presentedSheet = .average(
                            classification: nil,
                            averageSeconds: averageDailyTimeSummary.untrackedSeconds,
                            dayCount: averageDailyTimeSummary.dayCount,
                            productivityPercentage: productivityPercentage,
                            categoryAverages: []
                        )
                    } label: {
                        metricRow(
                            "Untracked",
                            value: TrackerCalendar.formatDuration(averageDailyTimeSummary.untrackedSeconds)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Show details about untracked time.")
                    Text("\(averageDailyTimeSummary.dayCount) \(averageDailyTimeSummary.dayCount == 1 ? "day" : "days") included")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No days in this period.")
                        .foregroundStyle(.secondary)
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            if let nextOffset = store.sessionHistoryNextOffset {
                Section {
                    HistoryPageLoadingFooter(
                        pageKey: nextOffset,
                        title: "Loading more sessions…",
                        isLoading: store.isLoadingSessionHistory,
                        error: store.sessionHistoryLoadError,
                        loadMore: { await store.loadMoreSessionHistory() }
                    )
                }
                .trackerListSectionBackground(TrackerTheme.surface)
            }
        }
        .refreshable { await store.synchronize() }
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .navigationDestination(isPresented: $isDetailPresented) {
            if let selectedDetailDestination {
                detailPage(
                    title: selectedDetailDestination.title,
                    filter: selectedDetailDestination.filter,
                    selectedDays: days,
                    percentageBaseSeconds: selectedDetailDestination.percentageBaseSeconds
                        ?? productiveSeconds
                )
                .id(selectedDetailDestination.id)
            }
        }
        .navigationDestination(isPresented: $isDailyChartDetailPresented) {
            if let dailyChartFullRange {
                DailyTimeChartDetailView(
                    store: store,
                    totals: dailyChartTotals,
                    fullRange: dailyChartFullRange,
                    sessions: dailyChartSessions,
                    now: now,
                    continuationNamespace: continuationNamespace,
                    title: "Daily \(dailyChartClassification.rawValue.lowercased()) time",
                    summaryLabel: "\(dailyChartClassification.rawValue) time"
                )
            }
        }
        .environment(\.calendar, TrackerCalendar.calendar)
        .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
        .task(id: request) {
            dashboardAggregation.load(request)
        }
        .task(id: store.activeSession?.isPaused) {
            await updateClockWhileTimerRuns()
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .average(
                let classification,
                let averageSeconds,
                let dayCount,
                let productivityPercentage,
                let categoryAverages
            ):
                AverageDailyTimeDetailSheet(
                    classification: classification,
                    averageSeconds: averageSeconds,
                    dayCount: dayCount,
                    productivityPercentage: productivityPercentage,
                    categoryAverages: categoryAverages
                )
            }
        }
        .onChange(of: distributionSignature) { _ in
            if let selectedSliceID,
               distributionSlices.contains(where: { $0.id == selectedSliceID && $0.seconds > 0 }) {
                return
            }
            self.selectedSliceID = nil
        }
    }

    private func distributionChart(
        slices: [DonutSlice],
        percentageBase: TimeInterval
    ) -> some View {
        DonutDistributionChart(
            slices: slices,
            selectedID: $selectedSliceID,
            percentageBase: percentageBase
        )
    }

    private func distributionRow(_ item: ClassificationTotal) -> some View {
        Button {
            guard item.seconds > 0 else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSliceID = selectedSliceID == item.id ? nil : item.id
            }
        } label: {
            distributionRowLabel(item)
        }
        .buttonStyle(.plain)
    }

    private func distributionRowLabel(_ item: ClassificationTotal) -> some View {
        HStack {
            Circle()
                .fill(item.classification.color)
                .frame(width: 8, height: 8)
            Text(item.classification.rawValue)
            Spacer()
            Text(TrackerCalendar.formatDuration(item.seconds))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(item.classification.color)
            if selectedSliceID == item.id {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(TrackerTheme.accent)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func classificationActivitiesSection(
        _ classification: ClassificationTotal
    ) -> some View {
        VStack(spacing: 8) {
            Button {
                selectedDetailDestination = .classification(
                    classification.classification,
                    percentageBaseSeconds: classification.seconds
                )
                isDetailPresented = true
            } label: {
                HStack {
                    Text("\(classification.classification.rawValue.uppercased()) ACTIVITIES")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(classification.classification.color)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(
                "Show \(classification.classification.rawValue.lowercased()) activities, charts, and sessions."
            )

            if classification.categories.isEmpty {
                Text("No activities are available.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(ProgressiveRowItem.indexed(classification.categories)) { row in
                    let item = row.item
                    classificationActivityRow(
                        item,
                        classificationSeconds: classification.seconds
                    )
                    .progressiveRowAppearance(index: row.index)
                }
            }

        }
    }

    private func classificationActivityRow(
        _ item: CategoryTotal,
        classificationSeconds: TimeInterval
    ) -> some View {
        Button {
            selectedDetailDestination = .category(
                item.category,
                percentageBaseSeconds: classificationSeconds
            )
            isDetailPresented = true
        } label: {
            HStack {
                Circle()
                    .fill(TrackerPalette.categoryColor(item.category))
                    .frame(width: 8, height: 8)
                Text(item.category)
                    .foregroundStyle(.primary)
                Spacer()
                Text(TrackerCalendar.formatDuration(item.seconds))
                    .monospacedDigit()
                Text("\(classificationCategoryPercentage(item.seconds, in: classificationSeconds))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, alignment: .trailing)
            }
            .font(.subheadline)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(SubtleNavigationPressStyle())
    }

    private func classificationCategoryPercentage(
        _ seconds: TimeInterval,
        in classificationSeconds: TimeInterval
    ) -> String {
        guard classificationSeconds > 0 else { return "0.00" }
        return String(format: "%.2f", seconds / classificationSeconds * 100)
    }

    private func detailPage(
        title: String,
        filter: ProductivityDetailFilter,
        selectedDays: [DateInterval],
        percentageBaseSeconds: TimeInterval
    ) -> ProductivityDetailView {
        ProductivityDetailView(
            title: title,
            filter: filter,
            store: store,
            selectedDays: selectedDays,
            now: now,
            percentageBaseSeconds: percentageBaseSeconds,
            continuationNamespace: continuationNamespace
        )
    }

    private func selectedDistributionDetails(
        _ item: DonutSlice,
        distributionDenominator: TimeInterval,
        periodSeconds: TimeInterval
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TrackerCalendar.formatDuration(item.seconds))
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(distributionPercentage(item.seconds, of: distributionDenominator)) of tracked time")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(item.color)
            Text("\(distributionPeriodPercentage(item.seconds, periodSeconds: periodSeconds))% of total time")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func distributionPercentage(_ seconds: TimeInterval, of total: TimeInterval) -> String {
        guard total > 0 else { return "—" }
        return String(format: "%.2f%%", seconds / total * 100)
    }

    private func distributionPeriodPercentage(
        _ seconds: TimeInterval,
        periodSeconds: TimeInterval
    ) -> String {
        guard periodSeconds > 0 else { return "0.00" }
        return String(format: "%.2f", seconds / periodSeconds * 100)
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

private struct AverageDailyTimeDetailSheet: View {
    let classification: TrackedTimeClassification?
    let averageSeconds: TimeInterval
    let dayCount: Int
    let productivityPercentage: String
    let categoryAverages: [CategoryTotal]

    private var classificationName: String {
        classification?.rawValue ?? "Untracked"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TrackerSectionHeader(title: "SLEEP OVERVIEW")
                        .listRowSeparator(.hidden)
                    metricRow(
                        "\(classificationName) time",
                        value: TrackerCalendar.formatDuration(averageSeconds)
                    )
                    metricRow("Productivity percentage", value: productivityPercentage)
                    metricRow("Days included", value: "\(dayCount)")
                } header: {
                    TrackerSectionHeader(title: "Daily average")
                }

                if classification != nil {
                    Section {
                        if categoryAverages.isEmpty {
                            Text("No \(classificationName.lowercased()) activities were recorded in this period.")
                                .foregroundStyle(.secondary)
                        } else {
                            Chart(categoryAverages) { item in
                                BarMark(
                                    x: .value("Average time", item.seconds),
                                    y: .value("Activity", item.category)
                                )
                                .foregroundStyle(TrackerPalette.categoryColor(item.category))
                            }
                            .chartXScale(
                                domain: 0...max(1, categoryAverages.map(\.seconds).max() ?? 0)
                            )
                            .chartXAxis {
                                AxisMarks { value in
                                    AxisValueLabel {
                                        if let seconds = value.as(Double.self) {
                                            Text(TimerClockFormatter.hoursAndMinutes(from: seconds))
                                        }
                                    }
                                }
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .frame(height: CGFloat(max(1, categoryAverages.count) * 56 + 24))

                            ForEach(ProgressiveRowItem.indexed(categoryAverages)) { row in
                                let item = row.item
                                HStack {
                                    Circle()
                                        .fill(TrackerPalette.categoryColor(item.category))
                                        .frame(width: 8, height: 8)
                                    Text(item.category)
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.seconds))
                                        .monospacedDigit()
                                    Text("\(percentageOfAverage(item.seconds))%")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(minWidth: 48, alignment: .trailing)
                                }
                                .font(.subheadline)
                                .progressiveRowAppearance(index: row.index)
                            }
                        }
                    } header: {
                        TrackerSectionHeader(title: "Average by activity")
                    }
                } else {
                    Section {
                        Text("Untracked time is the part of the selected period without a saved activity.")
                            .foregroundStyle(.secondary)
                    } header: {
                        TrackerSectionHeader(title: "About untracked time")
                    }
                }
            }
            .navigationTitle("Average daily")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }

    private func percentageOfAverage(_ seconds: TimeInterval) -> String {
        guard averageSeconds > 0 else { return "0.00" }
        return String(format: "%.2f", seconds / averageSeconds * 100)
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
}

private enum ProductivityDetailFilter {
    case classification(TrackedTimeClassification)
    case category(String)

    func includes(_ category: String) -> Bool {
        switch self {
        case .classification(let classification):
            return TrackedTimeClassification.forCategory(category) == classification
        case .category(let selectedCategory):
            return category.caseInsensitiveCompare(selectedCategory) == .orderedSame
        }
    }

    var color: Color {
        switch self {
        case .classification(let classification):
            return classification.color
        case .category(let category):
            return TrackerPalette.categoryColor(category)
        }
    }

    var isClassification: Bool {
        if case .classification = self {
            return true
        }
        return false
    }

    var classification: TrackedTimeClassification? {
        if case .classification(let classification) = self {
            return classification
        }
        return nil
    }

    var percentageLabel: String {
        if let classification {
            return "Percentage of \(classification.rawValue.lowercased()) time"
        }
        return "Percentage of productive time"
    }
}

private enum ProductivityDetailDestination {
    case classification(
        TrackedTimeClassification,
        percentageBaseSeconds: TimeInterval
    )
    case category(String, percentageBaseSeconds: TimeInterval)

    var title: String {
        switch self {
        case .classification(let classification, _):
            return classification.rawValue
        case .category(let category, _):
            return category
        }
    }

    var filter: ProductivityDetailFilter {
        switch self {
        case .classification(let classification, _):
            return .classification(classification)
        case .category(let category, _):
            return .category(category)
        }
    }

    var percentageBaseSeconds: TimeInterval {
        switch self {
        case .classification(_, let seconds), .category(_, let seconds):
            return seconds
        }
    }

    var id: String {
        switch self {
        case .classification(let classification, _):
            return "classification-\(classification.rawValue)"
        case .category(let category, _):
            return "category-\(category)"
        }
    }
}

private struct ProductivitySessionRecord: Identifiable {
    let session: TrackedSession
    let secondsByDay: [TimeInterval]

    var id: String { session.id }
    var seconds: TimeInterval { secondsByDay.reduce(0, +) }
}

private struct ProductivityDetailView: View {
    let title: String
    let filter: ProductivityDetailFilter
    @ObservedObject var store: TimerStore
    let selectedDays: [DateInterval]
    let now: Date
    let percentageBaseSeconds: TimeInterval
    let continuationNamespace: Namespace.ID

    @State private var selectedSession: TrackedSession?
    @State private var isSelectingSessions = false
    @State private var selectedSessionIDs = Set<String>()
    @State private var pendingDeletionIDs = Set<String>()
    @State private var isDeleteConfirmationPresented = false
    @State private var selectedDailyDetail: DateInterval?
    @State private var isDailyDetailPresented = false
    @State private var selectedCategoryID: String?

    private var sessions: [TrackedSession] {
        let currentSessions: [TrackedSession]
        if let activeSession = store.activeSession {
            currentSessions = store.sessionsForDisplay.filter { $0.id != activeSession.id } + [activeSession]
        } else {
            currentSessions = store.sessionsForDisplay
        }
        var seenIDs = Set<String>()
        return currentSessions.filter { seenIDs.insert($0.id).inserted }
    }

    private var sessionRecords: [ProductivitySessionRecord] {
        var seenIDs = Set<String>()
        return sessions.compactMap { session in
            guard filter.includes(session.category),
                  seenIDs.insert(session.id).inserted else {
                return nil
            }
            let secondsByDay = selectedDays.map {
                TrackerCalendar.seconds(for: session, in: $0, now: now)
            }
            guard secondsByDay.contains(where: { $0 > 0 }) else { return nil }
            return ProductivitySessionRecord(session: session, secondsByDay: secondsByDay)
        }
        .sorted { $0.session.startedAt > $1.session.startedAt }
    }

    private var classificationCategories: [String] {
        guard let classification = filter.classification else { return [] }
        let configuredCategories: [String]
        switch classification {
        case .productive:
            configuredCategories = store.productiveCategories
        case .unproductive:
            configuredCategories = store.unproductiveCategories
        case .personal:
            configuredCategories = store.personalCategories
        case .sleep:
            configuredCategories = ["Sleep"]
        }
        var names = configuredCategories
        for record in sessionRecords
        where TrackedTimeClassification.forCategory(record.session.category) == classification {
            if !names.contains(where: {
                $0.caseInsensitiveCompare(record.session.category) == .orderedSame
            }) {
                names.append(record.session.category)
            }
        }
        return names
    }

    private var classificationCategoryTotals: [CategoryTotal] {
        classificationCategories.map { category in
            CategoryTotal(
                category: category,
                seconds: sessionRecords
                    .filter {
                        $0.session.category.caseInsensitiveCompare(category) == .orderedSame
                    }
                    .reduce(0) { $0 + $1.seconds }
            )
        }
        .sorted { $0.seconds > $1.seconds }
    }

    private var selectedCategoryTotal: CategoryTotal? {
        classificationCategoryTotals.first { $0.category == selectedCategoryID }
    }

    private var totalSeconds: TimeInterval {
        sessionRecords.reduce(0) { $0 + $1.seconds }
    }

    private var percentageOfBaseTime: String {
        guard percentageBaseSeconds > 0 else { return "0.00%" }
        return String(format: "%.2f%%", totalSeconds / percentageBaseSeconds * 100)
    }

    private var averageSessionDuration: TimeInterval {
        guard !sessionRecords.isEmpty else { return 0 }
        return sessionRecords.reduce(0) { $0 + $1.session.duration } /
            Double(sessionRecords.count)
    }

    private var longestSessionDuration: TimeInterval {
        sessionRecords.map(\.session.duration).max() ?? 0
    }

    private var dailyTotals: [DayTotal] {
        selectedDays.enumerated().map { index, day in
            let seconds = sessionRecords.reduce(0) {
                $0 + $1.secondsByDay[index]
            }
            return DayTotal(day: day, seconds: seconds, dominantCategory: title)
        }
    }

    private var dailyChartFullRange: DateInterval? {
        guard let firstDay = selectedDays.first, let lastDay = selectedDays.last else { return nil }
        return DateInterval(start: firstDay.start, end: lastDay.end)
    }

    var body: some View {
        Form {
            Section {
                metricRow("Total \(title.lowercased()) time", value: TrackerCalendar.formatDuration(totalSeconds))
                metricRow(filter.percentageLabel, value: percentageOfBaseTime)
                metricRow("Number of sessions", value: "\(sessionRecords.count)")
                metricRow(
                    "Average session duration",
                    value: TrackerCalendar.formatDuration(averageSessionDuration)
                )
                metricRow(
                    "Longest session",
                    value: TrackerCalendar.formatDuration(longestSessionDuration)
                )
            } header: {
                TrackerSectionHeader(title: "\(title) summary")
            }

            if filter.isClassification {
                Section {
                    if classificationCategoryTotals.isEmpty {
                        Text("No activities are available.")
                            .foregroundStyle(.secondary)
                    } else {
                        if classificationCategoryTotals.contains(where: { $0.seconds > 0 }) {
                            Chart(classificationCategoryTotals) { item in
                                BarMark(
                                    x: .value("Duration", item.seconds),
                                    y: .value("Activity", item.category)
                                )
                                .foregroundStyle(
                                    TrackerPalette.categoryColor(item.category)
                                        .opacity(
                                            selectedCategoryID == nil ||
                                                selectedCategoryID == item.category ? 1 : 0.35
                                        )
                                )
                            }
                            .chartOverlay { proxy in
                                GeometryReader { geometry in
                                    let plotFrame = chartPlotFrame(
                                        proxy: proxy,
                                        geometry: geometry
                                    )
                                    Rectangle()
                                        .fill(.clear)
                                        .contentShape(Rectangle())
                                        .simultaneousGesture(
                                            SpatialTapGesture().onEnded { tap in
                                                let plotY = tap.location.y - plotFrame.minY
                                                guard plotFrame.height > 0,
                                                      plotY >= 0,
                                                      plotY <= plotFrame.height,
                                                      let category = proxy.value(
                                                        atY: plotY,
                                                        as: String.self
                                                      ),
                                                      classificationCategoryTotals.contains(where: {
                                                          $0.category == category
                                                      }) else {
                                                    return
                                                }
                                                withAnimation(.easeInOut(duration: 0.18)) {
                                                    selectedCategoryID =
                                                        selectedCategoryID == category
                                                            ? nil
                                                            : category
                                                }
                                            }
                                        )
                                }
                            }
                            .chartXScale(
                                domain: 0...max(1, classificationCategoryTotals.map(\.seconds).max() ?? 0)
                            )
                            .chartXAxis {
                                AxisMarks { value in
                                    AxisValueLabel {
                                        if let seconds = value.as(Double.self) {
                                            Text(TimerClockFormatter.hoursAndMinutes(from: seconds))
                                        }
                                    }
                                }
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .frame(height: CGFloat(max(1, classificationCategoryTotals.count) * 56 + 24))
                            if let selectedCategoryTotal {
                                HStack {
                                    Text(selectedCategoryTotal.category)
                                        .foregroundStyle(
                                            TrackerPalette.categoryColor(selectedCategoryTotal.category)
                                        )
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(selectedCategoryTotal.seconds))
                                        .monospacedDigit()
                                }
                                .font(.subheadline.weight(.semibold))
                            }
                        } else {
                            TrackerEmptyState(
                                title: "No activity",
                                symbol: "chart.bar",
                                description: "There is no activity in this date range."
                            )
                        }

                        ForEach(ProgressiveRowItem.indexed(classificationCategoryTotals)) { row in
                            let item = row.item
                            NavigationLink {
                                detailPage(
                                    title: item.category,
                                    filter: .category(item.category),
                                    percentageBaseSeconds: percentageBaseSeconds
                                )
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
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(SubtleNavigationPressStyle())
                            .progressiveRowAppearance(index: row.index)
                        }
                    }
                } header: {
                    TrackerSectionHeader(title: "\(title) breakdown")
                }
            } else {
                Section {
                    if sessionRecords.isEmpty {
                        TrackerEmptyState(
                            title: "No activity",
                            symbol: "chart.bar",
                            description: "There is no \(title.lowercased()) activity in this date range."
                        )
                    } else if let dailyChartFullRange {
                        DailyTimeChartView(
                            totals: dailyTotals,
                            fullRange: dailyChartFullRange,
                            chartHeight: 190,
                            barColor: filter.color,
                            onSelectDay: showDailyDetail(for:)
                        )

                        ForEach(ProgressiveRowItem.indexed(Array(dailyTotals.reversed()))) { row in
                            let item = row.item
                            Button {
                                showDailyDetail(for: item.day.start)
                            } label: {
                                HStack {
                                    Text(TrackerCalendar.formatDay(item.day.start))
                                    Spacer()
                                    Text(TrackerCalendar.formatDuration(item.seconds))
                                        .fontWeight(.semibold)
                                        .monospacedDigit()
                                        .foregroundStyle(filter.color)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .padding(.leading, 4)
                                }
                                .contentShape(Rectangle())
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                            .progressiveRowAppearance(index: row.index)
                        }
                    }
                } header: {
                    TrackerSectionHeader(title: "\(title) activity timeline")
                }
            }

            Section {
                if sessionRecords.isEmpty {
                    TrackerEmptyState(
                        title: "No sessions",
                        symbol: "clock",
                        description: "There are no \(title.lowercased()) sessions in this date range."
                    )
                } else {
                    ForEach(ProgressiveRowItem.indexed(sessionRecords)) { row in
                        let record = row.item
                        sessionRow(record)
                            .progressiveRowAppearance(index: row.index)
                    }
                }
            } header: {
                TrackerSectionHeader(title: "All \(title.lowercased()) sessions")
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if store.isSessionDeletionUndoAvailable {
                    SessionDeletionUndoBar(store: store)
                }
                if isSelectingSessions {
                    SessionSelectionBar(selectedCount: selectedSessionIDs.count) {
                        pendingDeletionIDs = selectedSessionIDs
                        isDeleteConfirmationPresented = true
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $isDailyDetailPresented) {
            if let selectedDailyDetail {
                DailyTimeDetailView(
                    store: store,
                    day: selectedDailyDetail,
                    sessions: sessionRecords.map(\.session),
                    now: now,
                    summaryLabel: "\(title) time",
                    continuationNamespace: continuationNamespace
                )
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSelectingSessions {
                    Button("Cancel", action: cancelSessionSelection)
                }
            }
        }
        .sheet(item: $selectedSession) { session in
            SessionSummarySheet(
                store: store,
                session: session,
                otherSessions: sessions
            )
                .presentationDetents([.medium, .large])
        }
        .alert("Delete sessions?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive, action: deletePendingSessions)
            Button("Cancel", role: .cancel) {
                pendingDeletionIDs.removeAll()
            }
        } message: {
            Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
        }
        .onChange(of: sessionRecords.map(\.id)) { sessionIDs in
            selectedSessionIDs.formIntersection(Set(sessionIDs))
            if selectedSessionIDs.isEmpty {
                isSelectingSessions = false
            }
        }
        .onDisappear(perform: cancelSessionSelection)
    }

    private func metricRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func sessionRow(_ record: ProductivitySessionRecord) -> some View {
        let session = record.session
        let end = session.endedAt ?? now
        let crossesDate = !TrackerCalendar.calendar.isDate(session.startedAt, inSameDayAs: end)
        let isDeletable = session.endedAt != nil
        return SwipeToDeleteRow(
            isEnabled: isDeletable && !isSelectingSessions,
            onDelete: {
                queueSessionDeletion([session.id])
            },
            onContinue: isDeletable && store.activeSession == nil
                ? {
                    store.continueCompletedSession(
                        session,
                        sourceGeometryID:
                            SessionContinuationGeometryID.timeProductivity(
                                sessionID: session.id
                            )
                    )
                }
                : nil
        ) {
            HStack(alignment: .top, spacing: 12) {
                if isSelectingSessions {
                    Image(systemName: selectedSessionIDs.contains(session.id)
                        ? "checkmark.circle.fill"
                        : "circle")
                        .foregroundStyle(
                            selectedSessionIDs.contains(session.id)
                                ? TrackerTheme.accent
                                : Color.secondary
                        )
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 3) {
                            Text(crossesDate
                                ? TrackerCalendar.formatActivityTimestamp(session.startedAt)
                                : TrackerCalendar.formatClock(session.startedAt))
                            Text(crossesDate
                                ? TrackerCalendar.formatActivityTimestamp(end)
                                : TrackerCalendar.formatClock(end))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.activityListTitle)
                                .font(.headline)
                                .lineLimit(2)
                                .matchedGeometryEffect(
                                    id: SessionContinuationGeometryID.timeProductivity(
                                        sessionID: session.id
                                    ),
                                    in: continuationNamespace
                                )
                            Text(session.category)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text(TrackerCalendar.formatDuration(session.duration))
                            .font(.caption.monospacedDigit())
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapOrLongPress(
                        onTap: {
                            if isSelectingSessions {
                                if isDeletable {
                                    toggleSessionSelection(session.id)
                                }
                            } else {
                                selectedSession = session
                            }
                        },
                        onLongPress: {
                            guard isDeletable else { return }
                            isSelectingSessions = true
                            selectedSessionIDs.insert(session.id)
                        }
                    )
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tap to view details. Swipe right to continue. Touch and hold to select for deletion.")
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

    private func cancelSessionSelection() {
        selectedSessionIDs.removeAll()
        pendingDeletionIDs.removeAll()
        isSelectingSessions = false
    }

    private func deletePendingSessions() {
        queueSessionDeletion(pendingDeletionIDs)
    }

    private func queueSessionDeletion(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty else { return }
        store.queueSessionDeletion(sessionIDs)
        selectedSessionIDs.subtract(sessionIDs)
        pendingDeletionIDs.removeAll()
        if selectedSessionIDs.isEmpty {
            isSelectingSessions = false
        }
    }

    private func showDailyDetail(for date: Date) {
        guard let day = dailyTotals.first(where: {
            TrackerCalendar.calendar.isDate($0.day.start, inSameDayAs: date)
        })?.day else { return }
        selectedDailyDetail = day
        isDailyDetailPresented = true
    }

    private func detailPage(
        title: String,
        filter: ProductivityDetailFilter,
        percentageBaseSeconds: TimeInterval? = nil
    ) -> ProductivityDetailView {
        ProductivityDetailView(
            title: title,
            filter: filter,
            store: store,
            selectedDays: selectedDays,
            now: now,
            percentageBaseSeconds: percentageBaseSeconds ?? self.percentageBaseSeconds,
            continuationNamespace: continuationNamespace
        )
    }
}

private struct SubtleNavigationPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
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
    let continuationNamespace: Namespace.ID
    @State private var selectedPage = AnalyticsDashboardPage.sleep
    @State private var now = Date()
    @State private var selectedSleepEntryID: String?
    @State private var isSleepChartDetailPresented = false
    @State private var activeSleepDetail: SleepDetail?
    @State private var isSelectingSleepSessions = false
    @State private var selectedSleepSessionIDs = Set<String>()
    @State private var pendingSleepDeletionIDs = Set<String>()
    @State private var isSleepDeleteConfirmationPresented = false

    private var sleepLoadKey: String {
        [
            selectedPage.rawValue,
            period.rawValue,
            String(customStart.timeIntervalSince1970),
            String(customEnd.timeIntervalSince1970)
        ].joined(separator: "|")
    }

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

    private var sleepChartFullRange: DateInterval? {
        guard let firstDay = selectedDays.first, let lastDay = selectedDays.last else { return nil }
        return DateInterval(start: firstDay.start, end: lastDay.end)
    }

    private var allSessions: [TrackedSession] {
        guard let activeSession = store.activeSession else {
            return store.sessionsForDisplay
        }
        return store.sessionsForDisplay.filter { $0.id != activeSession.id } + [activeSession]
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
        return entries.filter { !store.pendingSessionDeletionIDs.contains($0.id) }
    }

    private var sleepHistoryEntries: [SleepEntry] {
        guard let firstDay = selectedDays.first,
              let lastDay = selectedDays.last else {
            return []
        }
        return sleepEntries
            .filter { $0.wakeUp >= firstDay.start && $0.wakeUp < lastDay.end }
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

    private var analyticsPageSwitcher: some View {
        HStack(spacing: 4) {
            ForEach(AnalyticsDashboardPage.allCases) { page in
                let isSelected = selectedPage == page
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedPage = page
                    }
                } label: {
                    Text(page.rawValue)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(TrackerTheme.accent)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(width: 280)
        .background(TrackerTheme.cardSurface, in: Capsule())
        .overlay {
            Capsule()
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        }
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
                        customEnd: $customEnd,
                        continuationNamespace: continuationNamespace
                    )
                }
            }
            .navigationTitle("")
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isSelectingSleepSessions {
                    HStack {
                        Spacer()
                        analyticsPageSwitcher
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                }
            }
            .navigationDestination(isPresented: $isSleepChartDetailPresented) {
                if let sleepChartFullRange {
                    SleepHistoryChartDetailView(
                        days: sleepDays,
                        fullRange: sleepChartFullRange,
                        onSelectDay: { date in selectSleepDay(on: date) }
                    )
                } else {
                    TrackerEmptyState(
                        title: "No sleep records",
                        symbol: "bed.double",
                        description: "There are no sleep records in this date range."
                    )
                    .navigationTitle("Sleep history")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if store.isSessionDeletionUndoAvailable {
                        SessionDeletionUndoBar(store: store)
                    }
                    if selectedPage == .sleep && isSelectingSleepSessions {
                        SessionSelectionBar(selectedCount: selectedSleepSessionIDs.count) {
                            pendingSleepDeletionIDs = selectedSleepSessionIDs
                            isSleepDeleteConfirmationPresented = true
                        }
                    }
                }
            }
            .toolbar {
                if isSelectingSleepSessions {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cancel", action: cancelSleepSessionSelection)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.pendingSessionDeletionIDs)
            .animation(.easeInOut(duration: 0.18), value: store.isSessionDeletionUndoAvailable)
            .environment(\.calendar, TrackerCalendar.calendar)
            .environment(\.timeZone, TrackerCalendar.calendar.timeZone)
            .task(id: store.activeSession?.id) {
                await updateClockWhileTimerRuns()
            }
            .task(id: sleepLoadKey) {
                guard selectedPage == .sleep else { return }
                await store.loadSleepHistoryIfNeeded()
            }
            .sheet(item: $activeSleepDetail) { detail in
                SleepDetailSheet(detail: detail)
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
                Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
            }
            .onChange(of: selectedPage) { page in
                cancelSleepSessionSelection()
                if page == .productivity {
                    Task { await store.loadTimeHistoryIfNeeded() }
                } else {
                    Task { await store.loadSleepHistoryIfNeeded() }
                }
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
                    .background(
                        TrackerTheme.cardSurface,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    if period == .custom {
                        DatePicker("From", selection: $customStart, displayedComponents: .date)
                            .tint(TrackerTheme.accent)
                        DatePicker("To", selection: $customEnd, displayedComponents: .date)
                            .tint(TrackerTheme.accent)
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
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
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
                    TrackerSectionHeader(title: "SLEEP HISTORY")
                        .listRowSeparator(.hidden)
                    if sleepHistoryEntries.isEmpty {
                        if store.isLoadingSleepHistory {
                            ProgressView("Loading sleep history…")
                        } else {
                            TrackerEmptyState(
                                title: "No sleep records",
                                symbol: "bed.double",
                                description: "Your saved sleep history will appear here."
                            )
                        }
                    } else {
                        Button {
                            isSleepChartDetailPresented = true
                        } label: {
                            HStack {
                                Text("View detailed chart")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listRowBackground(TrackerTheme.surface)
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
                    TrackerSectionHeader(title: "RECENT SLEEP RECORDS")
                        .listRowSeparator(.hidden)
                    if sleepHistoryEntries.isEmpty {
                        if store.isLoadingSleepHistory {
                            ProgressView("Loading sleep history…")
                        } else {
                            Text("Your saved sleep history will appear here.")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        ForEach(ProgressiveRowItem.indexed(sleepHistoryEntries)) { row in
                            let entry = row.item
                            sleepRecordRow(entry)
                                .progressiveRowAppearance(index: row.index)
                        }
                    }
                }
                .listRowBackground(TrackerTheme.surface)
                .trackerListSectionBackground(TrackerTheme.surface)

                if let sleepHistoryLoadError = store.sleepHistoryLoadError,
                   store.sleepHistoryNextOffset == nil {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(
                                sleepHistoryLoadError,
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .foregroundStyle(.orange)
                            Button("Retry") {
                                Task { await store.loadSleepHistoryIfNeeded() }
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }
                if let nextOffset = store.sleepHistoryNextOffset {
                    Section {
                        HistoryPageLoadingFooter(
                            pageKey: nextOffset,
                            title: "Loading more sleep records…",
                            isLoading: store.isLoadingSleepHistory,
                            error: store.sleepHistoryLoadError,
                            loadMore: { await store.loadMoreSleepHistory() }
                        )
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }
        }
        .refreshable { await store.synchronize() }
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
    }

    private func sleepRecordRow(_ entry: SleepEntry) -> some View {
        let sessionIDs = deletableSleepSessionIDs(for: entry)
        let isSelectedForDeletion = !sessionIDs.isDisjoint(with: selectedSleepSessionIDs)
        return SwipeToDeleteRow(
            isEnabled: !sessionIDs.isEmpty && !isSelectingSleepSessions,
            onDelete: {
                deleteSleepSessions(sessionIDs)
            }
        ) {
            HStack(alignment: .top, spacing: 12) {
                if isSelectingSleepSessions {
                    Image(systemName: isSelectedForDeletion ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelectedForDeletion ? TrackerTheme.accent : Color.secondary)
                }
                VStack(spacing: 3) {
                    Text(TrackerCalendar.formatClock(entry.sleepStart))
                    Text(TrackerCalendar.formatClock(entry.wakeUp))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(TrackerCalendar.formatSleepRecordDay(entry.wakeUp))
                        .font(.headline)
                        .lineLimit(2)
                    Text("Sleep")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text(TrackerCalendar.formatDuration(entry.duration))
                    .font(.caption.monospacedDigit())
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapOrLongPress(
                onTap: {
                    if isSelectingSleepSessions {
                        toggleSleepSessionSelection(sessionIDs)
                    } else {
                        selectSleepEntry(entry)
                    }
                },
                onLongPress: {
                    guard !sessionIDs.isEmpty else { return }
                    isSelectingSleepSessions = true
                    selectedSleepSessionIDs.formUnion(sessionIDs)
                }
            )
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to inspect. Touch and hold to select for deletion.")
        }
    }

    private func deletableSleepSessionIDs(for entry: SleepEntry) -> Set<String> {
        return Set(store.sessionsForDisplay.compactMap { session in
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
        guard !sessionIDs.isEmpty else { return }
        store.queueSessionDeletion(sessionIDs)
        selectedSleepSessionIDs.subtract(sessionIDs)
        pendingSleepDeletionIDs.removeAll()
        clearSleepSelection()
        if selectedSleepSessionIDs.isEmpty {
            isSelectingSleepSessions = false
        }
    }

    private func morningRoutine(after wakeUp: Date) -> MorningRoutineSummary {
        MorningRoutineResolver.resolve(after: wakeUp, sessions: allSessions, now: Date())
    }

    private func selectSleepDay(on date: Date) {
        guard let day = sleepDays.first(where: {
            TrackerCalendar.calendar.isDate($0.date, inSameDayAs: date)
        }) else { return }
        selectSleepDay(day)
    }

    private func selectSleepEntry(_ entry: SleepEntry) {
        guard sleepHistoryEntries.contains(where: { $0.id == entry.id }) else { return }
        selectedSleepEntryID = entry.id
        activeSleepDetail = SleepDetail(
            id: entry.id,
            wakeUp: entry.wakeUp,
            duration: entry.duration,
            routine: morningRoutine(after: entry.wakeUp)
        )
    }

    private func selectSleepDay(_ day: SleepDay) {
        guard let entry = day.entries.max(by: { $0.wakeUp < $1.wakeUp }) else { return }
        selectedSleepEntryID = entry.id
        activeSleepDetail = SleepDetail(
            id: day.id,
            wakeUp: day.wakeUp,
            duration: day.duration,
            routine: morningRoutine(after: day.wakeUp)
        )
    }

    private func clearSleepSelection() {
        selectedSleepEntryID = nil
        activeSleepDetail = nil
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

private struct ProgressiveCountLabel: View {
    let value: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedValue = 0

    var body: some View {
        Text("\(displayedValue)")
            .task(id: value) {
                guard displayedValue != value else { return }
                guard !reduceMotion else {
                    displayedValue = value
                    return
                }

                let startValue = displayedValue
                let difference = value - startValue
                let steps = min(abs(difference), 24)
                for step in 1...steps {
                    do {
                        try await Task.sleep(nanoseconds: 16_666_667)
                    } catch {
                        return
                    }
                    guard !Task.isCancelled else { return }
                    let progress = Double(step) / Double(steps)
                    displayedValue =
                        startValue + Int((Double(difference) * progress).rounded())
                }
            }
    }
}

struct TrackerSettingsView: View {
    @ObservedObject var store: TimerStore
    @ScaledMetric(relativeTo: .title3) private var title3Size: CGFloat = 16
    @ScaledMetric(relativeTo: .headline) private var headlineSize: CGFloat = 13.6
    @ScaledMetric(relativeTo: .subheadline) private var subheadlineSize: CGFloat = 12
    @ScaledMetric(relativeTo: .title2) private var title2Size: CGFloat = 17.6

    private let settingsScale: CGFloat = 0.8

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18 * settingsScale) {
                    settingsCard {
                        HStack(alignment: .top, spacing: 14 * settingsScale) {
                            Image(systemName: "tablecells")
                                .font(.system(size: 26 * settingsScale, weight: .semibold))
                                .foregroundStyle(.green)
                                .frame(width: 48 * settingsScale, height: 48 * settingsScale)
                                .background(Color.green.opacity(0.16), in: RoundedRectangle(cornerRadius: 12 * settingsScale))

                            VStack(alignment: .leading, spacing: 4 * settingsScale) {
                                Text("Google Sheets Sync")
                                    .font(.system(size: title3Size, weight: .bold))
                                Text("Automatically syncs after changes and checks for updates while Axiom is open.")
                                    .font(.system(size: subheadlineSize))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Divider()

                        if store.isSignedIn {
                            HStack(alignment: .top, spacing: 14 * settingsScale) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: title2Size))
                                    .foregroundStyle(.green)
                                    .frame(width: 48 * settingsScale, height: 48 * settingsScale)
                                    .background(Color.green.opacity(0.16), in: Circle())

                                VStack(alignment: .leading, spacing: 4 * settingsScale) {
                                    Text(store.accountEmail ?? "Signed in with Google")
                                        .font(.system(size: headlineSize, weight: .semibold))
                                    Text(store.syncMessage)
                                        .font(.system(size: subheadlineSize))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(4)
                                }
                            }

                            Divider()

                            settingsAction(
                                title: "Sync now",
                                systemImage: "arrow.clockwise",
                                foreground: .green
                            ) {
                                Task { await store.synchronize() }
                            }

                            Divider()

                            settingsAction(
                                title: "Sign out",
                                systemImage: "rectangle.portrait.and.arrow.right",
                                foreground: .red
                            ) {
                                store.signOut()
                            }
                        } else {
                            Text("Sign in with the Google account that owns this tracker.")
                                .font(.system(size: subheadlineSize))
                                .foregroundStyle(.secondary)

                            Button("Sign in with Google") {
                                store.signIn()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }

                        Divider()

                        NavigationLink {
                            RecentlyDeletedView(store: store)
                        } label: {
                            HStack(alignment: .center, spacing: 14 * settingsScale) {
                                Image(systemName: "trash")
                                    .font(.system(size: 26 * settingsScale, weight: .regular))
                                    .foregroundStyle(.red)
                                    .frame(width: 48 * settingsScale, height: 48 * settingsScale)

                                VStack(alignment: .leading, spacing: 4 * settingsScale) {
                                    Text("Recently Deleted")
                                        .font(.system(size: headlineSize, weight: .semibold))
                                    Text("View and restore deleted sessions.")
                                        .font(.system(size: subheadlineSize))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8 * settingsScale)
                                ProgressiveCountLabel(
                                    value: store.recentlyDeletedTotalCount
                                )
                                    .font(.system(size: headlineSize, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.red)
                                    .frame(width: 42 * settingsScale, height: 42 * settingsScale)
                                    .background(Color.red.opacity(0.16), in: Circle())
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    settingsCard {
                        HStack(alignment: .top, spacing: 14 * settingsScale) {
                            Image(systemName: "info.circle")
                                .font(.system(size: title2Size))
                                .foregroundStyle(.secondary)

                            VStack(alignment: .leading, spacing: 10 * settingsScale) {
                                Text("How sync works")
                                    .font(.system(size: title3Size, weight: .bold))
                                Text("Timer actions sync to Google Sheets when saved. While Axiom is open, the active duration refreshes about every minute; while it is closed, Apps Script refreshes the saved duration about every 10 minutes. Changes still waiting on your iPhone sync when you next open Axiom.")
                                    .font(.system(size: subheadlineSize))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16 * settingsScale)
                .padding(.top, 12 * settingsScale)
                .padding(.bottom, 24 * settingsScale)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .refreshable { await store.synchronize() }
            .onAppear {
                Task { await store.loadRecentlyDeletedSessions() }
            }
        }
    }

    @ViewBuilder
    private func settingsCard<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 16 * settingsScale) {
            content()
        }
        .padding(20 * settingsScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TrackerTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20 * settingsScale, style: .continuous))
    }

    private func settingsAction(
        title: String,
        systemImage: String,
        foreground: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14 * settingsScale) {
                Image(systemName: systemImage)
                    .font(.system(size: title2Size))
                    .foregroundStyle(foreground)
                    .frame(width: 48 * settingsScale, height: 48 * settingsScale)
                Text(title)
                    .font(.system(size: headlineSize, weight: .semibold))
                    .foregroundStyle(foreground)
                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
