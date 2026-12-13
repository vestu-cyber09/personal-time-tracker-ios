import GoogleSignIn
import SwiftUI

private struct ActivityFieldFramePreferenceKey: PreferenceKey {
    static var defaultValue = CGRect.zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

struct TimerView: View {
    private enum MainTab: Hashable {
        case session
        case time
        case sleep
        case settings
    }

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @StateObject private var alarmService = TimerAlarmService.shared
    @State private var selectedTab = MainTab.session
    @State private var activity = ""
    @State private var category = ActivityCategory.business.rawValue
    @State private var timerMode = SessionTimerMode.stopwatch
    @State private var estimateHours = 0
    @State private var estimateMinutes = 0
    @State private var estimateSeconds = 0
    @State private var includesEstimate = false
    @State private var isEstimateSheetPresented = false
    @AppStorage(TimerAlarmNotifications.alarmStyleKey)
    private var alarmStyleRawValue = TimerAlarmStyle.soft.rawValue
    @State private var visibleRecentSessionCount = 10
    @State private var openSwipeRowID: String?
    @State private var isSelectingRecentSessions = false
    @State private var selectedRecentSessionIDs = Set<String>()
    @State private var selectedRecentSession: TrackedSession?
    @State private var sessionsPendingDeletion = Set<String>()
    @State private var recentSessionIDsAwaitingDeletion = Set<String>()
    @State private var isRecentSessionDeletionSnackbarDismissed = false
    @State private var recentSessionDeletionTask: Task<Void, Never>?
    @State private var isDeletingSessions = false
    @State private var isDeleteConfirmationPresented = false
    @State private var dashboardPeriod = DashboardPeriod.today
    @State private var dashboardCustomStart = Date()
    @State private var dashboardCustomEnd = Date()
    @FocusState private var isActivityFieldFocused: Bool
    @State private var activityFieldFrame = CGRect.zero

    var body: some View {
        TabView(selection: $selectedTab) {
            timerTab
                .tabItem { Label("Session", systemImage: "timer") }
                .tag(MainTab.session)

            TrackerDashboardView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd
            )
                .tabItem { Label("Time", systemImage: "chart.bar.xaxis") }
                .tag(MainTab.time)

            SleepTrackerView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd
            )
                .tabItem { Label("Sleep", systemImage: "bed.double") }
                .tag(MainTab.sleep)

