import Charts
import SwiftUI

private struct DeletedDayCount: Identifiable {
    let date: Date
    let count: Int
    var id: TimeInterval { date.timeIntervalSince1970 }
}

struct RecentlyDeletedView: View {
    @ObservedObject var store: TimerStore
    @State private var selectedTask: DeletedTask?
    @State private var selectedSessionIDs = Set<String>()
    @State private var isSelecting = false
    @State private var pendingDeletionIDs = Set<String>()
    @State private var isDeleteConfirmationPresented = false

    private var taskGroups: [DeletedTask] {
        let grouped = Dictionary(grouping: store.recentlyDeletedSessions) {
            $0.taskIdentifier
        }
        return grouped.map { taskID, sessions in
            DeletedTask(
                id: taskID,
                title: sessions.first?.activityListTitle ?? "Deleted task",
                sessions: sessions.sorted { $0.startedAt > $1.startedAt }
            )
        }
        .sorted {
            ($0.sessions.first?.startedAt ?? .distantPast) >
                ($1.sessions.first?.startedAt ?? .distantPast)
        }
    }

    private var dayCounts: [DeletedDayCount] {
        let grouped = Dictionary(grouping: store.recentlyDeletedDates) {
            TrackerCalendar.dateKey($0)
        }
        return grouped.compactMap { key, dates in
            guard let date = TrackerCalendar.date(from: key) else { return nil }
            return DeletedDayCount(date: date, count: dates.count)
        }
        .sorted { $0.date < $1.date }
    }

    var body: some View {
        List {
            if !dayCounts.isEmpty {
                Section("Deleted sessions") {
                    Chart(dayCounts) { item in
                        BarMark(
                            x: .value("Date", item.date, unit: .day),
                            y: .value("Deleted", item.count)
                        )
                        .foregroundStyle(.red)
                    }
                    .frame(height: 180)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 5)) { value in
                            AxisGridLine()
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                }
            }

            Section("Tasks") {
                if let loadError = store.recentlyDeletedLoadError {
                    Label(loadError, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else if taskGroups.isEmpty {
                    Text("No recently deleted sessions.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(taskGroups) { task in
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
                            }
                        ) {
                            HStack {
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
                                Spacer()
                                Text("\(task.sessions.count)")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.secondary)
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
                }
            }
        }
        .onAppear {
            Task { await store.loadRecentlyDeletedSessions() }
        }
        .safeAreaInset(edge: .bottom) {
            if store.isRestoreStatusVisible {
                RestoreStatusBar(store: store)
            } else if isSelecting {
                SessionSelectionBar(selectedCount: selectedSessionIDs.count) {
                    pendingDeletionIDs = selectedSessionIDs
                    isDeleteConfirmationPresented = true
                }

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
                        SessionMetricCard(
                            title: "Sessions",
                            value: "\(task.sessions.count)"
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
