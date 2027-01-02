import GoogleSignIn
import SwiftUI
import UIKit

private struct StopwatchDisplay: View {
    let elapsed: TimeInterval

    var body: some View {
        let formatted = TimerClockFormatter.stopwatch(from: elapsed)
        let fractionSeparator = formatted.firstIndex(of: ".")
        let whole = fractionSeparator.map { String(formatted[..<$0]) } ?? formatted
        let fraction = fractionSeparator.map {
            String(formatted[formatted.index(after: $0)...])
        } ?? ""

        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(whole)
                .font(.system(size: 36, weight: .semibold, design: .rounded))
            Text(".")
                .font(.system(size: 36, weight: .semibold, design: .rounded))
            Text(fraction)
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary.opacity(0.92))
        }
        .monospacedDigit()
    }
}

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
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(estimate == nil
                        ? "No estimate"
                        : selectedMetric == .spent ? "Completed" : "Remaining")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(width: 88)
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

    private struct ProgressiveAppearanceCycle {
        var session = ProgressiveRowAppearanceSession()
        var visit = 0

        mutating func beginVisit() {
            session.reset()
            visit += 1
        }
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

    private struct CategoryPickerAnchorPreferenceKey: PreferenceKey {
        static var defaultValue: Anchor<CGRect>? = nil

        static func reduce(
            value: inout Anchor<CGRect>?,
            nextValue: () -> Anchor<CGRect>?
        ) {
            value = nextValue() ?? value
        }
    }

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @StateObject private var alarmService = TimerAlarmService.shared
    @State private var sessionAppearance = ProgressiveAppearanceCycle()
    @State private var timeAppearance = ProgressiveAppearanceCycle()
    @State private var sleepAppearance = ProgressiveAppearanceCycle()
    @State private var settingsAppearance = ProgressiveAppearanceCycle()
    @State private var selectedTab = MainTab.session
    @State private var activity = ""
    @State private var details = ""
    @State private var isDetailsEditorPresented = false
    @State private var category = ActivityCategory.business.rawValue
    @State private var isCategoryMenuPresented = false
    private let categoryMenuRowHeight: CGFloat = 48
    @State private var timerMode = SessionTimerMode.stopwatch
    @State private var estimateHours = 0
    @State private var estimateMinutes = 0
    @State private var estimateSeconds = 0
    @State private var includesEstimate = false
    @State private var isEstimateSelectionConfirmed = false
    @State private var continuationTaskID: String?
    @State private var isEstimateSheetPresented = false
    @State private var isActiveEstimateDetailsPresented = false
    @State private var isActiveEstimateEditorPresented = false
    @AppStorage(TimerAlarmNotifications.alarmStyleKey)
    private var alarmStyleRawValue = TimerAlarmStyle.vibration.rawValue
    @State private var visibleRecentSessionCount = 10
    @State private var isManualSessionSheetPresented = false
    @State private var shouldShowScrollToTop = false
    @State private var shouldScrollToSessionTop = false
    @State private var isSelectingRecentSessions = false
    @State private var selectedRecentSessionIDs = Set<String>()
    @State private var selectedRecentSession: TrackedSession?
    @State private var sessionsPendingDeletion = Set<String>()
    @State private var isDeleteConfirmationPresented = false
    @State private var continuationTitleRevealProgress: CGFloat = 1
    @State private var continuationDetailsRevealProgress: CGFloat = 1
    @State private var dashboardPeriod = DashboardPeriod.today
    @State private var dashboardCustomStart = Date()
    @State private var dashboardCustomEnd = Date()
    @Namespace private var sessionContinuationNamespace
    @FocusState private var isActivityFieldFocused: Bool
    @FocusState private var isDetailsFieldFocused: Bool

    var body: some View {
        TabView(selection: $selectedTab) {
            timerTab
                .environment(
                    \.progressiveRowAppearanceSession,
                    sessionAppearance.session
                )
                .environment(\.progressiveRowAppearanceVisit, sessionAppearance.visit)
                .environment(\.progressiveRowAppearanceEnabled, selectedTab == .session)
                .tabItem { Label("Session", systemImage: "timer") }
                .tag(MainTab.session)

            TrackerDashboardView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd,
                continuationNamespace: sessionContinuationNamespace
            )
                .environment(
                    \.progressiveRowAppearanceSession,
                    timeAppearance.session
                )
                .environment(\.progressiveRowAppearanceVisit, timeAppearance.visit)
                .environment(\.progressiveRowAppearanceEnabled, selectedTab == .time)
                .tabItem { Label("Time", systemImage: "chart.bar.xaxis") }
                .tag(MainTab.time)

            SleepTrackerView(
                store: store,
                period: $dashboardPeriod,
                customStart: $dashboardCustomStart,
                customEnd: $dashboardCustomEnd,
                continuationNamespace: sessionContinuationNamespace
            )
                .environment(
                    \.progressiveRowAppearanceSession,
                    sleepAppearance.session
                )
                .environment(\.progressiveRowAppearanceVisit, sleepAppearance.visit)
                .environment(\.progressiveRowAppearanceEnabled, selectedTab == .sleep)
                .tabItem { Label("Sleep", systemImage: "bed.double") }
                .tag(MainTab.sleep)

            TrackerSettingsView(store: store)
                .environment(
                    \.progressiveRowAppearanceSession,
                    settingsAppearance.session
                )
                .environment(\.progressiveRowAppearanceVisit, settingsAppearance.visit)
                .environment(\.progressiveRowAppearanceEnabled, selectedTab == .settings)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(MainTab.settings)
        }
        .tint(TrackerTheme.accent)
        .onChange(of: selectedTab) { tab in
            switch tab {
            case .session:
                sessionAppearance.beginVisit()
            case .time:
                timeAppearance.beginVisit()
            case .sleep:
                sleepAppearance.beginVisit()
            case .settings:
                settingsAppearance.beginVisit()
            }
            isCategoryMenuPresented = false
            if tab == .time {
                Task { await store.loadTimeHistoryIfNeeded() }
            } else if tab == .sleep {
                Task { await store.loadSleepHistoryIfNeeded() }
            }
        }
        .background(PersonalTimeTrackerApp.ListSurfaceResolver())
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
            if phase == .active {
                store.refreshFromPersistence()
            }
            store.setAppIsForeground(phase == .active)
            if phase == .active {
                Task { await store.synchronize() }
            }
        }
        .onChange(of: selectedTab) { tab in
            dismissSessionInputKeyboard()
            if tab != .session {
                cancelRecentSessionSelection()
            }
        }
        .onChange(of: store.categories) { categories in
            if !categories.contains(category), let firstCategory = categories.first {
                category = firstCategory
            }
        }
        .onChange(of: store.accountEmail) { _ in
            if selectedTab == .time {
                Task { await store.loadTimeHistoryIfNeeded() }
            } else if selectedTab == .sleep {
                Task { await store.loadSleepHistoryIfNeeded() }
            }
        }
        .onChange(of: store.pendingSessionContinuationRequest?.id) { requestID in
            guard let requestID,
                  let request = store.takeSessionContinuationRequest(id: requestID) else {
                return
            }
            prepareSessionContinuation(request.session)
            shouldScrollToSessionTop = true
            selectedTab = .session
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                activity = request.session.activity
                withAnimation(.easeOut(duration: 0.6)) {
                    continuationTitleRevealProgress = 1
                }
                try? await Task.sleep(nanoseconds: 650_000_000)
                guard request.session.category != ActivityCategory.sleep.rawValue else {
                    continuationDetailsRevealProgress = 1
                    return
                }

                let sessionDetails = request.session.details?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard let sessionDetails, !sessionDetails.isEmpty else {
                    details = ""
                    isDetailsEditorPresented = false
                    continuationDetailsRevealProgress = 1
                    return
                }

                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    details = sessionDetails
                    isDetailsEditorPresented = true
                }
                try? await Task.sleep(nanoseconds: 50_000_000)
                withAnimation(.easeOut(duration: 0.55)) {
                    continuationDetailsRevealProgress = 1
                }
            }
        }
    }

    private var timerTab: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
            List {
                Section {
                    if showsTimerModeControls {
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
                        .id("timer-page-top")
                    }
                    if let activeSession = store.activeSession {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .lastTextBaseline, spacing: 8) {
                                Text(activeSession.activity)
                                    .font(.system(size: 20.4, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(3)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                                CategoryOutlineBadge(
                                    category: activeSession.category,
                                    font: .subheadline.weight(.semibold)
                                )
                            }
                            if let sessionDetails = activeSession.details?
                                .trimmingCharacters(in: .whitespacesAndNewlines),
                               !sessionDetails.isEmpty {
                                Text(sessionDetails)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                            }
                            let completedTaskWork = store.completedTaskWork(
                                for: activeSession,
                                at: Date()
                            )
                            TimelineView(
                                .periodic(
                                    from: .now,
                                    by: activeSession.timerMode == .stopwatch ? 1.0 / 60.0 : 1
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
                                    StopwatchDisplay(elapsed: elapsed)
                                        .accessibilityLabel("Duration")
                                }
                            }
                            if activeSession.isPaused {
                                Button {
                                    if (activeSession.estimatedDurationSeconds ?? 0) > 0 {
                                        isActiveEstimateDetailsPresented = true
                                    } else {
                                        prepareActiveEstimateEditor(for: activeSession)
                                        isActiveEstimateEditorPresented = true
                                    }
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
                                .sheet(isPresented: $isActiveEstimateEditorPresented) {
                                    NavigationStack {
                                        activeEstimateEditor(for: activeSession)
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
                                .mask(alignment: .leading) {
                                    continuationRevealMask(
                                        progress: continuationTitleRevealProgress
                                    )
                                }
                        } else {
                            HStack(spacing: 10) {
                                if activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Image(systemName: "pencil")
                                        .foregroundStyle(.secondary)
                                        .frame(width: 22)
                                } else {
                                    Button {
                                        dismissSessionInputKeyboard()
                                        withAnimation(.easeInOut(duration: 0.18)) {
                                            isDetailsEditorPresented.toggle()
                                        }
                                    } label: {
                                        Image(systemName: "text.alignleft")
                                            .frame(width: 22, height: 44)
                                            .foregroundStyle(
                                                isDetailsEditorPresented
                                                    ? TrackerTheme.accent
                                                    : Color.secondary
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(
                                        isDetailsEditorPresented ? "Hide details" : "Add details"
                                    )
                                    .accessibilityHint("Show or hide optional session details.")
                                }
                                TextField("What are you doing?", text: $activity, axis: .vertical)
                                    .font(.body)
                                    .textFieldStyle(.plain)
                                    .textSelection(.enabled)
                                    .textInputAutocapitalization(.sentences)
                                    .submitLabel(.done)
                                    .lineLimit(1...5)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .focused($isActivityFieldFocused)
                                    .onChange(of: activity) { value in
                                        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            isDetailsEditorPresented = false
                                            isDetailsFieldFocused = false
                                        }
                                    }
                                    .onSubmit { dismissSessionInputKeyboard() }
                            }
                            .mask(alignment: .leading) {
                                continuationRevealMask(
                                    progress: continuationTitleRevealProgress
                                )
                            }
                        }
                        if isDetailsEditorPresented && category != ActivityCategory.sleep.rawValue {
                            TextField("Add details", text: $details, axis: .vertical)
                                .font(.body)
                                .textFieldStyle(.plain)
                                .textSelection(.enabled)
                                .textInputAutocapitalization(.sentences)
                                .lineLimit(2...5)
                                .padding(.leading, 32)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .focused($isDetailsFieldFocused)
                                .mask(alignment: .leading) {
                                    continuationRevealMask(
                                        progress: continuationDetailsRevealProgress
                                    )
                                }
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        categoryPickerRow

                        Button {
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
                            dismissSessionInputKeyboard()
                            store.start(
                                activity: activity,
                                details: details,
                                category: category,
                                timerMode: timerMode,
                                estimatedDurationSeconds: configuredEstimateSeconds,
                                taskID: continuationTaskID
                            )
                            if store.activeSession != nil {
                                activity = ""
                                details = ""
                                isDetailsEditorPresented = false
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
                .trackerListSectionBackground(TrackerTheme.surface)
                if !store.pausedSessionsForDisplay.isEmpty {
                    Section {
                        ForEach(ProgressiveRowItem.indexed(store.pausedSessionsForDisplay)) { row in
                            let session = row.item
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
                            .accessibilityAddTraits(.isButton)
                            .onTapGesture {
                                selectedRecentSession = session
                            }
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
                                    ? "Tap to view details. Swipe right to resume this paused session."
                                    : "Tap to view details. Stop or pause the current activity before resuming."
                            )
                            .progressiveRowAppearance(index: row.index)
                        }
                    } header: {
                        TrackerSectionHeader(title: "Paused sessions")
                    }
                    .trackerListSectionBackground(TrackerTheme.surface)
                }
                Section {
                    TrackerSectionHeader(title: "Recent sessions")
                        .listRowSeparator(.hidden)
                        .overlay(alignment: .trailing) {
                            Button {
                                isManualSessionSheetPresented = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 15, weight: .semibold))
                                    .frame(width: 36, height: 36)
                                    .background(
                                        TrackerTheme.accent.opacity(0.16),
                                        in: Circle()
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add past session")
                            .sheet(isPresented: $isManualSessionSheetPresented) {
                                ManualSessionEntrySheet(store: store) { session in
                                    if let index = recentSessions.firstIndex(where: {
                                        $0.id == session.id
                                    }) {
                                        visibleRecentSessionCount = max(
                                            visibleRecentSessionCount,
                                            index + 1
                                        )
                                    }
                                }
                            }
                        }
                    if recentSessions.isEmpty {
                        Text("Completed sessions will appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(ProgressiveRowItem.indexed(recentSessionGroups)) { groupRow in
                            let group = groupRow.item
                            let entryOffset = recentSessionGroups.prefix(groupRow.index).reduce(0) {
                                $0 + $1.entries.count
                            }
                            Text(TrackerCalendar.formatDay(group.date))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .progressiveRowAppearance(index: groupRow.index)

                            ForEach(ProgressiveRowItem.indexed(group.entries)) { entryRow in
                                let entry = entryRow.item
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
                                        : nil,
                                    backgroundColor: TrackerTheme.surface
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
                                .progressiveRowAppearance(
                                    index: entryOffset + entryRow.index
                                )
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
            .overlayPreferenceValue(CategoryPickerAnchorPreferenceKey.self) { anchor in
                GeometryReader { geometry in
                    if let anchor, isCategoryMenuPresented {
                        categoryMenuOverlay(
                            rowFrame: geometry[anchor],
                            containerSize: geometry.size
                        )
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.insetGrouped)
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
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismissSessionInputKeyboard)
            }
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
                SessionSummarySheet(
                    store: store,
                    session: session,
                    otherSessions: store.sessionsForAnalysis
                )
                    .presentationDetents([.medium, .large])
            }
            }
        }
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                if value.location.y < 250 {
                    dismissSessionInputKeyboard()
                }
            }
        )
        .alert("Delete sessions?", isPresented: $isDeleteConfirmationPresented) {
            Button("Delete", role: .destructive) {
                deletePendingSessions()
            }
            Button("Cancel", role: .cancel) {
                sessionsPendingDeletion.removeAll()
            }
        } message: {
            Text("You can undo for 5 seconds before the deletion is synced to your Google Sheet.")
        }
    }

    private var categoryPickerRow: some View {
        Button {
            dismissSessionInputKeyboard()
            withAnimation(.easeInOut(duration: 0.16)) {
                isCategoryMenuPresented.toggle()
            }
        } label: {
            HStack {
                Text("Category")
                Spacer()
                Text(category)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(TrackerTheme.accent)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TrackerTheme.accent)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .anchorPreference(key: CategoryPickerAnchorPreferenceKey.self, value: .bounds) { $0 }
        .accessibilityLabel("Category")
        .accessibilityValue(category)
        .accessibilityHint("Choose an activity category.")
        .onChange(of: category) { selectedCategory in
            dismissSessionInputKeyboard()
            if selectedCategory == ActivityCategory.sleep.rawValue {
                activity = ""
                details = ""
                isDetailsEditorPresented = false
            }
        }
    }

    private func categoryMenuOverlay(
        rowFrame: CGRect,
        containerSize: CGSize
    ) -> some View {
        let menuWidth = min(250, max(0, containerSize.width - 32))
        let menuHeight = CGFloat(store.categories.count) * categoryMenuRowHeight + 12
        let minCenterX = menuWidth / 2 + 16
        let maxCenterX = containerSize.width - minCenterX
        let centerX = min(max(rowFrame.maxX - menuWidth / 2, minCenterX), maxCenterX)
        let centerY = min(
            rowFrame.maxY + menuHeight / 2,
            containerSize.height - menuHeight / 2 - 12
        )

        return ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isCategoryMenuPresented = false
                    }
                }

            categoryOptionsMenu
                .frame(width: menuWidth)
                .position(x: centerX, y: centerY)
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .zIndex(100)
    }

    private var categoryOptionsMenu: some View {
        VStack(spacing: 0) {
            ForEach(store.categories.indices, id: \.self) { index in
                let item = store.categories[index]
                Button {
                    category = item
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isCategoryMenuPresented = false
                    }
                } label: {
                    HStack(spacing: 12) {
                        if category == item {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 16)
                        } else {
                            Color.clear.frame(width: 16)
                        }
                        Text(item)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity)
                    .frame(height: categoryMenuRowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(category == item ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 6)
        .background(
            TrackerTheme.categoryMenuSurface,
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.4), radius: 16, x: 0, y: 8)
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

    private var maximumEstimateDurationSeconds: Int {
        23 * 3_600 + 59 * 60 + 59
    }

    private var selectedEstimateSeconds: Int? {
        let duration = estimateHours * 60 * 60 + estimateMinutes * 60 + estimateSeconds
        return duration > 0 && duration <= maximumEstimateDurationSeconds ? duration : nil
    }

    private func setEstimateComponents(from duration: Int) {
        let duration = min(max(duration, 0), maximumEstimateDurationSeconds)
        estimateHours = duration / 3_600
        estimateMinutes = (duration % 3_600) / 60
        estimateSeconds = duration % 60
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
            dismissSessionInputKeyboard()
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
        isEstimateSelectionConfirmed = true
        if timerMode == .stopwatch {
            includesEstimate = true
        }
        isEstimateSheetPresented = false
    }

    private func openEstimateSheet() {
        dismissSessionInputKeyboard()
        isEstimateSheetPresented = true
    }

    private func dismissSessionInputKeyboard() {
        isActivityFieldFocused = false
        isDetailsFieldFocused = false
    }

    private func prepareSessionContinuation(_ session: TrackedSession) {
        dismissSessionInputKeyboard()
        activity = ""
        details = ""
        isDetailsEditorPresented = false
        continuationTitleRevealProgress = 0
        continuationDetailsRevealProgress = 0
        category = session.category
        timerMode = session.timerMode
        continuationTaskID = session.taskIdentifier

        let duration = session.estimatedDurationSeconds
            ?? session.estimatedDurationMinutes.map { $0 * 60 }
            ?? 0
        setEstimateComponents(from: duration)
        includesEstimate = false
        isEstimateSelectionConfirmed = false
        isEstimateSheetPresented = false
    }

    private func continuationRevealMask(progress: CGFloat) -> some View {
        GeometryReader { geometry in
            Rectangle()
                .frame(
                    width: geometry.size.width * min(max(progress, 0), 1)
                )
        }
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
                isActiveEstimateEditorPresented = false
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
        setEstimateComponents(from: duration)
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

    struct DurationWheel: UIViewRepresentable {
        @Binding var hours: Int
        @Binding var minutes: Int
        @Binding var seconds: Int
        var maximumDurationSeconds: Int? = nil

        private static let units = ["hr", "min", "sec"]

        private static func componentProportions(for width: CGFloat) -> [CGFloat] {
            [1.0 / 3, 1.0 / 3, 1.0 / 3]
        }

        private static func numberProportions(for width: CGFloat) -> [CGFloat] {
            let numberWidth = min(36, width / 3 * 0.34)
            let proportion = numberWidth / max(width, 1)
            return Array(repeating: proportion, count: 3)
        }

        private static func unitPositions(for width: CGFloat) -> [CGFloat] {
            guard width > 0 else { return [0, 0, 0] }
            let componentWidths = componentProportions(for: width).map { width * $0 }
            let numberWidths = numberProportions(for: width).map { width * $0 }
            let unitWidths = unitWidthProportions(for: width).map { width * $0 }
            let gap: CGFloat = 4
            let numberPositions = numberPositions(for: width)
            var componentStart: CGFloat = 0
            return componentWidths.indices.map { index in
                let position = componentStart + numberPositions[index] +
                    numberWidths[index] + gap
                componentStart += componentWidths[index]
                return position
            }
        }

        private static func numberPositions(for width: CGFloat) -> [CGFloat] {
            guard width > 0 else { return [0, 0, 0] }
            let componentWidths = componentProportions(for: width).map { width * $0 }
            let numberWidths = numberProportions(for: width).map { width * $0 }
            let unitWidths = unitWidthProportions(for: width).map { width * $0 }
            let gap: CGFloat = 4
            return componentWidths.indices.map { index in
                let groupWidth = numberWidths[index] + gap + unitWidths[index]
                return (componentWidths[index] - groupWidth) / 2
            }
        }

        private static func unitWidthProportions(for width: CGFloat) -> [CGFloat] {
            let unitWidth = min(46, width / 3 * 0.42)
            let proportion = unitWidth / max(width, 1)
            return Array(repeating: proportion, count: 3)
        }

        func makeCoordinator() -> Coordinator {
            Coordinator(self)
        }

        func makeUIView(context: Context) -> WheelContainer {
            let container = WheelContainer()
            let picker = container.pickerView
            picker.dataSource = context.coordinator
            picker.delegate = context.coordinator
            picker.accessibilityLabel = "Duration"
            if selectCurrentValues(in: picker) {
                for component in 0..<3 {
                    picker.reloadComponent(component)
                }
            }
            return container
        }

        func updateUIView(_ container: WheelContainer, context: Context) {
            context.coordinator.parent = self
            let picker = container.pickerView
            let width = picker.bounds.width
            let widthChanged = abs(width - context.coordinator.lastKnownWidth) > 0.5
            if widthChanged {
                context.coordinator.lastKnownWidth = width
                picker.reloadAllComponents()
            }
            let selectionChanged = selectCurrentValues(in: picker)
            if widthChanged || selectionChanged {
                for component in 0..<3 {
                    picker.reloadComponent(component)
                }
            }
        }

        func sizeThatFits(
            _ proposal: ProposedViewSize,
            uiView: WheelContainer,
            context: Context
        ) -> CGSize? {
            CGSize(width: proposal.width ?? 320, height: 216)
        }

        private func selectCurrentValues(in picker: UIPickerView) -> Bool {
            let maximumHours = maximumDurationSeconds.map { $0 / 3_600 }
            var selectedHours = min(max(hours, 0), maximumHours ?? 23)
            var selectedMinutes = min(max(minutes, 0), 59)
            var selectedSeconds = min(max(seconds, 0), 59)
            if let maximumDurationSeconds {
                let selectedTotal = selectedHours * 3_600 +
                    selectedMinutes * 60 + selectedSeconds
                let boundedTotal = min(maximumDurationSeconds, selectedTotal)
                selectedHours = boundedTotal / 3_600
                selectedMinutes = (boundedTotal % 3_600) / 60
                selectedSeconds = boundedTotal % 60
                hours = selectedHours
                minutes = selectedMinutes
                seconds = selectedSeconds
            }
            let values = [selectedHours, selectedMinutes, selectedSeconds]
            var selectionChanged = false
            for (component, value) in values.enumerated()
            where picker.selectedRow(inComponent: component) != value {
                picker.selectRow(value, inComponent: component, animated: false)
                selectionChanged = true
            }
            return selectionChanged
        }

        final class WheelContainer: UIView {
            let pickerView = UIPickerView()
            private let unitLabels = DurationWheel.units.map { title in
                let label = UILabel()
                label.text = title
                label.textColor = .label
                label.textAlignment = .left
                label.adjustsFontSizeToFitWidth = true
                label.minimumScaleFactor = 0.8
                label.numberOfLines = 1
                label.isAccessibilityElement = false
                label.isUserInteractionEnabled = false
                return label
            }

            override init(frame: CGRect) {
                super.init(frame: frame)
                backgroundColor = .clear
                pickerView.backgroundColor = .clear
                addSubview(pickerView)
                unitLabels.forEach { addSubview($0) }
            }

            required init?(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }

            override func layoutSubviews() {
                super.layoutSubviews()
                pickerView.frame = bounds

                let positions = DurationWheel.unitPositions(for: bounds.width)
                let widths = DurationWheel.unitWidthProportions(for: bounds.width)
                let compact = bounds.width < 360
                let rowHeight = pickerView.rowSize(forComponent: 0).height
                for (index, label) in unitLabels.enumerated() {
                    label.font = UIFont.systemFont(
                        ofSize: compact ? 17 : 18,
                        weight: .regular
                    )
                    label.frame = CGRect(
                        x: positions[index],
                        y: (bounds.height - rowHeight) / 2 + 2,
                        width: bounds.width * widths[index],
                        height: rowHeight
                    )
                }
            }
        }

        private final class WheelRowView: UIView {
            let numberLabel = UILabel()
            private var numberWidth: CGFloat = 0
            private var numberX: CGFloat = 0

            override init(frame: CGRect) {
                super.init(frame: frame)
                backgroundColor = .clear
                numberLabel.textAlignment = .center
                numberLabel.adjustsFontSizeToFitWidth = true
                numberLabel.minimumScaleFactor = 0.8
                numberLabel.numberOfLines = 1
                addSubview(numberLabel)
            }

            required init?(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }

            func configure(
                row: Int,
                unit: String,
                width: CGFloat,
                numberX: CGFloat,
                numberWidth: CGFloat,
                height: CGFloat,
                fontSize: CGFloat,
                selected: Bool
            ) {
                self.numberWidth = numberWidth
                self.numberX = numberX
                frame = CGRect(x: 0, y: 0, width: width, height: height)
                numberLabel.text = "\(row)"
                numberLabel.accessibilityLabel = "\(row) \(unit)"
                numberLabel.textColor = .label
                numberLabel.font = UIFont.monospacedDigitSystemFont(
                    ofSize: fontSize,
                    weight: .regular
                )
                setNeedsLayout()
            }

            override func layoutSubviews() {
                super.layoutSubviews()
                numberLabel.frame = CGRect(
                    x: numberX,
                    y: 0,
                    width: min(numberWidth, bounds.width),
                    height: bounds.height
                )
            }
        }

        final class Coordinator: NSObject,
            UIPickerViewDataSource,
            UIPickerViewDelegate {
            var parent: DurationWheel
            var lastKnownWidth: CGFloat = 0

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
                switch component {
                case 0:
                    return max(
                        1,
                        (parent.maximumDurationSeconds.map { $0 / 3_600 } ?? 23) + 1
                    )
                case 1:
                    guard let maximumDurationSeconds = parent.maximumDurationSeconds,
                          parent.hours == maximumDurationSeconds / 3_600 else {
                        return 60
                    }
                    return (maximumDurationSeconds % 3_600) / 60 + 1
                case 2:
                    guard let maximumDurationSeconds = parent.maximumDurationSeconds,
                          parent.hours == maximumDurationSeconds / 3_600,
                          parent.minutes == (maximumDurationSeconds % 3_600) / 60 else {
                        return 60
                    }
                    return maximumDurationSeconds % 60 + 1
                default:
                    return 1
                }
            }

            func pickerView(
                _ pickerView: UIPickerView,
                viewForRow row: Int,
                forComponent component: Int,
                reusing view: UIView?
            ) -> UIView {
                let rowView = (view as? WheelRowView) ?? WheelRowView()
                let isCompact = pickerView.bounds.width < 360
                let unit = DurationWheel.units[component]
                let selected = pickerView.selectedRow(inComponent: component) == row
                let width = pickerView.bounds.width
                rowView.configure(
                    row: row,
                    unit: unit,
                    width: width * DurationWheel.componentProportions(for: width)[component],
                    numberX: DurationWheel.numberPositions(for: width)[component],
                    numberWidth: width * DurationWheel.numberProportions(for: width)[component],
                    height: pickerView.rowSize(forComponent: component).height,
                    fontSize: selected ? (isCompact ? 21 : 22) : (isCompact ? 19 : 20),
                    selected: selected
                )
                return rowView
            }

            func pickerView(
                _ pickerView: UIPickerView,
                widthForComponent component: Int
            ) -> CGFloat {
                pickerView.bounds.width *
                    DurationWheel.componentProportions(for: pickerView.bounds.width)[component]
            }

            func pickerView(
                _ pickerView: UIPickerView,
                didSelectRow row: Int,
                inComponent component: Int
            ) {
                switch component {
                case 0:
                    parent.hours = row
                    if let maximum = parent.maximumDurationSeconds {
                        if parent.hours == maximum / 3_600 {
                            parent.minutes = min(parent.minutes, (maximum % 3_600) / 60)
                            if parent.minutes == (maximum % 3_600) / 60 {
                                parent.seconds = min(parent.seconds, maximum % 60)
                            }
                        }
                        pickerView.reloadComponent(1)
                        pickerView.selectRow(parent.minutes, inComponent: 1, animated: false)
                        pickerView.reloadComponent(2)
                        pickerView.selectRow(parent.seconds, inComponent: 2, animated: false)
                    }
                case 1:
                    parent.minutes = row
                    if let maximum = parent.maximumDurationSeconds,
                       parent.hours == maximum / 3_600 {
                        if parent.minutes == (maximum % 3_600) / 60 {
                            parent.seconds = min(parent.seconds, maximum % 60)
                        }
                        pickerView.reloadComponent(2)
                        pickerView.selectRow(parent.seconds, inComponent: 2, animated: false)
                    }
                case 2:
                    parent.seconds = row
                default:
                    break
                }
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

private struct ManualSessionEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: TimerStore
    let onAdded: (TrackedSession) -> Void
    @State private var activity = ""
    @State private var details = ""
    @State private var category = ActivityCategory.business.rawValue
    @State private var startedAt = Date().addingTimeInterval(-30 * 60)
    @State private var durationHours = 0
    @State private var durationMinutes = 30
    @State private var durationSeconds = 0

    private var duration: Int {
        durationHours * 3_600 + durationMinutes * 60 + durationSeconds
    }

    private var endedAt: Date {
        startedAt.addingTimeInterval(TimeInterval(duration))
    }

    private var isSleepCategory: Bool {
        category.caseInsensitiveCompare(ActivityCategory.sleep.rawValue) == .orderedSame
    }

    private var canAdd: Bool {
        (isSleepCategory || !activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) &&
            (1...(24 * 60 * 60)).contains(duration) &&
            endedAt <= Date()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Activity") {
                    Picker("Category", selection: $category) {
                        ForEach(store.categories, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    if isSleepCategory {
                        LabeledContent("Activity", value: ActivityCategory.sleepActivityTitle)
                    } else {
                        TextField("Task title", text: $activity)
                    }
                    TextField("Details (optional)", text: $details, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("When") {
                    DatePicker(
                        "Start date",
                        selection: $startedAt,
                        displayedComponents: .date
                    )
                    DatePicker(
                        "Start time",
                        selection: $startedAt,
                        displayedComponents: .hourAndMinute
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Duration")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        TimerView.DurationWheel(
                            hours: $durationHours,
                            minutes: $durationMinutes,
                            seconds: $durationSeconds,
                            maximumDurationSeconds: 24 * 60 * 60
                        )
                        .frame(height: 150)
                    }
                    .listRowInsets(EdgeInsets())
                    HStack {
                        Text("End time")
                        Spacer()
                        Text(endedAt.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    if duration == 0 {
                        Text("Choose a duration greater than zero.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if endedAt > Date() {
                        Text("The end time must be now or earlier.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Add past session")
            .navigationBarTitleDisplayMode(.inline)
            .presentationDetents([.large])
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let session = store.addManualCompletedSession(
                            activity: isSleepCategory
                                ? ActivityCategory.sleepActivityTitle
                                : activity,
                            details: details,
                            category: category,
                            startedAt: startedAt,
                            durationSeconds: duration
                        ) else {
                            return
                        }
                        onAdded(session)
                        dismiss()
                    }
                    .disabled(!canAdd)
                }
            }
        }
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
