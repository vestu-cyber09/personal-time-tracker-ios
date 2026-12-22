import Charts
import SwiftUI

private struct DeletedDayCount: Identifiable {
    let id: String
    let date: Date
    let count: Int
}

private struct DeletedCategoryCount: Identifiable {
    let category: String
    let count: Int
    var id: String { category }
}

private struct DeletedSessionRecord {
    let session: TrackedSession
    let deletedAt: Date?
}

private struct DeletedTaskBucketKey: Hashable {
    let dayKey: String
    let taskID: String
    let deletedAt: Date?
}

private struct DeletedDayGroup: Identifiable {
    let id: String
    let date: Date?
    let tasks: [DeletedTask]

    var title: String {
        date.map(TrackerCalendar.formatDay) ?? "Deletion date unavailable"
    }
}

struct RecentlyDeletedView: View {
    @ObservedObject var store: TimerStore
    @State private var selectedTask: DeletedTask?
    @State private var selectedDeletedDayKeys = Set<String>()
    @State private var selectedSessionIDs = Set<String>()
    @State private var isSelecting = false
    @State private var pendingDeletionIDs = Set<String>()
    @State private var isDeleteConfirmationPresented = false
    @State private var isDeletedChartPresented = false

    private var deletedRecords: [DeletedSessionRecord] {
        store.recentlyDeletedSessions.map { session in
            DeletedSessionRecord(
                session: session,
                deletedAt: store.recentlyDeletedAtBySessionID[session.id]
            )
        }
    }

    private var dayCounts: [DeletedDayCount] {
        let grouped = Dictionary(grouping: deletedRecords.compactMap { record in
            record.deletedAt.map { (record: record, key: TrackerCalendar.dateKey($0)) }
        }) {
            $0.key
        }
        return grouped.compactMap { key, records in
            guard let date = TrackerCalendar.date(from: key) else { return nil }
            return DeletedDayCount(id: key, date: date, count: records.count)
        }
        .sorted { $0.date < $1.date }
    }

    private var deletedChartRange: DateInterval? {
        guard let firstDay = dayCounts.first,
              let lastDay = dayCounts.last,
              let end = TrackerCalendar.calendar.date(
                byAdding: .day,
                value: 1,
                to: lastDay.date
              ) else { return nil }
        return DateInterval(start: firstDay.date, end: end)
    }

