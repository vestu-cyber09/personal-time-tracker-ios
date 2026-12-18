import GoogleSignIn
import SwiftUI
import UIKit

private struct RecentSessionScrollMetrics: Equatable {
    var thirdSessionBottom: CGFloat? = nil
    var viewportHeight: CGFloat? = nil
}

private struct RecentSessionScrollMetricsPreferenceKey: PreferenceKey {
    static var defaultValue = RecentSessionScrollMetrics()

    static func reduce(
        value: inout RecentSessionScrollMetrics,
        nextValue: () -> RecentSessionScrollMetrics
    ) {
        let nextMetrics = nextValue()
        if let nextBottom = nextMetrics.thirdSessionBottom {
            value.thirdSessionBottom = nextBottom
        }
        if let nextHeight = nextMetrics.viewportHeight {
            value.viewportHeight = nextHeight
        }
    }
}

private struct EstimateProgressBar: View {
    let progress: Double
    let label: String
    let accessibilityDescription: String

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.2))
                Capsule()
                    .fill(TrackerTheme.accent)
                    .frame(width: geometry.size.width * CGFloat(min(max(progress, 0), 1)))
                Text(label)
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(progress >= 0.12 ? Color.white : TrackerTheme.accent)
                    .padding(.leading, 6)
            }
            .clipShape(Capsule())
        }
        .frame(height: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }
}

private struct EstimateProgressPreview: View {
    let session: TrackedSession

