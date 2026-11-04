//
//  LowStockView.swift
//  Untitled3
//

import SwiftUI

/// The bell list on the Stash home: yarn running low, with the reminder
/// settings (enable toggle and the app-wide default threshold).
struct LowStockView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var lock: AppLockController
    @EnvironmentObject private var pro: ProManager
    @EnvironmentObject private var sync: CloudSyncManager
    @ObservedObject var store: StashStore

    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if store.lowEntries.isEmpty {
                        emptyState
                    } else {
                        Text("\(store.lowEntries.count) \(store.lowEntries.count == 1 ? "skein is" : "skeins are") running low")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)

                        ForEach(store.lowEntries) { entry in
                            row(entry)
                        }
                    }

                    settingsCard
                    syncCard
                    privacyCard
                    sampleCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Theme.cream.ignoresSafeArea())
            .scrollContentBackground(.hidden)
            .navigationTitle("Low yarn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
        }
    }

    // MARK: Rows

    private func row(_ entry: YarnEntry) -> some View {
        let threshold = store.lowThresholdAmount(for: entry)
        let pct = Int(store.lowThresholdPct(for: entry))

        return HStack(spacing: 12) {
            Circle()
                .fill(entry.colorPreset?.color ?? Theme.muted)
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text("≈ \(entry.formattedAmount) \(entry.unit.rawValue) left · \(pct)% of a skein (\(YarnEntry.formatAmount(threshold)) \(entry.unit.rawValue))")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)

            Button {
                withAnimation(.snappy) {
                    store.dismissLowReminder(entryID: entry.id)
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.muted.opacity(0.6))
            }
            .accessibilityLabel("Dismiss reminder for \(entry.name)")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bell.slash")
                .font(.system(size: 40))
                .foregroundStyle(Theme.muted)
            Text("Nothing is running low")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("You'll see skeins here when their remaining amount drops below the threshold.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
    }

    // MARK: Settings

    /// The iCloud sync card: off by default, with an explicit status line
    /// ("Up to date", "Syncing…", or "iCloud off — changes stay on this
    /// device") and graceful degradation to local-only behaviour.
    private var syncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { sync.isEnabled },
                set: { sync.setEnabled($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("iCloud sync")
                        .font(.subheadline)
                    Text("Your stash, projects, wishlist and tools follow you across iPhone and iPad — photos included, no account in the app.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            .tint(Theme.teal)

            HStack(spacing: 6) {
                switch sync.status {
                case .disabled:
                    Label("Off — changes stay on this device.", systemImage: "icloud.slash")
                        .foregroundStyle(Theme.muted)
                case .syncing:
                    ProgressView()
                        .controlSize(.small)
                    Text("Syncing…")
                        .foregroundStyle(Theme.muted)
                case .upToDate:
                    Label("Up to date", systemImage: "checkmark.icloud")
                        .foregroundStyle(Theme.teal)
                case .iCloudOff:
                    Label("iCloud off — changes stay on this device.", systemImage: "icloud.slash")
                        .foregroundStyle(Theme.muted)
                case .error(let message):
                    Label(message, systemImage: "exclamationmark.icloud")
                        .foregroundStyle(Theme.terracotta)
                }
            }
            .font(.caption)

            Text("Newer edits win when a skein or project changed on two devices, and the older version is kept in your local backup folder.")
                .font(.caption)
                .foregroundStyle(Theme.muted)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Privacy")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            Toggle(isOn: Binding(
                get: { lock.isEnabled },
                set: { enabled in
                    if enabled {
                        // The privacy lock is a Pro feature: turning it on
                        // opens the paywall until Pro is unlocked.
                        if !pro.isPro {
                            showPaywall = true
                        } else {
                            lock.requestEnable()
                        }
                    } else {
                        lock.disable()
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Lock Skeinkeeper")
                            .font(.subheadline)
                        if !pro.isPro {
                            ProRibbon()
                        }
                    }
                    Text("Ask for Face ID whenever the app opens or returns from the background. Your device passcode works as a fallback.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }

            if let message = lock.settingsMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Theme.terracotta)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Reminder settings")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            Toggle(isOn: Binding(
                get: { store.lowRemindersEnabled },
                set: { enabled in
                    store.lowRemindersEnabled = enabled
                    if enabled { store.requestReminderAuthorization() }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notifications")
                        .font(.subheadline)
                    Text("Get a system notification when a skein first runs low.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }

            Divider()

            Toggle(isOn: Binding(
                get: { store.deadlineRemindersEnabled },
                set: { enabled in
                    store.deadlineRemindersEnabled = enabled
                    if enabled { store.requestReminderAuthorization() }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deadline reminders")
                        .font(.subheadline)
                    Text("Get a notification ahead of a project's deadline — pick how many days before in the project editor.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }

            Divider()

            Toggle(isOn: Binding(
                get: { store.weeklyNudgeEnabled },
                set: { enabled in
                    store.weeklyNudgeEnabled = enabled
                    if enabled { store.requestReminderAuthorization() }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weekly stash nudge")
                        .font(.subheadline)
                    Text("Every Sunday morning, see how much yarn you used last week against your 30-day pace. Needs a stash-down goal and recorded history.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Default threshold")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(store.defaultLowThresholdPct))% of a full skein")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
                Picker("Default threshold", selection: Binding(
                    get: { store.defaultLowThresholdPct },
                    set: { store.defaultLowThresholdPct = $0 }
                )) {
                    ForEach(StashStore.lowThresholdChoices, id: \.self) { pct in
                        Text("\(Int(pct))%").tag(pct)
                    }
                }
                .pickerStyle(.segmented)
            }

            Text("Each skein can also set its own threshold in the yarn editor. Reminders fire once per skein until it is refilled, and thresholds are estimates — Skeinkeeper doesn't measure your yarn.")
                .font(.caption)
                .foregroundStyle(Theme.muted)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
private var sampleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sample data")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            if store.hasSampleData {
                Text("Your stash includes the onboarding sample skeins and projects. They are real entries you can edit or delete individually — or clear them all at once.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Button {
                    withAnimation(.snappy) { store.removeSampleData() }
                } label: {
                    Label("Remove sample data", systemImage: "trash")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().strokeBorder(Theme.terracotta, lineWidth: 1.5))
                        .foregroundStyle(Theme.terracotta)
                }
            } else {
                Text("Want to look around first? Load a ready-made stash of ten skeins and two projects to explore Skeinkeeper with.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Button {
                    withAnimation(.snappy) { store.loadSampleData() }
                } label: {
                    Label("Load sample stash", systemImage: "wand.and.stars")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Theme.teal))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

#Preview {
    LowStockView(store: StashStore())
        .environmentObject(AppLockController())
        .environmentObject(ProManager())
        .environmentObject(CloudSyncManager())
}