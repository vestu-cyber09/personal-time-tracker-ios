import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var store = SessionStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TIME TRACKER")
                    .font(.caption.weight(.semibold))
                    .tracking(1.5)
                    .foregroundStyle(.secondary)
                Text("Stay present.")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
            }

            if let session = store.activeSession {
                activeTimer(session)
            } else {
                startForm
            }

            Spacer(minLength: 0)

            Text("Only the active timer stays on this iPhone; no history is saved or synced to Google Sheets.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(uiColor: .systemGroupedBackground))
        .task {
            await store.restoreActivityIfNeeded()
        }
        .alert(
            "Timer could not start",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button("OK") { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private var startForm: some View {
        VStack(alignment: .leading, spacing: 18) {
            TextField("What are you doing?", text: $store.activityDescription)
                .textInputAutocapitalization(.sentences)
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 16))

            Picker("Category", selection: $store.selectedCategory) {
                ForEach(store.categories, id: \.self) { category in
                    Text(category).tag(category)
                }
            }
            .pickerStyle(.menu)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 16))

            Button {
                Task {
                    do {
                        try await store.start()
                    } catch {
                        store.errorMessage = error.localizedDescription
                    }
                }
            } label: {
                Label("Start timer", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(.white)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
    }

    private func activeTimer(_ session: PersistedSession) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Text(session.category.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(.secondary)
                Text(session.activityDescription)
                    .font(.title2.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(session.startedAt, style: .timer)
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.numericText())

            Button {
                Task { await store.stop() }
            } label: {
                Label("Stop timer", systemImage: "stop.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundStyle(.white)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 24))
    }
}
