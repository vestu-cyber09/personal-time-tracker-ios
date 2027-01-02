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
    @State private var isDeletedTaskDetailPresented = false
    @State private var selectedDayGroup: DeletedDayGroup?
    @State private var isDeletedDayDetailPresented = false
    @State private var selectedSessionIDs = Set<String>()
    @State private var isSelecting = false
    @State private var isDeletedChartPresented = false
    @State private var pendingTaskAction: PendingDeletedTaskAction?

    private var deletedRecords: [DeletedSessionRecord] {
        store.recentlyDeletedSessions
            .filter { !store.pendingRecentlyDeletedSessionDeletionIDs.contains($0.id) }
            .filter { !store.restoreUndoSessionIDs.contains($0.id) }
            .filter { !store.recentlyRestoredSessionIDs.contains($0.id) }
            .map { session in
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
        let groupedTasks = Dictionary(grouping: deletedRecords) { record in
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

    var body: some View {
        List {
            if !dayCounts.isEmpty {
                Section {
                    TrackerSectionHeader(
                        title: "Deleted sessions",
                        backgroundColor: TrackerTheme.surface
                    )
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
                .trackerListSectionBackground(TrackerTheme.surface)
            }

            if let loadError = store.recentlyDeletedLoadError {
                Section {
                    TrackerSectionHeader(title: "Tasks")
                        .listRowSeparator(.hidden)
                    VStack(alignment: .leading, spacing: 8) {
                        Label(loadError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Retry") {
                            Task { await store.loadRecentlyDeletedSessions() }
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)
            } else if taskDayGroups.isEmpty {
                Section {
                    TrackerSectionHeader(title: "Tasks")
                        .listRowSeparator(.hidden)
                    if store.isLoadingRecentlyDeleted &&
                        store.pendingRecentlyDeletedSessionDeletionIDs.isEmpty &&
                        store.restoreUndoSessionIDs.isEmpty {
                        ProgressView("Loading deleted sessions…")
                    } else if !store.isLoadingRecentlyDeleted {
                        Text("No recently deleted sessions.")
                            .foregroundStyle(.secondary)
                    }
                }
                .trackerListSectionBackground(TrackerTheme.surface)
            } else {
                ForEach(ProgressiveRowItem.indexed(taskDayGroups)) { dayGroupRow in
                    let dayGroup = dayGroupRow.item
                    let taskOffset = taskDayGroups.prefix(dayGroupRow.index).reduce(0) {
                        $0 + $1.tasks.count
                    }
                    Section {
                        if dayGroup.date != nil {
                            Button {
                                openDayDetail(dayGroup)
                            } label: {
                                HStack(spacing: 8) {
                                    Text(dayGroup.title)
                                        .font(.subheadline.weight(.semibold))
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        } else {
                            TrackerSectionHeader(title: dayGroup.title)
                                .listRowSeparator(.hidden)
                        }
                        ForEach(ProgressiveRowItem.indexed(dayGroup.tasks)) { indexedTask in
                            let task = indexedTask.item
                            taskRow(task)
                                .progressiveRowAppearance(index: taskOffset + indexedTask.index)
                        }
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }
            }

            if let nextOffset = store.recentlyDeletedNextOffset {
                Section {
                    HistoryPageLoadingFooter(
                        pageKey: nextOffset,
                        title: "Loading deleted sessions…",
                        isLoading: store.isLoadingRecentlyDeleted,
                        error: store.recentlyDeletedLoadError,
                        showsLoadingIndicator: false,
                        loadMore: { await store.loadMoreRecentlyDeletedSessions() }
                    )
                }
            }

        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .animation(
            .easeInOut(duration: 0.25),
            value: store.pendingRecentlyDeletedSessionDeletionIDs
        )
        .navigationTitle("Recently Deleted")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSelecting {
                    Button("Cancel") {
                        selectedSessionIDs.removeAll()
                        isSelecting = false
                    }
                }
            }
        }
        .confirmationDialog(
            pendingTaskAction.map {
                "\($0.action.title) deleted sessions"
            } ?? "Deleted sessions",
            isPresented: Binding(
                get: { pendingTaskAction != nil },
                set: { if !$0 { pendingTaskAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let request = pendingTaskAction {
                ForEach(request.task.sessions.sorted {
                    $0.startedAt < $1.startedAt
                }) { session in
                    Button(
                        taskActionLabel(session, in: request.task, action: request.action),
                        role: request.action == .delete ? .destructive : nil
                    ) {
                        pendingTaskAction = nil
                        performTaskAction(request.action, sessionIDs: [session.id])
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                pendingTaskAction = nil
            }
        }
        .onAppear {
            Task { await store.loadRecentlyDeletedSessions() }
        }
        .onChange(of: store.accountEmail) { _ in
            Task { await store.loadRecentlyDeletedSessions() }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                SessionDeletionUndoBar(store: store)
                if store.isRestoreStatusVisible {
                    RestoreStatusBar(store: store)
                } else if isSelecting {
                    SessionSelectionBar(selectedCount: selectedSessionIDs.count) {
                        if store.queueRecentlyDeletedSessionDeletion(selectedSessionIDs) {
                            selectedSessionIDs.removeAll()
                            isSelecting = false
                        }
                    }
                }
            }
        }
        .navigationDestination(isPresented: $isDeletedChartPresented) {
            if let deletedChartRange {
                RecentlyDeletedChartDetailView(
                    store: store,
                    fullRange: deletedChartRange,
                    dayGroups: taskDayGroups
                )
            }
        }
        .navigationDestination(isPresented: $isDeletedDayDetailPresented) {
            if let selectedDayGroup {
                RecentlyDeletedDayDetailView(store: store, dayGroup: selectedDayGroup)
            }
        }
        .navigationDestination(isPresented: $isDeletedTaskDetailPresented) {
            if let selectedTask {
                RecentlyDeletedTaskDetailView(store: store, task: selectedTask)
            }
        }
    }

    private func openDayDetail(_ dayGroup: DeletedDayGroup) {
        selectedDayGroup = dayGroup
        isDeletedDayDetailPresented = true
    }

    private func requestTaskAction(_ action: DeletedTaskAction, for task: DeletedTask) {
        guard task.sessions.count > 1 else {
            performTaskAction(action, sessionIDs: Set(task.sessions.map(\.id)))
            return
        }
        pendingTaskAction = PendingDeletedTaskAction(task: task, action: action)
    }

    private func performTaskAction(_ action: DeletedTaskAction, sessionIDs: Set<String>) {
        switch action {
        case .restore:
            Task {
                await store.restoreRecentlyDeletedSessions(sessionIDs)
            }
        case .delete:
            _ = store.queueRecentlyDeletedSessionDeletion(sessionIDs)
        }
    }

    private func taskActionLabel(
        _ session: TrackedSession,
        in task: DeletedTask,
        action: DeletedTaskAction
    ) -> String {
        let number = SessionDisplayOrder.chronologicalNumbers(in: task.sessions)[session.id] ?? 1
        return "\(action.title) #\(number) · \(TrackerCalendar.formatClock(session.startedAt))"
    }

    private struct RecentlyDeletedChartDetailView: View {
        @ObservedObject var store: TimerStore
        let fullRange: DateInterval
        let dayGroups: [DeletedDayGroup]
        @State private var zoom = ChartZoomState()
        @State private var selectedDayGroup: DeletedDayGroup?
        @State private var isDayDetailPresented = false

        private var visibleDayGroups: [DeletedDayGroup] {
            dayGroups.compactMap { dayGroup in
                let tasks = dayGroup.tasks.compactMap { task -> DeletedTask? in
                    let sessions = task.sessions.filter {
                        !store.pendingRecentlyDeletedSessionDeletionIDs.contains($0.id)
                    }
                    guard !sessions.isEmpty else { return nil }
                    return DeletedTask(
                        id: task.id,
                        title: task.title,
                        sessions: sessions,
                        deletedAt: task.deletedAt
                    )
                }
                guard !tasks.isEmpty else { return nil }
                return DeletedDayGroup(
                    id: dayGroup.id,
                    date: dayGroup.date,
                    tasks: tasks
                )
            }
        }

        private var visibleDayCounts: [DeletedDayCount] {
            visibleDayGroups.compactMap { dayGroup in
                guard let date = dayGroup.date else { return nil }
                return DeletedDayCount(
                    id: dayGroup.id,
                    date: date,
                    count: dayGroup.tasks.reduce(0) { $0 + $1.sessions.count }
                )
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
                    TrackerSectionHeader(
                        title: "Deleted sessions",
                        backgroundColor: TrackerTheme.surface
                    )
                    .listRowSeparator(.hidden)
                    Chart(visibleDayCounts) { item in
                        BarMark(
                            x: .value("Date", item.date, unit: .day),
                            y: .value("Deleted sessions", item.count)
                        )
                        .foregroundStyle(Color.red)
                    }
                    .zoomableDateChart(
                        zoom: $zoom,
                        fullRange: fullRange,
                        minimumSpan: 24 * 60 * 60,
                        onTap: openDayDetail(at:)
                    )
                    .frame(height: 220)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: axisStride)) { _ in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    ChartZoomResetButton(zoom: $zoom)
                    Text("Tap a day to view its deleted sessions.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .trackerListSectionBackground(TrackerTheme.surface)

                Section {
                    TrackerSectionHeader(
                        title: "Deletions by day",
                        backgroundColor: TrackerTheme.surface
                    )
                    .listRowSeparator(.hidden)
                    VStack(spacing: 0) {
                        ForEach(Array(visibleDayCounts.reversed())) { item in
                            Button {
                                openDayDetail(for: item)
                            } label: {
                                HStack {
                                    Text(TrackerCalendar.formatDay(item.date))
                                    Spacer()
                                    Text(
                                        "\(item.count) " +
                                            (item.count == 1 ? "deletion" : "deletions")
                                    )
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                                    .foregroundStyle(Color.red)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .padding(.leading, 4)
                                }
                                .contentShape(Rectangle())
                                .padding(.vertical, 12)
                            }
                            .buttonStyle(.plain)
                            if item.id != visibleDayCounts.first?.id {
                                Divider()
                            }
                        }
                    }
                    .listRowSeparator(.hidden)
                }
                .trackerListSectionBackground(TrackerTheme.surface)
            }
            .navigationTitle("Deleted sessions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(TrackerTheme.surface)
            .animation(
                .easeInOut(duration: 0.25),
                value: store.pendingRecentlyDeletedSessionDeletionIDs
            )
            .safeAreaInset(edge: .bottom) {
                SessionDeletionUndoBar(store: store)
            }
            .navigationDestination(isPresented: $isDayDetailPresented) {
                if let selectedDayGroup {
                    RecentlyDeletedDayDetailView(
                        store: store,
                        dayGroup: visibleDayGroups.first(where: {
                            $0.id == selectedDayGroup.id
                        }) ?? selectedDayGroup
                    )
                }
            }
        }

        private func openDayDetail(at date: Date) {
            guard let nearestDay = visibleDayCounts.min(by: {
                abs($0.date.timeIntervalSince(date)) <
                    abs($1.date.timeIntervalSince(date))
            }),
            let dayGroup = visibleDayGroups.first(where: { $0.id == nearestDay.id }) else {
                return
            }
            selectedDayGroup = dayGroup
            isDayDetailPresented = true
        }

        private func openDayDetail(for day: DeletedDayCount) {
            guard let dayGroup = visibleDayGroups.first(where: { $0.id == day.id }) else {
                return
            }
            selectedDayGroup = dayGroup
            isDayDetailPresented = true
        }
    }

    @ViewBuilder
    private func taskRow(_ task: DeletedTask) -> some View {
        SwipeToDeleteRow(
            isEnabled: !isSelecting,
            onDelete: {
                requestTaskAction(.delete, for: task)
            },
            onContinue: {
                requestTaskAction(.restore, for: task)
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
                        isDeletedTaskDetailPresented = true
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

private struct RecentlyDeletedDayDetailView: View {
    @ObservedObject var store: TimerStore
    let dayGroup: DeletedDayGroup
    @State private var selectedTask: DeletedTask?
    @State private var isTaskDetailPresented = false

    private var sessions: [TrackedSession] {
        dayGroup.tasks.flatMap { $0.sessions }.filter {
            !store.pendingRecentlyDeletedSessionDeletionIDs.contains($0.id)
        }
    }

    private var visibleTasks: [DeletedTask] {
        dayGroup.tasks.compactMap { task in
            let sessions = task.sessions.filter {
                !store.pendingRecentlyDeletedSessionDeletionIDs.contains($0.id)
            }
            guard !sessions.isEmpty else { return nil }
            return DeletedTask(
                id: task.id,
                title: task.title,
                sessions: sessions,
                deletedAt: task.deletedAt
            )
        }
    }

    private var categoryCounts: [DeletedCategoryCount] {
        Dictionary(grouping: sessions, by: { $0.category })
            .map { category, sessions in
                DeletedCategoryCount(category: category, count: sessions.count)
            }
            .sorted {
                $0.count == $1.count
                    ? $0.category < $1.category
                    : $0.count > $1.count
            }
    }

    private var categoryCountAxisMaximum: Double {
        Double(max(1, categoryCounts.map(\.count).max() ?? 0)) * 1.25
    }

    private var totalDuration: TimeInterval {
        visibleTasks.reduce(0) { $0 + $1.totalDuration }
    }

    var body: some View {
        List {
            Section {
                TrackerSectionHeader(title: "Daily summary")
                    .listRowSeparator(.hidden)
                HStack {
                    Text(sessions.count == 1 ? "Deleted session" : "Deleted sessions")
                    Spacer()
                    Text("\(sessions.count)")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                HStack {
                    Text("Total tracked time")
                    Spacer()
                    Text(TrackerCalendar.formatDuration(totalDuration))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
            }
            .trackerListSectionBackground(TrackerTheme.surface)

            if !categoryCounts.isEmpty {
                Section {
                    Chart(categoryCounts) { item in
                        BarMark(
                            x: .value("Deleted sessions", item.count),
                            y: .value("Category", item.category)
                        )
                        .foregroundStyle(TrackerPalette.categoryColor(item.category))
                        .annotation(position: .trailing) {
                            Text("\(item.count)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                        }
                    }
                    .chartXScale(domain: 0...categoryCountAxisMaximum)
                    .chartXAxis {
                        AxisMarks(position: .bottom)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
                    .frame(height: max(150, CGFloat(categoryCounts.count) * 44))
                    .listRowSeparator(.hidden)
                }
                .trackerListSectionBackground(TrackerTheme.surface)
            }

            Section {
                TrackerSectionHeader(title: "Deleted items")
                    .listRowSeparator(.hidden)
                ForEach(visibleTasks) { task in
                    Button {
                        selectedTask = task
                        isTaskDetailPresented = true
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(task.title)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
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
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .navigationTitle(dayGroup.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .animation(
            .easeInOut(duration: 0.25),
            value: store.pendingRecentlyDeletedSessionDeletionIDs
        )
        .safeAreaInset(edge: .bottom) {
            SessionDeletionUndoBar(store: store)
        }
        .navigationDestination(isPresented: $isTaskDetailPresented) {
            if let selectedTask {
                RecentlyDeletedTaskDetailView(store: store, task: selectedTask)
            }
        }
    }
}

private struct RestoreStatusBar: View {
    @ObservedObject var store: TimerStore
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        if store.isRestoreStatusVisible {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(TrackerTheme.accent)
                    .accessibilityHidden(true)
                Text("\(store.restoreStatusCount) restored")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                if store.restoreUndoDeadline.map({ $0 > Date() }) == true {
                    Button("Undo") {
                        Task {
                            await store.undoRecentlyDeletedRestore()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TrackerTheme.accent)
                }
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
                            store.dismissRestoreStatus()
                        }
                        withAnimation(.easeOut(duration: 0.2)) {
                            dragOffset = 0
                        }
                    }
            )
        }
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

private enum DeletedTaskAction: Equatable {
    case restore
    case delete

    var title: String {
        switch self {
        case .restore: return "Restore"
        case .delete: return "Delete"
        }
    }
}

private struct PendingDeletedTaskAction {
    let task: DeletedTask
    let action: DeletedTaskAction
}

private struct RecentlyDeletedTaskDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: TimerStore
    let task: DeletedTask

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var visibleSessions: [TrackedSession] {
        let availableSessionIDs = Set(store.recentlyDeletedSessions.map(\.id))
        return task.sessions
            .filter {
                availableSessionIDs.contains($0.id) &&
                    !store.pendingRecentlyDeletedSessionDeletionIDs.contains($0.id) &&
                    !store.recentlyRestoredSessionIDs.contains($0.id)
            }
            .sorted { $0.startedAt < $1.startedAt }
    }

    private var sessionNumbers: [String: Int] {
        SessionDisplayOrder.chronologicalNumbers(in: task.sessions)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(task.title)
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(deletedTaskLabel)
                .font(.subheadline)
                .foregroundStyle(.secondary)

                if task.sessions.count > 1 {
                    LazyVGrid(columns: columns, spacing: 10) {
                        if let estimate = TimerTaskEstimate.latest(from: visibleSessions) {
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
                    Text("Sessions")
                        .font(.headline)
                        .padding(.top, 4)
                }

                ForEach(visibleSessions) { session in
                    deletedSessionCard(session)
                }
            }
            .padding()
        }
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .navigationTitle("Deleted task")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            SessionDeletionUndoBar(store: store)
        }
        .onChange(of: visibleSessions.map(\.id)) { sessionIDs in
            if sessionIDs.isEmpty {
                dismiss()
            }
        }
    }

    private func deletedSessionCard(_ session: TrackedSession) -> some View {
        let metricDate = session.endedAt ?? (session.isPaused ? session.pausedAt ?? Date() : Date())
        let sessionNumber = task.sessions.count > 1 ? sessionNumbers[session.id] : nil
        let actualWork = session.elapsed(at: metricDate)
        let interruption = session.interruption(at: metricDate, excluding: [])
        let totalDuration = session.totalElapsed(at: metricDate)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(sessionNumber.map { "\($0)) \(session.activityListTitle)" }
                    ?? session.activityListTitle)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                CategoryOutlineBadge(
                    category: session.category,
                    font: .caption.weight(.semibold)
                )
                Spacer(minLength: 0)
            }
            if let details = session.details?.trimmingCharacters(in: .whitespacesAndNewlines),
               !details.isEmpty {
                Text(details)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(
                TrackerCalendar.formatDateTimeRange(
                    on: session.startedAt,
                    start: session.startedAt,
                    end: session.endedAt ?? (session.isPaused ? session.pausedAt : nil)
                )
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, spacing: 10) {
                if let estimate = session.estimatedDurationSeconds {
                    SessionMetricCard(
                        title: "Estimated work",
                        value: duration(TimeInterval(estimate))
                    )
                }
                SessionMetricCard(title: "Actual work", value: duration(actualWork))
                SessionMetricCard(title: "Interruption", value: duration(interruption))
                SessionMetricCard(title: "Total duration", value: duration(totalDuration))
            }

            HStack(spacing: 12) {
                Button {
                    Task {
                        await store.restoreRecentlyDeletedSessions([session.id])
                    }
                } label: {
                    Label("Restore", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isRestoringRecentlyDeleted)

                Button(role: .destructive) {
                    _ = store.queueRecentlyDeletedSessionDeletion([session.id])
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TrackerTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    private var deletedTaskLabel: String {
        guard let deletedAt = task.deletedAt else {
            return "Deletion time unavailable"
        }
        let formatter = DateFormatter()
        formatter.calendar = TrackerCalendar.calendar
        formatter.timeZone = TrackerCalendar.calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, MMM d, yyyy"

        let start = visibleSessions.map(\.startedAt).min()
        let end = visibleSessions
            .compactMap { $0.endedAt ?? $0.pausedAt }
            .max()
        let timeRange: String
        if let start, let end {
            timeRange = "\(TrackerCalendar.formatClock(start)) - \(TrackerCalendar.formatClock(end))"
        } else {
            timeRange = "Time unavailable"
        }

        return "Deleted: \(formatter.string(from: deletedAt)) • \(timeRange)"
    }

    private func duration(_ seconds: TimeInterval) -> String {
        TrackerCalendar.formatDuration(seconds)
    }

    private var taskSessionsActualWork: TimeInterval {
        visibleSessions.reduce(0.0) { total, session in
            total + session.elapsed(at: session.endedAt ?? Date())
        }
    }

    private var taskSessionsInterruption: TimeInterval {
        visibleSessions.reduce(0.0) { total, session in
            total + session.interruption(
                at: session.endedAt ?? Date(),
                excluding: []
            )
        }
    }

    private var taskSessionsTotalDuration: TimeInterval {
        visibleSessions.reduce(0.0) { total, session in
            total + session.totalElapsed(at: session.endedAt ?? Date())
        }
    }
}
