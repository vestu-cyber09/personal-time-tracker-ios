import SwiftUI

struct TimerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = TimerStore()
    @State private var activity = ""
    @State private var category = ActivityCategory.business

    var body: some View {
        NavigationStack {
            List {
                Section("Current activity") {
                    if let activeSession = store.activeSession {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(activeSession.activity)
                                .font(.headline)
                            Text(activeSession.category.rawValue)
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
                                    Text(activeSession.isPaused ? "Resume" : "Pause")
                                        .frame(maxWidth: .infinity)
                                        .font(.headline)
                                }
                                .buttonStyle(.bordered)

                                Button(role: .destructive) {
                                    Task { await store.stop() }
                                } label: {
                                    Text("Stop")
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
                            ForEach(ActivityCategory.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }

                        Button {
                            store.start(activity: activity, category: category)
                        } label: {
                            Text("Start")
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
                        ForEach(store.sessions) { session in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.activity)
                                    .font(.headline)
                                Text("\(session.category.rawValue) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(timerText(elapsed: session.duration))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Personal Timer")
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
                }
            }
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
