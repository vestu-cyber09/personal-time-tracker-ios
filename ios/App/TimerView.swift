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

    private struct RecentSessionEntry: Identifiable {
        let session: TrackedSession
        let start: Date
        let end: Date

        var id: String { session.id }
        var duration: TimeInterval { session.duration }
        var date: Date {
            session.category.caseInsensitiveCompare("Sleep") == .orderedSame
                ? (session.endedAt ?? end)
                : start
        }
    }

    private struct RecentSessionDayGroup: Identifiable {
        let id: String
        let date: Date
        let entries: [RecentSessionEntry]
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
    @State private var isActiveEstimateSheetPresented = false
    @AppStorage(TimerAlarmNotifications.alarmStyleKey)
    private var alarmStyleRawValue = TimerAlarmStyle.vibration.rawValue
    @State private var visibleRecentSessionCount = 10
    @State private var isSelectingRecentSessions = false
    @State private var selectedRecentSessionIDs = Set<String>()
    @State private var selectedRecentSession: TrackedSession?
    @State private var sessionsPendingDeletion = Set<String>()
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
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .center)
                .background(.regularMaterial)
                .padding(.horizontal, 16)
                .padding(.top, 8)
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
                if store.activeSession == nil &&
                    store.pausedSessionsForDisplay.isEmpty &&
                    !isSelectingRecentSessions {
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
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(activeSession.activity)
                                    .font(.headline)
                                    .lineLimit(2)
                                Text(activeSession.category)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        Color(uiColor: .secondarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(Color.primary.opacity(0.16), lineWidth: 1)
                                    }
                                    .fixedSize()
                            }
                            let completedTaskWork = store.completedTaskWork(
                                for: activeSession,
                                at: Date()
                            )
                            TimelineView(
                                .periodic(
                                    from: .now,
                                    by: activeSession.timerMode == .stopwatch ? 0.01 : 1
                                )
                            ) { context in
                                let sessionElapsed = activeSession.elapsed(at: context.date)
                                let elapsed = activeSession.timerMode == .stopwatch
                                    ? completedTaskWork + sessionElapsed
                                    : sessionElapsed
                                if TimerDisplayMode.displayMode(
                                    timerMode: activeSession.timerMode,
                                    estimateSeconds: activeSession.estimatedDurationSeconds
                                ) == .countdown,
                                   let estimate = activeSession.estimatedDurationSeconds {
                                    let remaining = Double(estimate) - sessionElapsed
                                    VStack(spacing: 2) {
                                        Text(remaining >= 0
                                            ? TimerClockFormatter.string(from: remaining)
                                            : "+\(TimerClockFormatter.string(from: -remaining))")
                                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                        if remaining >= 0 {
                                            Text(remaining > 0 ? "remaining" : "time reached")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(remaining >= 0 ? "Time remaining" : "Elapsed time")
                                } else {
                                    Text(TimerClockFormatter.stopwatch(from: elapsed))
                                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .accessibilityLabel("Duration")
                                }
                            }
                            if activeSession.isPaused {
                                Button {
                                    openActiveEstimateSheet(for: activeSession)
                                } label: {
                                    HStack {
                                        Text("Estimate")
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text(activeSession.estimatedDurationSeconds
                                            .map { TimerClockFormatter.string(from: TimeInterval($0)) }
                                            ?? "Add")
                                            .foregroundStyle(.secondary)
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .sheet(isPresented: $isActiveEstimateSheetPresented) {
                                    NavigationStack {
                                        VStack(spacing: 8) {
                                            DurationWheel(
                                                hours: $estimateHours,
                                                minutes: $estimateMinutes,
                                                seconds: $estimateSeconds
                                            )
                                            Button {
                                                finishActiveEstimateSelection()
                                            } label: {
                                                Text("Set Estimate")
                                                    .frame(maxWidth: .infinity, minHeight: 44)
                                                    .font(.headline)
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .padding(.horizontal, 12)
                                            .disabled(selectedEstimateSeconds == nil)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.top, 8)
                                        .navigationTitle("Estimate")
                                        .navigationBarTitleDisplayMode(.inline)
                                        .toolbar {
                                            ToolbarItem(placement: .topBarTrailing) {
                                                Button("Done") {
                                                    finishActiveEstimateSelection()
                                                }
                                                .fontWeight(.semibold)
                                            }
                                        }
                                    }
                                    .presentationDetents([.height(460)])
                                    .presentationDragIndicator(.visible)
                                }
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
                                        if await store.stop() != nil {
                                            activity = ""
                                            clearEstimateSelection()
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
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if activeSession.isPaused {
                                Button {
                                    Task { await store.togglePause() }
                                } label: {
                                    Label("Resume", systemImage: "play.fill")
                                }
                                .tint(TrackerTheme.accent)
                            }
                        }
                    } else if store.pausedSessionsForDisplay.isEmpty {
                        if category == ActivityCategory.sleep.rawValue {
                            Text(ActivityCategory.sleepActivityTitle)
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
                                Text(configuredEstimateSeconds == nil ? "Add" : estimateDurationLabel)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(
                            configuredEstimateSeconds == nil ? "Not set" : estimateDurationLabel
                        )
                        .sheet(isPresented: $isEstimateSheetPresented) {
                            NavigationStack {
                                VStack(spacing: 8) {
                                    DurationWheel(
                                        hours: $estimateHours,
                                        minutes: $estimateMinutes,
                                        seconds: $estimateSeconds
                                    )

                                    NavigationLink {
                                        AlarmSoundSelectionView(
                                            selectedStyleRawValue: $alarmStyleRawValue,
                                            onPreview: { alarmService.previewAlarm(style: $0) },
                                            onDisappear: {
                                                alarmService.stopAlert(cancelScheduledAlarm: false)
                                            }
                                        )
                                    } label: {
                                        HStack(spacing: 12) {
                                            Label("Notification sound", systemImage: "bell")
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                                .fixedSize(horizontal: true, vertical: false)
                                            Spacer(minLength: 8)
                                            Text(selectedAlarmStyle.title)
                                                .foregroundStyle(TrackerTheme.accent)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                                .frame(maxWidth: .infinity, alignment: .trailing)
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.tertiary)
                                        }
                                        .padding(.horizontal, 14)
                                        .frame(maxWidth: .infinity, minHeight: 60)
                                        .background(
                                            Color(uiColor: .secondarySystemGroupedBackground),
                                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        )
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, 12)
                                    .simultaneousGesture(
                                        TapGesture().onEnded {
                                            alarmService.previewAlarm(style: selectedAlarmStyle)
                                        }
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
                                    .disabled(
                                        estimateHours == 0 &&
                                            estimateMinutes == 0 &&
                                            estimateSeconds == 0 &&
                                            !includesEstimate
                                    )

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
                            .presentationDetents([.height(460)])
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
                if !store.pausedSessionsForDisplay.isEmpty {
                    Section("Paused sessions") {
                        ForEach(store.pausedSessionsForDisplay) { session in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(session.activityListTitle)
                                        .font(.headline)
                                    Text(session.category)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "play.fill")
                                    .foregroundStyle(TrackerTheme.accent)
                            }
                            .contentShape(Rectangle())
                            .accessibilityElement(children: .combine)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    Task { await store.resumePausedSession(id: session.id) }
                                } label: {
                                    Label("Resume", systemImage: "play.fill")
                                }
                                .tint(TrackerTheme.accent)
                                .disabled(store.activeSession != nil)
                            }
                            .accessibilityHint(
                                store.activeSession == nil
                                    ? "Swipe right to resume this paused session."
                                    : "Stop or pause the current activity before resuming."
                            )
                        }
                    }
                }
                Section("Recent sessions") {
                    if recentSessions.isEmpty {
                        Text(store.isSessionDeletionUndoAvailable
                            ? "Your sessions are queued for deletion."
                            : "Completed sessions will appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recentSessionGroups) { group in
                            Text(TrackerCalendar.formatDay(group.date))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)

                            ForEach(group.entries) { entry in
                                let session = entry.session
                                SwipeToDeleteRow(
                                    isEnabled: !isSelectingRecentSessions,
                                    onDelete: {
                                        queueRecentSessionDeletion([session.id])
                                    },
                                    onContinue: store.activeSession == nil
                                        ? { store.continueCompletedSession(session) }
                                        : nil
                                ) {
                                    HStack(alignment: .top, spacing: 12) {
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
                                        VStack(spacing: 3) {
                                            Text(TrackerCalendar.formatClock(entry.start))
                                            Text(TrackerCalendar.formatClock(entry.end))
                                        }
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(session.activityListTitle)
                                                .font(.headline)
                                                .lineLimit(2)
                                            Text(session.category)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer(minLength: 0)
                                        Text(TrackerCalendar.formatDuration(entry.duration))
                                            .font(.caption.monospacedDigit())
                                    }
                                    .padding(.vertical, 4)
                                    .contentShape(Rectangle())
                                    .accessibilityElement(children: .combine)
                                    .accessibilityHint("Tap to view details. Touch and hold to select for deletion.")
                                    .onTapOrLongPress(
                                        onTap: {
                                            if isSelectingRecentSessions {
                                                toggleRecentSessionSelection(session.id)
                                            } else {
                                                selectedRecentSession = session
                                            }
                                        },
                                        onLongPress: {
                                            isSelectingRecentSessions = true
                                            selectedRecentSessionIDs.insert(session.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                    if recentSessions.count > visibleRecentSessionCount {
                        Button(action: showMoreRecentSessions) {
                            Text("Show \(min(10, recentSessions.count - visibleRecentSessionCount)) more")
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(TrackerTheme.accent)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id("recent-sessions-show-more")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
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
                VStack(spacing: 0) {
                    if store.isSessionDeletionUndoAvailable {
                        SessionDeletionUndoBar(store: store)
                    }
                    if isSelectingRecentSessions {
                        SessionSelectionBar(selectedCount: selectedRecentSessionIDs.count) {
                            sessionsPendingDeletion = selectedRecentSessionIDs
                            isDeleteConfirmationPresented = true
                        }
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
                    }
                }
            }
            .animation(.easeInOut(duration: 0.18), value: store.sessionsForDisplay.map(\.id))
            .animation(.easeInOut(duration: 0.18), value: store.pendingSessionDeletionIDs)
            .animation(.easeInOut(duration: 0.18), value: store.isSessionDeletionUndoAvailable)
            .refreshable { await store.synchronize() }
            .sheet(item: $selectedRecentSession) { session in
                SessionSummarySheet(session: session, otherSessions: store.sessionsForAnalysis)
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

    private var recentSessions: [RecentSessionEntry] {
        store.sessionsForDisplay
            .compactMap { session -> RecentSessionEntry? in
                guard let end = session.endedAt, end > session.startedAt else { return nil }
                return RecentSessionEntry(session: session, start: session.startedAt, end: end)
            }
            .sorted { $0.start > $1.start }
    }

    private func showMoreRecentSessions() {
        withAnimation(.easeInOut(duration: 0.18)) {
            visibleRecentSessionCount = min(
                visibleRecentSessionCount + 10,
                recentSessions.count
            )
        }
    }

    private var recentSessionGroups: [RecentSessionDayGroup] {
        let visibleSessions = Array(recentSessions.prefix(visibleRecentSessionCount))
        let groupedSessions = Dictionary(
            grouping: visibleSessions,
            by: { TrackerCalendar.dateKey($0.date) }
        )
        return groupedSessions.compactMap { dateKey, entries in
            guard let firstEntry = entries.first else { return nil }
            return RecentSessionDayGroup(
                id: dateKey,
                date: TrackerCalendar.date(from: dateKey) ?? firstEntry.date,
                entries: entries.sorted { $0.start > $1.start }
            )
        }
        .sorted { $0.date > $1.date }
    }

    private var configuredEstimateSeconds: Int? {
        guard timerMode == .timer || includesEstimate else { return nil }
        return selectedEstimateSeconds
    }

    private var selectedEstimateSeconds: Int? {
        let duration = estimateHours * 60 * 60 + estimateMinutes * 60 + estimateSeconds
        return duration > 0 && duration <= 24 * 60 * 60 ? duration : nil
    }

    private var selectedAlarmStyle: TimerAlarmStyle {
        TimerAlarmStyle(rawValue: alarmStyleRawValue) ?? .vibration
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
        guard selectedEstimateSeconds != nil else {
            clearEstimateSelection()
            return
        }
        if timerMode == .stopwatch {
            includesEstimate = true
        }
        isEstimateSheetPresented = false
    }

    private func openActiveEstimateSheet(for session: TrackedSession) {
        let duration = session.estimatedDurationSeconds ?? 0
        estimateHours = duration / 3_600
        estimateMinutes = (duration % 3_600) / 60
        estimateSeconds = duration % 60
        isActiveEstimateSheetPresented = true
    }

    private func finishActiveEstimateSelection() {
        guard let estimateSeconds = selectedEstimateSeconds else { return }
        store.updateActiveSessionEstimate(estimateSeconds)
        isActiveEstimateSheetPresented = false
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
                HStack(spacing: 2) {
                    Spacer(minLength: 0)
                    Picker("Hours", selection: $hours) {
                        ForEach(0...24, id: \.self) { hour in
                            Text("\(hour)")
                                .font(.body.weight(.semibold))
                                .tag(hour)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.wheel)
                    .accessibilityLabel("Hours")
                    .frame(width: 56)
                    Text("hours")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .onChange(of: hours) { newHours in
                    if newHours == 24 {
                        minutes = 0
                        seconds = 0
                    }
                }

                HStack(spacing: 2) {
                    Spacer(minLength: 0)
                    Picker("Minutes", selection: $minutes) {
                        ForEach(0..<60, id: \.self) { minute in
                            Text("\(minute)")
                                .font(.body.weight(.semibold))
                                .tag(minute)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.wheel)
                    .accessibilityLabel("Minutes")
                    .frame(width: 56)
                    .disabled(hours == 24)
                    Text("min")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)

                HStack(spacing: 2) {
                    Spacer(minLength: 0)
                    Picker("Seconds", selection: $seconds) {
                        ForEach(0..<60, id: \.self) { second in
                            Text("\(second)")
                                .font(.body.weight(.semibold))
                                .tag(second)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.wheel)
                    .accessibilityLabel("Seconds")
                    .frame(width: 56)
                    .disabled(hours == 24)
                    Text("sec")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: 210)
            .background(alignment: .center) {
                Capsule()
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .padding(.horizontal, 8)
                    .frame(height: 50)
            }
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
        guard !sessionIDs.isEmpty else { return }
        store.queueSessionDeletion(sessionIDs)
        selectedRecentSessionIDs.subtract(sessionIDs)
        sessionsPendingDeletion.removeAll()
        if selectedRecentSessionIDs.isEmpty {
            isSelectingRecentSessions = false
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

}

private struct AlarmSoundSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding private var selectedStyleRawValue: String
    @State private var draftStyle: TimerAlarmStyle
    @State private var orderedStyles: [TimerAlarmStyle]
    @State private var editMode: EditMode = .inactive
    private let onPreview: (TimerAlarmStyle) -> Void
    private let onDisappear: () -> Void

    init(
        selectedStyleRawValue: Binding<String>,
        onPreview: @escaping (TimerAlarmStyle) -> Void,
        onDisappear: @escaping () -> Void
    ) {
        _selectedStyleRawValue = selectedStyleRawValue
        _draftStyle = State(
            initialValue: TimerAlarmStyle(rawValue: selectedStyleRawValue.wrappedValue)
                ?? .vibration
        )
        _orderedStyles = State(initialValue: TimerAlarmNotifications.orderedStyles)
        self.onPreview = onPreview
        self.onDisappear = onDisappear
    }

    var body: some View {
        List {
            ForEach(orderedStyles) { style in
                SwipeToDeleteRow(
                    onDelete: {
                        deleteStyle(style)
                    }
                ) {
                    Button {
                        draftStyle = style
                        onPreview(style)
                    } label: {
                        HStack {
                            Text(style.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            if draftStyle == style {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(TrackerTheme.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .onLongPressGesture {
                    editMode = .active
                }
            }
            .onMove { offsets, destination in
                orderedStyles.move(fromOffsets: offsets, toOffset: destination)
                TimerAlarmNotifications.saveStyleOrder(orderedStyles)
            }
        }
        .environment(\.editMode, $editMode)
        .listStyle(.insetGrouped)
        .onDisappear(perform: onDisappear)
        .navigationTitle("Sound")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Set") {
                    selectedStyleRawValue = draftStyle.rawValue
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
        .tint(TrackerTheme.accent)
    }

    private func deleteStyle(_ style: TimerAlarmStyle) {
        if draftStyle == style {
            draftStyle = orderedStyles.first(where: { $0 != style }) ?? .vibration
        }
        orderedStyles.removeAll { $0 == style }
        TimerAlarmNotifications.removeStyle(style)
        TimerAlarmNotifications.saveStyleOrder(orderedStyles)
    }
}