    var body: some View {
        let elapsed = session.elapsed(at: Date())
        let estimate = session.estimatedDurationSeconds.flatMap { seconds in
            seconds > 0 ? TimeInterval(seconds) : nil
        }
        let progress = estimate.map { min(max(elapsed / $0, 0), 1) } ?? 0

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Estimate")
                    .foregroundStyle(.primary)
                Spacer(minLength: 4)
                Text(estimate.map { TimerClockFormatter.string(from: $0) } ?? "Add")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            if let estimate {
                let percentage = String(format: "%.2f%%", progress * 100)
                EstimateProgressBar(
                    progress: progress,
                    label: percentage,
                    accessibilityDescription: "\(percentage) completed"
                )
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private enum EstimateProgressMetric: Equatable {
    case spent
    case remaining
}

private struct EstimateProgressDetailsView<EditorDestination: View>: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMetric = EstimateProgressMetric.spent

    let session: TrackedSession
    let elapsed: TimeInterval
    let editDestination: EditorDestination

    private var estimate: TimeInterval? {
        session.estimatedDurationSeconds.flatMap { seconds in
            seconds > 0 ? TimeInterval(seconds) : nil
        }
    }

    private var progress: Double {
        guard let estimate, estimate > 0 else { return 0 }
        return min(max(elapsed / estimate, 0), 1)
    }

    private var progressPercent: Double {
        progress * 100
    }

    private var selectedProgress: Double {
        guard estimate != nil else { return 0 }
        return selectedMetric == .spent ? progress : 1 - progress
    }

    private var selectedProgressPercent: Double {
        if selectedMetric == .spent {
            return progressPercent
        }
        return estimate == nil ? 0 : 100 - progressPercent
    }

    private var remaining: TimeInterval? {
        estimate.map { max(0, $0 - elapsed) }
    }

    private var overEstimateBy: TimeInterval? {
        guard let estimate, elapsed > estimate else { return nil }
        return elapsed - estimate
    }

    private var totalEstimateChange: Int? {
        guard let initial = session.initialEstimatedDurationSeconds,
              let current = session.estimatedDurationSeconds else {
            return nil
        }
        return current - initial
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                overviewCard

                if session.sessionEstimateChangeCount > 0 {
                    estimateChangeCard
                }

                NavigationLink(destination: editDestination) {
                    Label("Edit estimate", systemImage: "pencil")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(TrackerTheme.accent)
                        .background(
                            TrackerTheme.accent.opacity(0.32),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .background(TrackerTheme.surface)
        .navigationTitle("Estimate")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") {
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
    }

    private var overviewCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: selectedProgress)
                    .stroke(
                        TrackerTheme.accent,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    Text(
                        estimate == nil
                            ? "—"
                            : String(format: "%.2f%%", selectedProgressPercent)
                    )
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                    Text(estimate == nil
                        ? "No estimate"
                        : selectedMetric == .spent ? "Completed" : "Remaining")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 116, height: 116)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                estimate == nil
                    ? "No estimate set"
                    : "\(String(format: "%.2f", selectedProgressPercent)) percent " +
                        (selectedMetric == .spent ? "completed" : "remaining")
            )

            Rectangle()
                .fill(Color.primary.opacity(0.1))
                .frame(width: 1, height: 112)

            VStack(alignment: .leading, spacing: 8) {
                Text("Estimated time")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(estimate.map { TimerClockFormatter.string(from: $0) } ?? "Not set")
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                metricLegend(
                    title: "Spent",
                    value: TimerClockFormatter.string(from: elapsed),
                    color: TrackerTheme.accent,
                    isSelected: selectedMetric == .spent
                ) {
                    selectedMetric = .spent
                }
                metricLegend(
                    title: overEstimateBy == nil ? "Remaining" : "Over",
                    value: overEstimateBy.map { TimerClockFormatter.string(from: $0) }
                        ?? remaining.map { TimerClockFormatter.string(from: $0) }
                        ?? "—",
                    color: overEstimateBy == nil ? Color.gray : Color.orange,
                    isSelected: selectedMetric == .remaining
                ) {
                    selectedMetric = .remaining
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(
            TrackerTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    private var estimateChangeCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(TrackerTheme.accent)
                .frame(width: 44, height: 44)
                .background(
                    TrackerTheme.accent.opacity(0.18),
                    in: RoundedRectangle(cornerRadius: 10)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text("Estimate changed")
                    .font(.headline)
                Text(estimateChangeDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TrackerTheme.accent.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(TrackerTheme.accent.opacity(0.45), lineWidth: 1)
        }
    }

    private var estimateChangeDescription: String {
        let count = session.sessionEstimateChangeCount
        let countLabel = "\(count) \(count == 1 ? "time" : "times")"
        guard let totalEstimateChange else { return countLabel }
        let sign = totalEstimateChange >= 0 ? "+" : "−"
        let change = TimerClockFormatter.string(from: TimeInterval(abs(totalEstimateChange)))
        return "\(countLabel) (Total change: \(sign)\(change))"
    }

    private func metricLegend(
        title: String,
        value: String,
        color: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isSelected ? color : Color.secondary.opacity(0.7))
                    .frame(width: 7, height: 7)
                Text(title)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                Spacer(minLength: 4)
                Text(value)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(isSelected ? color : Color.primary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(value)")
        .accessibilityHint("Show \(title.lowercased()) as a percentage in the progress ring.")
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
    @Namespace private var sessionContinuationNamespace
    @State private var selectedTab = MainTab.session
    @State private var activity = ""
    @State private var category = ActivityCategory.business.rawValue
    @State private var timerMode = SessionTimerMode.stopwatch
    @State private var estimateHours = 0
    @State private var estimateMinutes = 0
    @State private var estimateSeconds = 0
    @State private var includesEstimate = false
    @State private var isEstimateSelectionConfirmed = false
    @State private var continuationTaskID: String?
    @State private var isEstimateSheetPresented = false
    @State private var isActiveEstimateDetailsPresented = false
    @AppStorage(TimerAlarmNotifications.alarmStyleKey)
    private var alarmStyleRawValue = TimerAlarmStyle.vibration.rawValue
    @State private var visibleRecentSessionCount = 10
    @State private var shouldShowScrollToTop = false
    @State private var shouldScrollToSessionTop = false
    @State private var isSelectingRecentSessions = false
    @State private var selectedRecentSessionIDs = Set<String>()
    @State private var selectedRecentSession: TrackedSession?
    @State private var sessionsPendingDeletion = Set<String>()
    @State private var isDeleteConfirmationPresented = false
    @State private var continuationSourceGeometryID: String?
    @State private var dashboardPeriod = DashboardPeriod.today
    @State private var dashboardCustomStart = Date()
    @State private var dashboardCustomEnd = Date()
    @FocusState private var isActivityFieldFocused: Bool

    var body: some View {
        TabView(selection: $selectedTab) {
            timerTab
                .tabItem { Label("Session", systemImage: "timer") }
                .tag(MainTab.session)

            TrackerDashboardView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd,
                continuationNamespace: sessionContinuationNamespace
            )
                .tabItem { Label("Time", systemImage: "chart.bar.xaxis") }
                .tag(MainTab.time)

            SleepTrackerView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd,
                continuationNamespace: sessionContinuationNamespace
            )
                .tabItem { Label("Sleep", systemImage: "bed.double") }
                .tag(MainTab.sleep)

            TrackerSettingsView(store: store)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(MainTab.settings)
        }
        .tint(TrackerTheme.accent)
        .toolbarBackground(TrackerTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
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
        .onChange(of: store.pendingSessionContinuationRequest?.id) { requestID in
            guard let requestID,
                  let request = store.takeSessionContinuationRequest(id: requestID) else {
                return
            }
            withAnimation(.spring(response: 0.48, dampingFraction: 0.82)) {
                continuationSourceGeometryID = request.sourceGeometryID
                prepareSessionContinuation(request.session)
                shouldScrollToSessionTop = true
                selectedTab = .session
            }
            Task {
                try? await Task.sleep(nanoseconds: 700_000_000)
                continuationSourceGeometryID = nil
            }
        }
    }

    private var timerTab: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
            List {
                if showsTimerModeControls {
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
                        .background(TrackerTheme.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .id("timer-page-top")
                    .listSectionBackground(TrackerTheme.surface)
                }

                Section {
                    if let activeSession = store.activeSession {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(activeSession.activity)
                                    .font(.headline)
                                    .lineLimit(2)
                                CategoryOutlineBadge(
                                    category: activeSession.category,
                                    font: .headline
                                )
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
                                    isActiveEstimateDetailsPresented = true
                                } label: {
                                    EstimateProgressPreview(session: activeSession)
                                }
                                .buttonStyle(.plain)
                                .sheet(isPresented: $isActiveEstimateDetailsPresented) {
                                    NavigationStack {
                                        EstimateProgressDetailsView(
                                            session: activeSession,
                                            elapsed: activeSession.elapsed(at: Date()),
                                            editDestination: activeEstimateEditor(for: activeSession)
                                        )
                                    }
                                    .presentationDetents([.medium, .large])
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
                                    .submitLabel(.done)
                                    .focused($isActivityFieldFocused)
                                    .onSubmit { isActivityFieldFocused = false }
                                    .matchedGeometryEffect(
                                        id: continuationSourceGeometryID
                                            ?? "session-continuation-none",
                                        in: sessionContinuationNamespace,
                                        isSource: false
                                    )
                            }
                        }

                        Picker("Category", selection: $category) {
                            ForEach(store.categories, id: \.self) { item in
                                Text(item).tag(item)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: category) { selectedCategory in
                            isActivityFieldFocused = false
                            if selectedCategory == ActivityCategory.sleep.rawValue {
                                activity = ""
                            }
                        }

                        Button {
                            isActivityFieldFocused = false
                            openEstimateSheet()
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
                                            TrackerTheme.cardSurface,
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
                            .background(TrackerTheme.surface.ignoresSafeArea())
                            .presentationDetents([.height(460)])
                            .presentationDragIndicator(.visible)
                            .toolbarBackground(TrackerTheme.surface, for: .navigationBar)
                            .toolbarBackground(.visible, for: .navigationBar)
                        }

                        Button {
                            isActivityFieldFocused = false
                            store.start(
                                activity: activity,
                                category: category,
                                timerMode: timerMode,
                                estimatedDurationSeconds: configuredEstimateSeconds,
                                taskID: continuationTaskID
                            )
                            if store.activeSession != nil {
                                activity = ""
                                continuationTaskID = nil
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
                .id(showsTimerModeControls ? "timer-page-content" : "timer-page-top")
                .listSectionBackground(TrackerTheme.surface)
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
                    .listSectionBackground(TrackerTheme.surface)
                }
                Section("Recent sessions") {
                    if recentSessions.isEmpty {
                        Text("Completed sessions will appear here.")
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
                                        ? {
                                            store.continueCompletedSession(
                                                session,
                                                sourceGeometryID:
                                                    SessionContinuationGeometryID.timerRecent(
                                                        sessionID: session.id
                                                    )
                                            )
                                        }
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
                                                .matchedGeometryEffect(
                                                    id: SessionContinuationGeometryID.timerRecent(
                                                        sessionID: session.id
                                                    ),
                                                    in: sessionContinuationNamespace
                                                )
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
                                .background {
                                    if session.id == thirdRecentSessionID {
                                        GeometryReader { geometry in
                                            Color.clear.preference(
                                                key: RecentSessionScrollMetricsPreferenceKey.self,
                                                value: RecentSessionScrollMetrics(
                                                    thirdSessionBottom: geometry
                                                        .frame(in: .named("timerTabList"))
                                                        .maxY
                                                )
                                            )
                                        }
                                    }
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
                .listSectionBackground(TrackerTheme.surface)
            }
            .scrollContentBackground(.hidden)
            .listStyle(.plain)
            .background(TrackerTheme.surface)
            .background {
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: RecentSessionScrollMetricsPreferenceKey.self,
                        value: RecentSessionScrollMetrics(viewportHeight: geometry.size.height)
                    )
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if shouldShowScrollToTop {
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            scrollProxy.scrollTo("timer-page-top", anchor: .top)
                        }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background {
                                Circle().fill(.ultraThinMaterial)
                                Circle().fill(TrackerTheme.accent.opacity(0.72))
                                Circle().strokeBorder(.white.opacity(0.38), lineWidth: 1)
                            }
                            .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Scroll to top")
                    .padding(.trailing, 16)
                    .padding(
                        .bottom,
                        store.isSessionDeletionUndoAvailable || isSelectingRecentSessions ? 76 : 16
                    )
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .coordinateSpace(name: "timerTabList")
            .scrollDismissesKeyboard(.interactively)
            .onPreferenceChange(RecentSessionScrollMetricsPreferenceKey.self) { metrics in
                guard let bottom = metrics.thirdSessionBottom,
                      let viewportHeight = metrics.viewportHeight,
                      viewportHeight > 0 else {
                    return
                }
                let shouldShowButton = bottom < viewportHeight * 0.6
                guard shouldShowScrollToTop != shouldShowButton else { return }
                withAnimation(.easeInOut(duration: 0.18)) {
                    shouldShowScrollToTop = shouldShowButton
                }
            }
            .onChange(of: shouldScrollToSessionTop) { _ in
                scrollSessionToTop(using: scrollProxy)
            }
            .onAppear {
                scrollSessionToTop(using: scrollProxy)
            }
            .onChange(of: recentSessions.count) { count in
                if count < 3 {
                    shouldShowScrollToTop = false
                }
            }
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
            .animation(.easeInOut(duration: 0.18), value: store.pendingSessionDeletionIDs)
            .animation(.easeInOut(duration: 0.18), value: store.isSessionDeletionUndoAvailable)
            .refreshable { await store.synchronize() }
            .sheet(item: $selectedRecentSession) { session in
                SessionSummarySheet(session: session, otherSessions: store.sessionsForAnalysis)
                    .presentationDetents([.medium, .large])
            }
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

    private var thirdRecentSessionID: String? {
        guard recentSessions.count >= 3 else { return nil }
        return recentSessions[2].id
    }

    private var showsTimerModeControls: Bool {
        store.activeSession == nil &&
            store.pausedSessionsForDisplay.isEmpty &&
            !isSelectingRecentSessions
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
        guard isEstimateSelectionConfirmed,
              timerMode == .timer || includesEstimate else {
            return nil
        }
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
            HStack(spacing: 6) {
                Image(systemName: mode == .stopwatch ? "stopwatch" : "timer")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 20, height: 20)
                Text(title)
                    .font(.headline)
            }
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
        isEstimateSelectionConfirmed = true
        if timerMode == .stopwatch {
            includesEstimate = true
        }
        isEstimateSheetPresented = false
    }

    private func openEstimateSheet() {
        isActivityFieldFocused = false
        isEstimateSheetPresented = true
    }

    private func prepareSessionContinuation(_ session: TrackedSession) {
        activity = session.activity
        category = session.category
        timerMode = session.timerMode
        continuationTaskID = session.taskIdentifier

        let duration = session.estimatedDurationSeconds
            ?? session.estimatedDurationMinutes.map { $0 * 60 }
            ?? 0
        estimateHours = duration / 3_600
        estimateMinutes = (duration % 3_600) / 60
        estimateSeconds = duration % 60
        includesEstimate = false
        isEstimateSelectionConfirmed = false
        isEstimateSheetPresented = false
    }

    private func scrollSessionToTop(using proxy: ScrollViewProxy) {
        guard shouldScrollToSessionTop, selectedTab == .session else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            proxy.scrollTo("timer-page-top", anchor: .top)
        }
        shouldScrollToSessionTop = false
    }

    private func activeEstimateEditor(for session: TrackedSession) -> some View {
        VStack(spacing: 8) {
            if let activeSession = store.activeSession,
               activeSession.id == session.id {
                Text("Estimate changes for this task: \(activeSession.taskEstimateChangeCount)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
            }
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
        .navigationTitle("Edit Estimate")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            prepareActiveEstimateEditor(for: session)
        }
    }

    private func prepareActiveEstimateEditor(for session: TrackedSession) {
        let duration = session.estimatedDurationSeconds ?? 0
        estimateHours = duration / 3_600
        estimateMinutes = (duration % 3_600) / 60
        estimateSeconds = duration % 60
    }

    private func finishActiveEstimateSelection() {
        guard let estimateSeconds = selectedEstimateSeconds else { return }
        store.updateActiveSessionEstimate(estimateSeconds)
    }

    private func clearEstimateSelection() {
        estimateHours = 0
        estimateMinutes = 0
        estimateSeconds = 0
        includesEstimate = false
        isEstimateSelectionConfirmed = false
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

    fileprivate struct DurationWheel: UIViewRepresentable {
        @Binding var hours: Int
        @Binding var minutes: Int
        @Binding var seconds: Int

        private static let cycleCount = 1_000
        private static let rowsPerCycle = [25, 60, 60]

        fileprivate func makeCoordinator() -> Coordinator {
            Coordinator(self)
        }

        fileprivate func makeUIView(context: Context) -> DurationWheelContainerView {
            let container = DurationWheelContainerView()
            let picker = container.pickerView
            picker.dataSource = context.coordinator
            picker.delegate = context.coordinator
            picker.accessibilityLabel = "Duration"
            container.updateUnits(hours: hours)
            selectCurrentValues(in: container, force: true)
            updateVisibleRows(in: picker)
            return container
        }

        fileprivate func updateUIView(_ container: DurationWheelContainerView, context: Context) {
            context.coordinator.parent = self
            container.updateUnits(hours: hours)
            selectCurrentValues(in: container)
            updateVisibleRows(in: container.pickerView)
        }

        fileprivate func sizeThatFits(
            _ proposal: ProposedViewSize,
            uiView: DurationWheelContainerView,
            context: Context
        ) -> CGSize? {
            CGSize(width: proposal.width ?? 320, height: 216)
        }

        private func rowsInCycle(for component: Int) -> Int {
            Self.rowsPerCycle[component]
        }

        private func rowIndex(
            for value: Int,
            component: Int,
            near currentRow: Int? = nil
        ) -> Int {
            let rowsInCycle = rowsInCycle(for: component)
            let rowCount = rowsInCycle * Self.cycleCount
            guard let currentRow else {
                return (Self.cycleCount / 2) * rowsInCycle + value
            }

            let cycleStart = (currentRow / rowsInCycle) * rowsInCycle
            let candidates = [
                cycleStart - rowsInCycle + value,
                cycleStart + value,
                cycleStart + rowsInCycle + value
            ].filter { $0 >= 0 && $0 < rowCount }
            return candidates.min { abs($0 - currentRow) < abs($1 - currentRow) }
                ?? (Self.cycleCount / 2) * rowsInCycle + value
        }

        private func selectCurrentValues(
            in container: DurationWheelContainerView,
            force: Bool = false
        ) {
            let picker = container.pickerView
            let values = [hours, minutes, seconds]
            for (component, value) in values.enumerated() {
                let selectedRow = picker.selectedRow(inComponent: component)
                guard force || selectedRow % rowsInCycle(for: component) != value else {
                    continue
                }
                picker.selectRow(
                    rowIndex(
                        for: value,
                        component: component,
                        near: force ? nil : selectedRow
                    ),
                    inComponent: component,
                    animated: false
                )
            }
        }

        private func updateVisibleRows(in picker: UIPickerView) {
            let selectedRows = (0..<3).map { picker.selectedRow(inComponent: $0) }
            func update(_ view: UIView) {
                if let row = view as? DurationWheelRow {
                    row.setSelected(row.row == selectedRows[row.component])
                }
                view.subviews.forEach(update)
            }
            update(picker)
        }

        private func unit(for row: Int, component: Int) -> String {
            switch component {
            case 0:
                return row % rowsInCycle(for: component) == 1 ? "hour" : "hours"
            case 1:
                return "min"
            case 2:
                return "sec"
            default:
                assertionFailure("Unexpected duration wheel component.")
                return ""
            }
        }

        final class Coordinator: NSObject,
            UIPickerViewDataSource,
            UIPickerViewDelegate {
            var parent: DurationWheel

            init(_ parent: DurationWheel) {
                self.parent = parent
            }

            func numberOfComponents(in pickerView: UIPickerView) -> Int {
                3
            }

            func pickerView(
                _ pickerView: UIPickerView,
                numberOfRowsInComponent component: Int
            ) -> Int {
                guard (0..<3).contains(component) else { return 0 }
                return parent.rowsInCycle(for: component) * DurationWheel.cycleCount
            }

            func pickerView(
                _ pickerView: UIPickerView,
                viewForRow row: Int,
                forComponent component: Int,
                reusing view: UIView?
            ) -> UIView {
                guard (0..<3).contains(component) else {
                    assertionFailure("Unexpected duration wheel component.")
                    return UIView()
                }
                let rowView = (view as? DurationWheelRow) ?? DurationWheelRow()
                rowView.configure(
                    value: "\(row % parent.rowsInCycle(for: component))",
                    unit: parent.unit(for: row, component: component),
                    component: component,
                    row: row,
                    isSelected: pickerView.selectedRow(inComponent: component) == row,
                    isDisabled: parent.hours == 24 && component > 0
                )
                return rowView
            }

            func pickerView(
                _ pickerView: UIPickerView,
                widthForComponent component: Int
            ) -> CGFloat {
                guard (0..<3).contains(component) else { return 0 }
                return pickerView.bounds.width *
                    DurationWheelContainerView.componentProportions[component]
            }

            func pickerView(
                _ pickerView: UIPickerView,
                rowHeightForComponent component: Int
            ) -> CGFloat {
                40
            }

            func pickerView(
                _ pickerView: UIPickerView,
                didSelectRow row: Int,
                inComponent component: Int
            ) {
                guard (0..<3).contains(component) else { return }
                let value = row % parent.rowsInCycle(for: component)
                switch component {
                case 0:
                    parent.hours = value
                    if value == 24 {
                        parent.minutes = 0
                        parent.seconds = 0
                        for component in 1...2 {
                            let selectedRow = pickerView.selectedRow(inComponent: component)
                            pickerView.selectRow(
                                parent.rowIndex(for: 0, component: component, near: selectedRow),
                                inComponent: component,
                                animated: false
                            )
                        }
                    }
                case 1:
                    guard parent.hours < 24 else {
                        let selectedRow = pickerView.selectedRow(inComponent: component)
                        pickerView.selectRow(
                            parent.rowIndex(for: 0, component: component, near: selectedRow),
                            inComponent: component,
                            animated: false
                        )
                        parent.updateVisibleRows(in: pickerView)
                        return
                    }
                    parent.minutes = value
                case 2:
                    guard parent.hours < 24 else {
                        let selectedRow = pickerView.selectedRow(inComponent: component)
                        pickerView.selectRow(
                            parent.rowIndex(for: 0, component: component, near: selectedRow),
                            inComponent: component,
                            animated: false
                        )
                        parent.updateVisibleRows(in: pickerView)
                        return
                    }
                    parent.seconds = value
                default:
                    break
                }
                (pickerView.superview as? DurationWheelContainerView)?
                    .updateUnits(hours: parent.hours)
                parent.updateVisibleRows(in: pickerView)
            }
        }

        fileprivate final class DurationWheelContainerView: UIView {
            static let componentProportions: [CGFloat] = [0.36, 0.32, 0.32]

            let pickerView = UIPickerView()
            private let unitLabels = (0..<3).map { _ in UILabel() }
            private let unitWidths: [CGFloat] = [52, 34, 32]
            private let pickerFadeMask = CAGradientLayer()

            override init(frame: CGRect) {
                super.init(frame: frame)
                pickerView.backgroundColor = .clear
                addSubview(pickerView)
                pickerFadeMask.colors = [
                    UIColor.clear.cgColor,
                    UIColor.black.cgColor,
                    UIColor.black.cgColor,
                    UIColor.clear.cgColor
                ]
                pickerFadeMask.locations = [0, 0.18, 0.82, 1]
                pickerView.layer.mask = pickerFadeMask
                for label in unitLabels {
                    label.font = .systemFont(ofSize: 18, weight: .medium)
                    label.textColor = .label
                    label.isUserInteractionEnabled = false
                    label.isAccessibilityElement = false
                    addSubview(label)
                }
            }

            required init?(coder: NSCoder) {
                super.init(coder: coder)
            }

            func updateUnits(hours: Int) {
                unitLabels[0].text = hours == 1 ? "hour" : "hours"
                unitLabels[1].text = "min"
                unitLabels[2].text = "sec"
                unitLabels[1].textColor = hours == 24 ? .tertiaryLabel : .label
                unitLabels[2].textColor = hours == 24 ? .tertiaryLabel : .label
                setNeedsLayout()
            }

            override func layoutSubviews() {
                super.layoutSubviews()
                pickerView.frame = bounds
                pickerFadeMask.frame = pickerView.bounds

                var componentX: CGFloat = 0
                for index in 0..<unitLabels.count {
                    let componentWidth = bounds.width * Self.componentProportions[index]
                    let label = unitLabels[index]
                    let labelHeight: CGFloat = 24
                    let stackWidth: CGFloat = 36 + 4 + unitWidths[index]
                    let stackX = componentX + (componentWidth - stackWidth) / 2
                    label.frame = CGRect(
                        x: stackX + 40,
                        y: (bounds.height - labelHeight) / 2,
                        width: unitWidths[index],
                        height: labelHeight
                    )
                    componentX += componentWidth
                }
            }
        }

        private final class DurationWheelRow: UIView {
            private let stack = UIStackView()
            private let valueLabel = UILabel()
            private let unitLabel = UILabel()
            private var unitWidthConstraint: NSLayoutConstraint!
            private(set) var component = 0
            private(set) var row = 0
            private var isSelectedRow = false
            private var isDisabledRow = false

            override init(frame: CGRect) {
                super.init(frame: frame)
                configureView()
            }

            required init?(coder: NSCoder) {
                super.init(coder: coder)
                configureView()
            }

            private func configureView() {
                stack.axis = .horizontal
                stack.alignment = .center
                stack.spacing = 4
                stack.translatesAutoresizingMaskIntoConstraints = false
                valueLabel.textAlignment = .right
                valueLabel.widthAnchor.constraint(equalToConstant: 36).isActive = true
                valueLabel.isAccessibilityElement = false
                unitLabel.textAlignment = .left
                unitLabel.isAccessibilityElement = false
                stack.addArrangedSubview(valueLabel)
                stack.addArrangedSubview(unitLabel)
                unitWidthConstraint = unitLabel.widthAnchor.constraint(equalToConstant: 44)
                unitWidthConstraint.isActive = true
                addSubview(stack)
                NSLayoutConstraint.activate([
                    stack.centerXAnchor.constraint(equalTo: centerXAnchor),
                    stack.centerYAnchor.constraint(equalTo: centerYAnchor)
                ])
                isAccessibilityElement = true
            }

            func configure(
                value: String,
                unit: String,
                component: Int,
                row: Int,
                isSelected: Bool,
                isDisabled: Bool
            ) {
                valueLabel.text = value
                unitLabel.text = unit
                unitLabel.alpha = 0
                self.component = component
                self.row = row
                unitWidthConstraint.constant = [44, 32, 28][component]
                isSelectedRow = isSelected
                isDisabledRow = isDisabled
                updateAppearance()
                accessibilityLabel = "\(value) \(unit)"
            }

            func setSelected(_ isSelected: Bool) {
                isSelectedRow = isSelected
                updateAppearance()
            }

            private func updateAppearance() {
                let color = isDisabledRow
                    ? UIColor.tertiaryLabel
                    : isSelectedRow ? UIColor.label : UIColor.secondaryLabel
                valueLabel.textColor = color
                valueLabel.font = UIFont.systemFont(
                    ofSize: isSelectedRow ? 21 : 20,
                    weight: isSelectedRow ? .semibold : .regular
                )
            }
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
        .scrollContentBackground(.hidden)
        .background(TrackerTheme.surface)
        .listStyle(.plain)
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
        .toolbarBackground(TrackerTheme.surface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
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