            TrackerSettingsView(store: store)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(MainTab.settings)
        }
        .tint(TrackerTheme.accent)
        .safeAreaInset(edge: .top, spacing: 0) {
            if alarmService.isAlertPlaying || alarmService.playbackError != nil {
                VStack(alignment: .leading, spacing: 8) {
                    if alarmService.isAlertPlaying {
                        HStack {
                            Label(
                                store.activeSession?.timerMode == .stopwatch
                                    ? "Estimate reached"
                                    : "Timer complete",
                                systemImage: "bell.badge.fill"
                            )
                                .font(.headline)
                            Spacer()
                            Button("Stop alert") {
                                alarmService.stopAlert()
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                        Text("The session keeps counting overtime.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let playbackError = alarmService.playbackError {
                        HStack(alignment: .top) {
                            Text(playbackError)
                                .font(.caption)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Dismiss") {
                                alarmService.clearPlaybackError()
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial)
            }
        }
        .onOpenURL { url in
            if let mode = TimerWidgetRoute.timerMode(from: url) {
                selectedTab = .session
                timerMode = mode
            } else {
                GIDSignIn.sharedInstance.handle(url)
            }
        }
        .alert("Timer error", isPresented: errorPresented) {
            Button("OK", role: .cancel) {
                store.errorMessage = nil
            }
        } message: {
            Text(store.errorMessage ?? "An unknown error occurred.")
        }
        .onAppear {
            store.setAppIsForeground(scenePhase == .active)
        }
        .onChange(of: scenePhase) { phase in
            store.setAppIsForeground(phase == .active)
            if phase == .active {
                store.refreshFromPersistence()
                Task { await store.synchronize() }
            }
        }
        .onChange(of: selectedTab) { tab in
            openSwipeRowID = nil
            isActivityFieldFocused = false
            if tab != .session {
                cancelRecentSessionSelection()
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
                if store.activeSession == nil && !isSelectingRecentSessions {
                    Section {
                        HStack(spacing: 8) {
                            modeButton(
                                title: "Stopwatch",
                                mode: .stopwatch,
                                isSelected: timerMode == .stopwatch
                            )
                            modeButton(
                                title: "Timer",
                                mode: .timer,
                                isSelected: timerMode == .timer
                            )
                        }
                        .padding(4)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }

                Section {
                    if let activeSession = store.activeSession {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(activeSession.activity)
                                .font(.headline)
                            Text(activeSession.category)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(activeSession.timerMode == .timer ? "TIMER" : "STOPWATCH")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TimelineView(
                                .periodic(
                                    from: .now,
                                    by: activeSession.timerMode == .stopwatch ? 0.01 : 1
                                )
                            ) { context in
                                let elapsed = activeSession.elapsed(at: context.date)
                                if activeSession.timerMode == .timer,
                                   let estimate = activeSession.estimatedDurationSeconds {
                                    let remaining = Double(estimate) - elapsed
                                    VStack(spacing: 2) {
                                        Text(remaining >= 0
                                            ? TimerClockFormatter.string(from: remaining)
                                            : "+\(TimerClockFormatter.string(from: -remaining))")
                                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                        Text(remaining > 0 ? "remaining" : remaining < 0 ? "over estimate" : "time reached")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(remaining >= 0 ? "Time remaining" : "Over estimate")
                                } else {
                                    Text(TimerClockFormatter.stopwatch(from: elapsed))
                                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .accessibilityLabel("Duration")
                                }
                            }
                            Text("Paused time is recorded as interruption.")
                                .font(.caption)
                                .foregroundStyle(.secondary)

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
                                        if await store.stop() != nil {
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
                            Text("Good night 🌙")
                                .font(.headline)
                        } else {
                            HStack(spacing: 10) {
                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                                TextField("What are you doing?", text: $activity)
                                    .textInputAutocapitalization(.sentences)
                                    .focused($isActivityFieldFocused)
                                    .background {
                                        GeometryReader { geometry in
                                            Color.clear.preference(
                                                key: ActivityFieldFramePreferenceKey.self,
                                                value: geometry.frame(in: .named("timerTabList"))
                                            )
                                        }
                                    }
                            }
                        }

                        Picker("Category", selection: $category) {
                            ForEach(store.categories, id: \.self) { item in
                                Text(item).tag(item)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: category) { selectedCategory in
                            if selectedCategory == ActivityCategory.sleep.rawValue {
                                activity = ""
                                isActivityFieldFocused = false
                            }
                        }

                        Button {
                            isActivityFieldFocused = false
                            isEstimateSheetPresented = true
                        } label: {
                            HStack {
                                Text("Estimate")
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(timerMode == .stopwatch && !includesEstimate
                                    ? "Add"
                                    : estimateDurationLabel)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(
                            timerMode == .stopwatch && !includesEstimate
                                ? "Not set"
                                : estimateDurationLabel
                        )
                        .sheet(isPresented: $isEstimateSheetPresented) {
                            NavigationStack {
                                VStack(spacing: 8) {
                                    Picker(
                                        "Notification sound",
                                        selection: Binding(
                                            get: {
                                                TimerAlarmStyle(rawValue: alarmStyleRawValue) ?? .soft
                                            },
                                            set: { alarmStyleRawValue = $0.rawValue }
                                        )
                                    ) {
                                        ForEach(TimerAlarmStyle.allCases) { style in
                                            Text(style.title).tag(style)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .padding(.horizontal, 12)

                                    Button {
                                        alarmService.previewAlarm(
                                            style: TimerAlarmStyle(
                                                rawValue: alarmStyleRawValue
                                            ) ?? .soft
                                        )
                                    } label: {
                                        Label("Preview alert", systemImage: "speaker.wave.2.fill")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .buttonStyle(.bordered)
                                    .padding(.horizontal, 12)

                                    DurationWheel(
                                        hours: $estimateHours,
                                        minutes: $estimateMinutes,
                                        seconds: $estimateSeconds
                                    )

                                    Button {
                                        finishEstimateSelection()
                                    } label: {
                                        Text("Set Estimate")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .font(.headline)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .padding(.horizontal, 12)

                                    Button {
                                        clearEstimateSelection()
                                    } label: {
                                        Text("Clear")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .font(.headline)
                                    }
                                    .buttonStyle(.bordered)
                                    .padding(.horizontal, 12)

                                    Spacer(minLength: 0)
                                }
                                .padding(.top, 8)
                                .navigationTitle("Estimate")
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .topBarTrailing) {
                                        Button("Done") {
                                            finishEstimateSelection()
                                        }
                                        .fontWeight(.semibold)
                                    }
                                }
                            }
                            .presentationDetents([.height(560)])
                            .presentationDragIndicator(.visible)
                        }

                        Button {
                            isActivityFieldFocused = false
                            store.start(
                                activity: activity,
                                category: category,
                                timerMode: timerMode,
                                estimatedDurationSeconds: configuredEstimateSeconds
                            )
                            if store.activeSession != nil {
                                activity = ""
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text(timerMode == .timer ? "Start Timer" : "Start Stopwatch")
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(
                            (category != ActivityCategory.sleep.rawValue &&
                                activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ||
                                ((timerMode == .timer || includesEstimate) &&
                                    configuredEstimateSeconds == nil)
                        )
                    }
                }
                Section("Recent sessions") {
                    if recentSessions.isEmpty {
                        Text(recentSessionIDsAwaitingDeletion.isEmpty
                            ? "Completed sessions will appear here."
                            : "Your sessions are queued for deletion.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recentSessions.prefix(visibleRecentSessionCount)) { session in
                            SwipeToDeleteRow(
                                id: session.id,
                                openRowID: $openSwipeRowID,
                                isEnabled: !isSelectingRecentSessions && !isDeletingSessions,
                                interactiveSwipe: true,
                                deleteColor: .green,
                                onDelete: {
                                    queueRecentSessionDeletion([session.id])
                                }
                            ) {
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
                                            .lineLimit(2)
                                        Text("\(session.category) · \(TrackerCalendar.formatTimestamp(session.startedAt)) · \(TimerClockFormatter.string(from: session.duration))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .contentShape(Rectangle())
                                .accessibilityHint("Tap to view details. Touch and hold to select for deletion.")
                                .onLongPressGesture {
                                    guard !isDeletingSessions else { return }
                                    isSelectingRecentSessions = true
                                    selectedRecentSessionIDs.insert(session.id)
                                }
                                .onTapGesture {
                                    guard !isDeletingSessions else { return }
                                    if isSelectingRecentSessions {
                                        toggleRecentSessionSelection(session.id)
                                    } else {
                                        selectedRecentSession = session
                                    }
                                }
                            }
                        }
                        if recentSessions.count > visibleRecentSessionCount {
                            Button("Show \(min(10, recentSessions.count - visibleRecentSessionCount)) more") {
                                visibleRecentSessionCount = min(
                                    visibleRecentSessionCount + 10,
                                    recentSessions.count
                                )
                            }
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(TrackerTheme.accent)
                        }
                    }
                }
            }
            .coordinateSpace(name: "timerTabList")
            .scrollDismissesKeyboard(.interactively)
            .onPreferenceChange(ActivityFieldFramePreferenceKey.self) { frame in
                activityFieldFrame = frame
            }
            .simultaneousGesture(
                SpatialTapGesture().onEnded { tap in
                    guard isActivityFieldFocused,
                          !activityFieldFrame.contains(tap.location) else {
                        return
                    }
                    isActivityFieldFocused = false
                }
            )
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !recentSessionIDsAwaitingDeletion.isEmpty &&
                    !isRecentSessionDeletionSnackbarDismissed {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(TrackerTheme.accent)
                        Text(isDeletingSessions
                            ? "Deleting…"
                            : "\(recentSessionIDsAwaitingDeletion.count == 1 ? "Session" : "Sessions") deleted")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Button("Undo", action: undoRecentSessionDeletion)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(TrackerTheme.accent)
                            .disabled(isDeletingSessions)

                        Button {
                            dismissRecentSessionDeletionSnackbar()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .disabled(isDeletingSessions)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if isSelectingRecentSessions {
                    SessionSelectionBar(
                        selectedCount: selectedRecentSessionIDs.count,
                        isDeleting: isDeletingSessions
                    ) {
                        sessionsPendingDeletion = selectedRecentSessionIDs
                        isDeleteConfirmationPresented = true
                    }
                }
            }
            .navigationTitle("Session")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingRecentSessions {
                        Button("Cancel") {
                            cancelRecentSessionSelection()
                        }
                        .disabled(isDeletingSessions)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.sessions.map(\.id))
            .animation(.easeInOut(duration: 0.18), value: recentSessionIDsAwaitingDeletion)
            .refreshable { await store.synchronize() }
            .sheet(item: $selectedRecentSession) { session in
                SessionSummarySheet(session: session)
                    .presentationDetents([.medium, .large])
            }
        }
        .alert("Delete sessions?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive) {
                deletePendingSessions()
            }
            Button("Cancel", role: .cancel) {
                sessionsPendingDeletion.removeAll()
            }
        } message: {
            Text("You can undo for 3 seconds before the deletion is synced to your Google Sheet.")
        }
    }

    private var recentSessions: [TrackedSession] {
        store.sessions.filter { !recentSessionIDsAwaitingDeletion.contains($0.id) }
    }

    private var configuredEstimateSeconds: Int? {
        guard timerMode == .timer || includesEstimate else { return nil }
        let duration = estimateHours * 60 * 60 + estimateMinutes * 60 + estimateSeconds
        return duration > 0 && duration <= 24 * 60 * 60 ? duration : nil
    }

    private func modeButton(
        title: String,
        mode: SessionTimerMode,
        isSelected: Bool
    ) -> some View {
        Button {
            timerMode = mode
            if mode == .timer {
                includesEstimate = true
            }
        } label: {
            Text(title)
                .font(.headline)
                .foregroundStyle(isSelected ? .white : .secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(TrackerTheme.accent)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var estimateDurationLabel: String {
        if estimateHours > 0 {
            return estimateMinutes > 0
                ? "\(estimateHours) hr \(estimateMinutes) min"
                : "\(estimateHours) hr"
        }
        if estimateMinutes > 0 {
            return estimateSeconds > 0
                ? "\(estimateMinutes) min \(estimateSeconds) sec"
                : "\(estimateMinutes) min"
        }
        return "\(estimateSeconds) sec"
    }

    private func finishEstimateSelection() {
        if timerMode == .stopwatch {
            includesEstimate = configuredEstimateSeconds != nil
        }
        isEstimateSheetPresented = false
    }

    private func clearEstimateSelection() {
        estimateHours = 0
        estimateMinutes = 0
        estimateSeconds = 0
        includesEstimate = false
        isEstimateSheetPresented = false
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

    private struct DurationWheel: View {
        @Binding var hours: Int
        @Binding var minutes: Int
        @Binding var seconds: Int

        var body: some View {
            HStack(spacing: 0) {
                Picker("Hours", selection: $hours) {
                    ForEach(0...24, id: \.self) { hour in
                        Text("\(hour) hours").tag(hour)
                    }
                }
                .labelsHidden()
                .pickerStyle(.wheel)
                .accessibilityLabel("Hours")
                .frame(maxWidth: .infinity)
                .onChange(of: hours) { newHours in
                    if newHours == 24 {
                        minutes = 0
                        seconds = 0
                    }
                }

                Picker("Minutes", selection: $minutes) {
                    ForEach(0..<60, id: \.self) { minute in
                        Text("\(minute) min").tag(minute)
                    }
                }
                .labelsHidden()
                .pickerStyle(.wheel)
                .accessibilityLabel("Minutes")
                .frame(maxWidth: .infinity)
                .disabled(hours == 24)

                Picker("Seconds", selection: $seconds) {
                    ForEach(0..<60, id: \.self) { second in
                        Text("\(second) sec").tag(second)
                    }
                }
                .labelsHidden()
                .pickerStyle(.wheel)
                .accessibilityLabel("Seconds")
                .frame(maxWidth: .infinity)
                .disabled(hours == 24)
            }
            .frame(height: 210)
            .clipped()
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
        queueRecentSessionDeletion(sessionIDs)
    }

    private func queueRecentSessionDeletion(_ sessionIDs: Set<String>) {
        guard !sessionIDs.isEmpty,
              !isDeletingSessions,
              !sessionIDs.isDisjoint(with: recentSessionIDsAwaitingDeletion) else {
            return
        }

        withAnimation(.easeInOut(duration: 0.18)) {
            recentSessionIDsAwaitingDeletion.formUnion(sessionIDs)
        }
        isRecentSessionDeletionSnackbarDismissed = false
        selectedRecentSessionIDs.subtract(sessionIDs)
        sessionsPendingDeletion.removeAll()
        if selectedRecentSessionIDs.isEmpty {
            isSelectingRecentSessions = false
        }

        recentSessionDeletionTask?.cancel()
        recentSessionDeletionTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 3_000_000_000)
            } catch {
                return
            }

            let idsToDelete = recentSessionIDsAwaitingDeletion
            guard !idsToDelete.isEmpty else { return }

            isDeletingSessions = true
            let deleted = await store.deleteSessions(idsToDelete)
            if deleted {
                recentSessionIDsAwaitingDeletion.subtract(idsToDelete)
                visibleRecentSessionCount = min(visibleRecentSessionCount, recentSessions.count)
            } else {
                recentSessionIDsAwaitingDeletion.subtract(idsToDelete)
            }
            isDeletingSessions = false
            recentSessionDeletionTask = nil
        }
    }

    private func undoRecentSessionDeletion() {
        guard !isDeletingSessions else { return }
        recentSessionDeletionTask?.cancel()
        recentSessionDeletionTask = nil
        isRecentSessionDeletionSnackbarDismissed = false
        withAnimation(.easeInOut(duration: 0.18)) {
            recentSessionIDsAwaitingDeletion.removeAll()
        }
    }

    private func dismissRecentSessionDeletionSnackbar() {
        guard !isDeletingSessions else { return }
        withAnimation(.easeInOut(duration: 0.18)) {
            isRecentSessionDeletionSnackbarDismissed = true
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

}
