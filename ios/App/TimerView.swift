import GoogleSignIn
import SwiftUI

struct TimerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @State private var activity = ""
    @State private var category = ActivityCategory.business.rawValue
    @State private var visibleRecentSessionCount = 10

    var body: some View {
        TabView {
            timerTab
                .tabItem { Label("Timer", systemImage: "timer") }

            TrackerDashboardView(store: store)
                .tabItem { Label("Your time", systemImage: "chart.bar.xaxis") }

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
                                    Task { await store.stop() }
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

                        if category == ActivityCategory.sleep.rawValue {
                            Text("Sleep will be recorded automatically as the activity.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            TextField("What are you doing?", text: $activity)
                                .textInputAutocapitalization(.sentences)
                        }

                        Button {
                            store.start(activity: activity, category: category)
                        } label: {
                            HStack(spacing: 8) {
                                Spacer(minLength: 0)
                                Image("ClockIcon")
                                    .renderingMode(.template)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 20, height: 20)
                                Text("Start timer")
                                Spacer(minLength: 0)
                            }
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
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.activity)
                                    .font(.headline)
                                Text("\(session.category) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(TimerClockFormatter.string(from: session.duration))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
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
            .refreshable { await store.synchronize() }
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

}
