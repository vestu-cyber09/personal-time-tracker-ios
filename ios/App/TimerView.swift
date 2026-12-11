import GoogleSignIn
import SwiftUI

struct TimerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @State private var activity = ""
    @State private var category = ActivityCategory.business.rawValue

    var body: some View {
        TabView {
            timerTab
                .tabItem { Label("Timer", systemImage: "timer") }

            TrackerDashboardView(store: store)
                .tabItem { Label("Your time", systemImage: "chart.bar.xaxis") }

            SleepTrackerView(store: store)
                .tabItem { Label("Sleep", systemImage: "bed.double") }

            TrackerSettingsView(store: store)
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(.green)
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
                                Text(timerText(elapsed: activeSession.elapsed(at: context.date)))
                                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .accessibilityLabel("Elapsed time")
                            }
                            HStack(spacing: 12) {
                                Button {
                                    Task { await store.togglePause() }
                                } label: {
                                    Label(activeSession.isPaused ? "Resume" : "Pause", systemImage: activeSession.isPaused ? "play.fill" : "pause.fill")
                                        .frame(maxWidth: .infinity)
                                        .font(.headline)
                                }
                                .buttonStyle(.bordered)

                                Button(role: .destructive) {
                                    Task { await store.stop() }
                                } label: {
                                    Label("Stop", systemImage: "stop.fill")
                                        .frame(maxWidth: .infinity)
                                        .font(.headline)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        .padding(.vertical, 8)
                    } else {
                        TextField("What are you doing?", text: $activity)
                            .textInputAutocapitalization(.sentences)

                        Picker("Category", selection: $category) {
                            ForEach(store.categories, id: \.self) { item in
                                Text(item).tag(item)
                            }
                        }

                        Button {
                            store.start(activity: activity, category: category)
                        } label: {
                            Label("Start timer", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("Recent sessions") {
                    if store.sessions.isEmpty {
                        Text("Completed sessions will appear here.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.sessions.prefix(10)) { session in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.activity)
                                    .font(.headline)
                                Text("\(session.category) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(timerText(elapsed: session.duration))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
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

    private func timerText(elapsed: TimeInterval) -> String {
        let totalSeconds = max(0, Int(elapsed))
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
