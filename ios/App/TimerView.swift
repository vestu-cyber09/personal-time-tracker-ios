import GoogleSignIn
import SwiftUI

struct TimerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @State private var activity = ""
    @State private var category = ActivityCategory.business.rawValue
    @State private var visibleRecentSessionCount = 10
    @State private var isSelectingRecentSessions = false
    @State private var selectedRecentSessionIDs = Set<String>()
    @State private var sessionsPendingDeletion = Set<String>()
    @State private var isDeletingSessions = false
    @State private var isDeleteConfirmationPresented = false

    var body: some View {
        TabView {
            timerTab
                .tabItem { Label("Timer", systemImage: "timer") }

            TrackerDashboardView(store: store)
                .tabItem { Label("Time", systemImage: "chart.bar.xaxis") }

            SleepTrackerView(store: store)
                .tabItem { Label("Sleep", systemImage: "bed.double") }

            TrackerSettingsView(store: store)
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(TrackerTheme.accent)
        .onOpenURL { url in
            GIDSignIn.sharedInstance.handle(url)
        }
        .alert("Timer error", isPresented: errorPresented) {
            Button("OK", role: .cancel) {
                store.errorMessage = nil
            }
        } message: {
            Text(store.errorMessage ?? "An unknown error occurred.")
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                store.refreshFromPersistence()
                Task { await store.synchronize() }
            }
        }
        .onChange(of: store.categories) { categories in
            if !categories.contains(category), let firstCategory = categories.first {
                category = firstCategory
            }
        }
    }

    private var timerTab: some View {
        NavigationStack {
            List {
                Section("Current activity") {
                    if let activeSession = store.activeSession {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(activeSession.activity)
                                .font(.headline)
                            Text(activeSession.category)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Text(TimerClockFormatter.string(from: activeSession.elapsed(at: context.date)))
                                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .accessibilityLabel("Elapsed time")
                            }

                            HStack(spacing: 12) {
                                Button {
                                    Task { await store.togglePause() }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: activeSession.isPaused ? "play.fill" : "pause.fill")
                                            .contentTransition(.identity)
                                        Text(activeSession.isPaused ? "Resume" : "Pause")
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .center)
                                    .font(.headline)
                                }
                                .accessibilityLabel(activeSession.isPaused ? "Resume timer" : "Pause timer")
                                .transaction { transaction in
                                    transaction.animation = nil
                                    transaction.disablesAnimations = true
                                }
                                .buttonStyle(.bordered)

                                Button(role: .destructive) {
                                    Task {
                                        await store.stop()
                                        if store.activeSession == nil {
                                            activity = ""
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Spacer(minLength: 0)
                                        Image(systemName: "stop.fill")
                                        Text("Stop")
                                        Spacer(minLength: 0)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .font(.headline)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .padding(.vertical, 8)
                    } else {
                        if category == ActivityCategory.sleep.rawValue {
                            Text("Sleep will be recorded automatically as the activity.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            TextField("What are you doing?", text: $activity)
                                .textInputAutocapitalization(.sentences)
                        }

                        Picker("Category", selection: $category) {
                            ForEach(store.categories, id: \.self) { item in
                                Text(item).tag(item)
                            }
                        }
                        .onChange(of: category) { selectedCategory in
                            if selectedCategory == ActivityCategory.sleep.rawValue {
                                activity = ""
                            }
                        }

                        Button {
                            store.start(activity: activity, category: category)
                            if store.activeSession != nil {
                                activity = ""
                            }
                        } label: {
                            Text("Start timer")
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(
                            category != ActivityCategory.sleep.rawValue &&
                            activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        )
                    }
                }
                Section("Recent sessions") {
                    if store.sessions.isEmpty {
                        Text("Completed sessions will appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.sessions.prefix(visibleRecentSessionCount)) { session in
                            HStack(spacing: 12) {
                                if isSelectingRecentSessions {
                                    Image(systemName: selectedRecentSessionIDs.contains(session.id)
                                        ? "checkmark.circle.fill"
                                        : "circle")
                                        .foregroundStyle(
                                            selectedRecentSessionIDs.contains(session.id)
                                                ? TrackerTheme.accent
                                                : Color.secondary
                                        )
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(session.activity)
                                        .font(.headline)
                                    Text("\(session.category) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(TimerClockFormatter.string(from: session.duration))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .contentShape(Rectangle())
                            .onLongPressGesture {
                                guard !isDeletingSessions else { return }
                                isSelectingRecentSessions = true
                                selectedRecentSessionIDs.insert(session.id)
                            }
                            .onTapGesture {
                                guard isSelectingRecentSessions, !isDeletingSessions else { return }
                                toggleRecentSessionSelection(session.id)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    sessionsPendingDeletion = [session.id]
                                    isDeleteConfirmationPresented = true
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .disabled(isSelectingRecentSessions || isDeletingSessions)
                            }
                        }
                        if store.sessions.count > visibleRecentSessionCount {
                            Button("Show \(min(10, store.sessions.count - visibleRecentSessionCount)) more") {
                                visibleRecentSessionCount = min(
                                    visibleRecentSessionCount + 10,
                                    store.sessions.count
                                )
                            }
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(TrackerTheme.accent)
                        }
                    }
                }
            }
            .navigationTitle("Personal Timer")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingRecentSessions {
                        Button("Cancel") {
                            cancelRecentSessionSelection()
                        }
                        .disabled(isDeletingSessions)
                    } else {
                        Button("Select") {
                            isSelectingRecentSessions = true
                        }
                        .disabled(store.sessions.isEmpty)
                    }
                }
                if isSelectingRecentSessions {
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            sessionsPendingDeletion = selectedRecentSessionIDs
                            isDeleteConfirmationPresented = true
                        } label: {
                            Label(
                                "Delete \(selectedRecentSessionIDs.count)",
                                systemImage: "trash"
                            )
                        }
                        .disabled(selectedRecentSessionIDs.isEmpty || isDeletingSessions)
                    }
                }
            }
            .refreshable { await store.synchronize() }
        }
        .alert("Delete sessions?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive) {
                deletePendingSessions()
            }
            Button("Cancel", role: .cancel) {
                sessionsPendingDeletion.removeAll()
            }
        } message: {
            Text("This permanently deletes \(sessionsPendingDeletion.count) \(sessionsPendingDeletion.count == 1 ? "session" : "sessions") from your Google Sheet.")
        }
    }

    private func toggleRecentSessionSelection(_ sessionID: String) {
        if selectedRecentSessionIDs.contains(sessionID) {
            selectedRecentSessionIDs.remove(sessionID)
            if selectedRecentSessionIDs.isEmpty {
                isSelectingRecentSessions = false
            }
        } else {
            selectedRecentSessionIDs.insert(sessionID)
        }
    }

    private func cancelRecentSessionSelection() {
        selectedRecentSessionIDs.removeAll()
        sessionsPendingDeletion.removeAll()
        isSelectingRecentSessions = false
    }

    private func deletePendingSessions() {
        let sessionIDs = sessionsPendingDeletion
        guard !sessionIDs.isEmpty else { return }
        isDeletingSessions = true
        Task {
            let deleted = await store.deleteSessions(sessionIDs)
            if deleted {
                selectedRecentSessionIDs.subtract(sessionIDs)
                sessionsPendingDeletion.removeAll()
                visibleRecentSessionCount = min(visibleRecentSessionCount, store.sessions.count)
                if selectedRecentSessionIDs.isEmpty {
                    isSelectingRecentSessions = false
                }
            }
            isDeletingSessions = false
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

}