    private var taskDayGroups: [DeletedDayGroup] {
        let visibleRecords = deletedRecords.filter { record in
            guard !selectedDeletedDayKeys.isEmpty,
                  let deletedKey = record.deletedAt.map(TrackerCalendar.dateKey) else {
                return selectedDeletedDayKeys.isEmpty
            }
            return selectedDeletedDayKeys.contains(deletedKey)
        }
        let groupedTasks = Dictionary(grouping: visibleRecords) { record in
            DeletedTaskBucketKey(
                dayKey: record.deletedAt.map(TrackerCalendar.dateKey) ?? "unknown",
                taskID: record.session.taskIdentifier,
                deletedAt: record.deletedAt
            )
        }
        let tasks = groupedTasks.map { key, records in
            let sessions = records.map { $0.session }.sorted { $0.startedAt > $1.startedAt }
            return DeletedTask(
                id: "\(key.dayKey)|\(key.taskID)|\(key.deletedAt?.timeIntervalSince1970 ?? 0)",
                title: sessions.first?.activityListTitle ?? "Deleted task",
                sessions: sessions,
                deletedAt: key.deletedAt
            )
        }
        let groupedDays = Dictionary(grouping: tasks) { task in
            task.deletedAt.map(TrackerCalendar.dateKey) ?? "unknown"
        }
        return groupedDays.map { key, tasks in
            DeletedDayGroup(
                id: key,
                date: key == "unknown" ? nil : TrackerCalendar.date(from: key),
                tasks: tasks.sorted {
                    ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast)
                }
            )
        }
        .sorted {
            ($0.date ?? .distantPast) > ($1.date ?? .distantPast)
        }
    }

    private var selectedCategoryCounts: [DeletedCategoryCount] {
        let selectedRecords = deletedRecords.filter { record in
            guard let deletedAt = record.deletedAt else { return false }
            return selectedDeletedDayKeys.contains(TrackerCalendar.dateKey(deletedAt))
        }
        let groupedRecords = Dictionary(grouping: selectedRecords) { record in
            record.session.category
        }
        let counts = groupedRecords.map { entry in
            DeletedCategoryCount(category: entry.key, count: entry.value.count)
        }
        return counts.sorted { first, second in
            if first.count == second.count {
                return first.category < second.category
            }
            return first.count > second.count
        }
    }

    var body: some View {
        List {
            if !dayCounts.isEmpty {
                Section {
                    TrackerSectionHeader(title: "Deleted sessions")
                        .listRowSeparator(.hidden)
                    if let deletedChartRange {
                        Button {
                            isDeletedChartPresented = true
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
            }

            if !selectedDeletedDayKeys.isEmpty {
                Section {
                    ForEach(selectedCategoryCounts) { item in
                        HStack {
                            Text(item.category)
                            Spacer()
                            Text("\(item.count)")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                } header: {
                    TrackerSectionHeader(title: "Deleted sessions by category")
                }
            }

            if let loadError = store.recentlyDeletedLoadError {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(loadError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Retry") {
                            Task { await store.loadRecentlyDeletedSessions() }
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                } header: {
                    TrackerSectionHeader(title: "Tasks")
                }
            } else if taskDayGroups.isEmpty {
                Section {
                    if store.isLoadingRecentlyDeleted {
                        ProgressView("Loading deleted sessions…")
                    } else {
                        Text("No recently deleted sessions.")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    TrackerSectionHeader(title: "Tasks")
                }
            } else {
                ForEach(ProgressiveRowItem.indexed(taskDayGroups)) { dayGroupRow in
                    let dayGroup = dayGroupRow.item
                    let taskOffset = taskDayGroups.prefix(dayGroupRow.index).reduce(0) {
                        $0 + $1.tasks.count
                    }
                    Section {
                        ForEach(ProgressiveRowItem.indexed(dayGroup.tasks)) { indexedTask in
                            let task = indexedTask.item
                            taskRow(task)
                                .disabled(store.isLoadingRecentlyDeleted)
                                .progressiveRowAppearance(index: taskOffset + indexedTask.index)
                        }
                    } header: {
                        TrackerSectionHeader(title: dayGroup.title)
                    }
                }
            }

            if let nextOffset = store.recentlyDeletedNextOffset {
                Section {
                    HistoryPageLoadingFooter(
                        pageKey: nextOffset,
                        title: "Loading deleted sessions…",
                        isLoading: store.isLoadingRecentlyDeleted,
                        error: store.recentlyDeletedLoadError,
                        loadMore: { await store.loadMoreRecentlyDeletedSessions() }
                    )
                }
            }

        }
        .listStyle(.insetGrouped)
        .navigationTitle("Recently Deleted")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSelecting {
                    Button("Cancel") {
                        selectedSessionIDs.removeAll()
                        isSelecting = false
                    }
                    .disabled(store.isLoadingRecentlyDeleted)
                }
            }
        }
        .onAppear {
            Task { await store.loadRecentlyDeletedSessions() }
        }
        .onChange(of: store.accountEmail) { _ in
            Task { await store.loadRecentlyDeletedSessions() }
        }
        .onChange(of: store.recentlyDeletedSessions.map(\.id)) { sessionIDs in
            let survivingDates = Set(sessionIDs.compactMap {
                store.recentlyDeletedAtBySessionID[$0].map(TrackerCalendar.dateKey)
            })
            selectedDeletedDayKeys.formIntersection(survivingDates)
        }
        .safeAreaInset(edge: .bottom) {
            if store.isRestoreStatusVisible {
                RestoreStatusBar(store: store)
            } else if isSelecting {
                SessionSelectionBar(selectedCount: selectedSessionIDs.count) {
                    pendingDeletionIDs = selectedSessionIDs
                    isDeleteConfirmationPresented = true
                }
                .disabled(store.isLoadingRecentlyDeleted)
            }
        }
        .alert("Permanently delete?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive) {
                Task {
                    await store.permanentlyDeleteRecentlyDeletedSessions(pendingDeletionIDs)
                    pendingDeletionIDs.removeAll()
                    selectedSessionIDs.removeAll()
                    isSelecting = false
                }
            }
            Button("Cancel", role: .cancel) {
                pendingDeletionIDs.removeAll()
            }
        } message: {
            Text("These sessions will be removed from the Deleted Backup sheet permanently.")
        }
        .sheet(item: $selectedTask) { task in
            RecentlyDeletedTaskSheet(store: store, task: task)
                .presentationDetents([.medium, .large])
        }
        .navigationDestination(isPresented: $isDeletedChartPresented) {
            if let deletedChartRange {
                RecentlyDeletedChartDetailView(
                    dayCounts: dayCounts,
                    fullRange: deletedChartRange,
                    selectedDayKeys: $selectedDeletedDayKeys,
                    deletedRecords: deletedRecords
                )
            }
        }
    }

    private struct RecentlyDeletedChartDetailView: View {
        let dayCounts: [DeletedDayCount]
        let fullRange: DateInterval
        @Binding var selectedDayKeys: Set<String>
        let deletedRecords: [DeletedSessionRecord]
        @State private var zoom = ChartZoomState()

        private var summaryRecords: [DeletedSessionRecord] {
            guard !selectedDayKeys.isEmpty else { return deletedRecords }
            return deletedRecords.filter {
                $0.deletedAt.map(TrackerCalendar.dateKey).map {
                    selectedDayKeys.contains($0)
                } ?? false
            }
        }

        private var categoryCounts: [DeletedCategoryCount] {
            Dictionary(grouping: summaryRecords, by: { $0.session.category })
                .map { category, records in
                    DeletedCategoryCount(category: category, count: records.count)
                }
                .sorted {
                    $0.count == $1.count
                        ? $0.category < $1.category
                        : $0.count > $1.count
                }
        }

        private var axisStride: Int {
            let visible = zoom.visibleDomain(
                start: fullRange.start.timeIntervalSinceReferenceDate,
                end: fullRange.end.timeIntervalSinceReferenceDate,
                minimumSpan: 24 * 60 * 60
            )
            let visibleDays = (visible.upperBound - visible.lowerBound) / (24 * 60 * 60)
            return max(1, Int(ceil(visibleDays / 5)))
        }

        var body: some View {
            List {
                Section {
                    let lowerBound = Date(timeIntervalSinceReferenceDate:
                        zoom.visibleDomain(
                            start: fullRange.start.timeIntervalSinceReferenceDate,
                            end: fullRange.end.timeIntervalSinceReferenceDate,
                            minimumSpan: 24 * 60 * 60
                        ).lowerBound
                    )
                    let upperBound = Date(timeIntervalSinceReferenceDate:
                        zoom.visibleDomain(
                            start: fullRange.start.timeIntervalSinceReferenceDate,
                            end: fullRange.end.timeIntervalSinceReferenceDate,
                            minimumSpan: 24 * 60 * 60
                        ).upperBound
                    )
                    Chart(dayCounts) { item in
                        BarMark(
                            x: .value("Date", item.date, unit: .day),
                            y: .value("Deleted sessions", item.count)
                        )
                        .foregroundStyle(
                            selectedDayKeys.isEmpty || selectedDayKeys.contains(item.id)
                                ? Color.red
                                : Color.red.opacity(0.38)
                        )
                    }
                    .chartXScale(domain: lowerBound...upperBound)
                    .frame(height: 220)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: axisStride)) { _ in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    .chartOverlay { proxy in
                        GeometryReader { geometry in
                            RecentlyDeletedSweepOverlay(
                                proxy: proxy,
                                plotFrame: chartPlotFrame(proxy: proxy, geometry: geometry),
                                dayCounts: dayCounts,
                                selectedDayKeys: $selectedDayKeys
                            )
                        }
                    }
                    ChartZoomResetButton(zoom: $zoom)
                } header: {
                    TrackerSectionHeader(title: "Deleted sessions")
                }

                Section {
                    if selectedDayKeys.isEmpty {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Deleted sessions")
                                    .foregroundStyle(.secondary)
                                Text("Tap or drag chart bars to see category totals.")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Text("\(summaryRecords.count)")
                                .font(.title3.weight(.semibold).monospacedDigit())
                        }
                    } else {
                        ForEach(categoryCounts) { item in
                            HStack {
                                Text(item.category)
                                Spacer()
                                Text("\(item.count)")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                } header: {
                    TrackerSectionHeader(
                        title: selectedDayKeys.isEmpty
                            ? "Summary"
                            : "Deleted sessions by category"
                    )
                }
            }
            .navigationTitle("Deleted sessions")
            .navigationBarTitleDisplayMode(.inline)
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(TrackerTheme.surface)
        }
    }

    private struct RecentlyDeletedSweepOverlay: View {
        let proxy: ChartProxy
        let plotFrame: CGRect
        let dayCounts: [DeletedDayCount]
        @Binding var selectedDayKeys: Set<String>
        @State private var anchorDayKey: String?
        @State private var rangeShouldSelect = true
        @State private var previousDayIndex: Int?
        @State private var previousDirection: Int?

        var body: some View {
            Rectangle()
                .fill(.clear)
                .contentShape(Rectangle())
                .gesture(
                    LongPressGesture(minimumDuration: 0.25)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { sequence in
                            switch sequence {
                            case .second(true, let drag):
                                guard let drag,
                                      let date = proxy.value(
                                        atX: drag.location.x - plotFrame.minX,
                                        as: Date.self
                                      ),
                                      let nearest = nearestDay(to: date) else { return }
                                if anchorDayKey == nil {
                                    anchorDayKey = nearest.id
                                    rangeShouldSelect = !selectedDayKeys.contains(nearest.id)
                                }
                                selectRange(to: nearest)
                            default:
                                break
                            }
                        }
                        .onEnded { _ in
                            anchorDayKey = nil
                            previousDayIndex = nil
                            previousDirection = nil
                        }
                )
                .simultaneousGesture(
                    SpatialTapGesture()
                .onEnded { value in
                    guard let date = proxy.value(
                        atX: value.location.x - plotFrame.minX,
                        as: Date.self
                    ), let nearest = nearestDay(to: date) else { return }
                    if selectedDayKeys.contains(nearest.id) {
                        selectedDayKeys.remove(nearest.id)
                    } else {
                        selectedDayKeys.insert(nearest.id)
                    }
                }
                )
        }

        private func nearestDay(to date: Date) -> DeletedDayCount? {
            dayCounts.min {
                abs($0.date.timeIntervalSince(date)) <
                    abs($1.date.timeIntervalSince(date))
            }
        }

        private func selectRange(to current: DeletedDayCount) {
            guard let anchorDayKey,
                  let anchor = dayCounts.first(where: { $0.id == anchorDayKey }),
                  let anchorIndex = dayCounts.firstIndex(where: { $0.id == anchor.id }),
                  let currentIndex = dayCounts.firstIndex(where: { $0.id == current.id }) else {
                return
            }
            if let previousIndex = previousDayIndex,
               previousIndex != currentIndex {
                let direction = currentIndex >= previousIndex ? 1 : -1
                if let previousDirection,
                   previousDirection != direction {
                    let lower = min(previousIndex, currentIndex)
                    let upper = max(previousIndex, currentIndex)
                    for index in lower...upper {
                        selectedDayKeys.remove(dayCounts[index].id)
                    }
                    previousDayIndex = currentIndex
                    self.previousDirection = direction
                    return
                }
                previousDirection = direction
            }
            previousDayIndex = currentIndex
            let lower = min(anchorIndex, currentIndex)
            let upper = max(anchorIndex, currentIndex)
            for index in lower...upper {
                if rangeShouldSelect {
                    selectedDayKeys.insert(dayCounts[index].id)
                } else {
                    selectedDayKeys.remove(dayCounts[index].id)
                }
            }
        }
    }

    @ViewBuilder
    private func taskRow(_ task: DeletedTask) -> some View {
        SwipeToDeleteRow(
            isEnabled: !isSelecting,
            onDelete: {
                pendingDeletionIDs = Set(task.sessions.map(\.id))
                isDeleteConfirmationPresented = true
            },
            onContinue: {
                Task {
                    await store.restoreRecentlyDeletedSessions(
                        Set(task.sessions.map(\.id))
                    )
                }
            },
            continueLabel: "Restore",
            continueSystemImage: "arrow.uturn.backward",
            deleteTint: .red
        ) {
            HStack(spacing: 12) {
                if isSelecting {
                    Image(systemName: task.sessions.allSatisfy {
                        selectedSessionIDs.contains($0.id)
                    }
                        ? "checkmark.circle.fill"
                        : "circle")
                        .foregroundStyle(
                            task.sessions.allSatisfy {
                                selectedSessionIDs.contains($0.id)
                            }
                                ? TrackerTheme.accent
                                : Color.secondary
                        )
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.headline)
                    Text(task.sessions.count == 1
                        ? "1 session"
                        : "\(task.sessions.count) sessions")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(TrackerCalendar.formatDuration(task.totalDuration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(task.deletedAt.map {
                        "Deleted \(TrackerCalendar.formatClock($0))"
                    } ?? "Deletion time unavailable")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
            .onTapOrLongPress(
                onTap: {
                    if isSelecting {
                        toggleTaskSelection(task)
                    } else {
                        selectedTask = task
                    }
                },
                onLongPress: {
                    isSelecting = true
                    selectedSessionIDs = Set(task.sessions.map(\.id))
                }
            )
        }
    }

    private func toggleTaskSelection(_ task: DeletedTask) {
        let ids = Set(task.sessions.map(\.id))
        if selectedSessionIDs.isSuperset(of: ids) {
            selectedSessionIDs.subtract(ids)
        } else {
            selectedSessionIDs.formUnion(ids)
        }
        if selectedSessionIDs.isEmpty {
            isSelecting = false
        }
    }
}

private struct RestoreStatusBar: View {
    @ObservedObject var store: TimerStore
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            if store.isRestoringRecentlyDeleted {
                ProgressView()
                    .tint(TrackerTheme.accent)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(TrackerTheme.accent)
            }
            Text(restoreStatusText)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 4)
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
                        store.dismissRestoreStatus()
                    }
                    withAnimation(.easeOut(duration: 0.2)) {
                        dragOffset = 0
                    }
                }
        )
    }

    private var restoreStatusText: String {
        let count = store.restoreStatusCount
        let noun = count == 1 ? "session" : "sessions"
        return store.isRestoringRecentlyDeleted
            ? "Restoring \(count) \(noun)"
            : "\(count) \(noun) restored"
    }
}

private struct DeletedTask: Identifiable {
    let id: String
    let title: String
    let sessions: [TrackedSession]
    let deletedAt: Date?

    var totalDuration: TimeInterval {
        sessions.reduce(0) { $0 + $1.duration }
    }
}

private struct RecentlyDeletedTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: TimerStore
    let task: DeletedTask
    @State private var isDeleteConfirmationPresented = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(task.title)
                        .font(.title2.weight(.bold))
                    LazyVGrid(columns: columns, spacing: 10) {
                        if let estimate = TimerTaskEstimate.latest(from: task.sessions) {
                            SessionMetricCard(
                                title: "Total Estimated Work",
                                value: duration(estimate)
                            )
                        }
                        SessionMetricCard(
                            title: "Actual work",
                            value: duration(taskSessionsActualWork)
                        )
                        SessionMetricCard(
                            title: "Interruption",
                            value: duration(taskSessionsInterruption)
                        )
                        SessionMetricCard(
                            title: "Total duration",
                            value: duration(taskSessionsTotalDuration)
                        )
                    }
                    HStack(spacing: 12) {
                        Button {
                            Task {
                                let didRestore = await store.restoreRecentlyDeletedSessions(
                                    Set(task.sessions.map(\.id))
                                )
                                if didRestore {
                                    dismiss()
                                }
                            }
                        } label: {
                            Label("Restore", systemImage: "arrow.uturn.backward")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isRestoringRecentlyDeleted)

                        Button(role: .destructive) {
                            isDeleteConfirmationPresented = true
                        } label: {
                            Label {
                                Text("Delete")
                            } icon: {
                                Image("Trash")
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                        .disabled(store.isRestoringRecentlyDeleted)
                    }
                }
                .padding()
            }
            .navigationTitle("Task")
            .safeAreaInset(edge: .bottom) {
                if store.isRestoreStatusVisible {
                    RestoreStatusBar(store: store)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Permanently delete?", isPresented: $isDeleteConfirmationPresented) {
                Button("Delete", role: .destructive) {
                    Task {
                        await store.permanentlyDeleteRecentlyDeletedSessions(
                            Set(task.sessions.map(\.id))
                        )
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This task's deleted sessions will be removed permanently.")
            }
        }
    }

    private func duration(_ seconds: TimeInterval) -> String {
        TrackerCalendar.formatDuration(seconds)
    }

    private var taskSessionsActualWork: TimeInterval {
        task.sessions.reduce(0.0) { total, session in
            total + session.elapsed(at: session.endedAt ?? Date())
        }
    }

    private var taskSessionsInterruption: TimeInterval {
        task.sessions.reduce(0.0) { total, session in
            total + session.interruption(
                at: session.endedAt ?? Date(),
                excluding: []
            )
        }
    }

    private var taskSessionsTotalDuration: TimeInterval {
        task.sessions.reduce(0.0) { total, session in
            total + session.totalElapsed(at: session.endedAt ?? Date())
        }
    }
}
