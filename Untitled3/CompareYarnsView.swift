//
//  CompareYarnsView.swift
//  Untitled3
//

import SwiftUI

struct CompareYarnsView: View {
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @State private var selectedIDs: [UUID] = []
    @State private var showPaywall = false

    private var allEntries: [YarnEntry] {
        store.entries.sorted { $0.dateAdded > $1.dateAdded }
    }

    private var selectedEntries: [YarnEntry] {
        selectedIDs.compactMap { id in store.entries.first { $0.id == id } }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pickerChips
                if selectedEntries.count >= 2 {
                    comparisonCard
                } else {
                    emptyPrompt
                }
                Text("All figures are user-entered estimates.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Compare yarns")
        .navigationBarTitleDisplayMode(.inline)
        .proRibbon()
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
        }
    }

    // MARK: - Picker

    private var pickerChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pick up to three skeins")
                .font(.caption)
                .foregroundStyle(Theme.muted)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(allEntries) { entry in
                        let isSelected = selectedIDs.contains(entry.id)
                        Button {
                            toggle(entry.id)
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(entry.colorPreset?.color ?? Theme.muted)
                                    .frame(width: 10, height: 10)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                                    .lineLimit(1)
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(isSelected ? Theme.teal : Theme.card))
                            .foregroundStyle(isSelected ? .white : Theme.ink)
                            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func toggle(_ id: UUID) {
        // Compare is a Pro tool: the screen stays browsable, but picking
        // skeins opens the paywall until Pro is unlocked.
        guard pro.isPro else {
            showPaywall = true
            return
        }
        if let index = selectedIDs.firstIndex(of: id) {
            selectedIDs.remove(at: index)
        } else if selectedIDs.count < 3 {
            selectedIDs.append(id)
        } else {
            selectedIDs.removeFirst()
            selectedIDs.append(id)
        }
    }

    // MARK: - Comparison card

    private var comparisonCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow
            specRow("Weight") {
                ForEach(selectedEntries) { entry in
                    valueCell(
                        entry.displayWeight,
                        color: rowColor(selectedEntries.map(\.displayWeight))
                    )
                }
            }
            specRow("Fiber") {
                ForEach(selectedEntries) { entry in
                    let value = entry.fiber.isEmpty ? "—" : entry.fiber
                    valueCell(
                        value,
                        color: rowColor(selectedEntries.map { $0.fiber.isEmpty ? "—" : $0.fiber })
                    )
                }
            }
            specRow("Dye lot") {
                ForEach(selectedEntries) { entry in
                    let value = lotText(entry)
                    valueCell(
                        value,
                        color: rowColor(selectedEntries.map(lotText))
                    )
                }
            }
            specRow("Remaining") {
                ForEach(selectedEntries) { entry in
                    valueCell(remainingText(entry), color: Theme.ink)
                }
            }
            specRow("Approx meters") {
                ForEach(selectedEntries) { entry in
                    valueCell(
                        String(format: "≈ %.0f m", meters(of: entry)),
                        color: Theme.ink
                    )
                }
            }

            Divider()
            verdict
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 14) {
            Color.clear.frame(width: 64, height: 0)
            ForEach(selectedEntries) { entry in
                headerCell(entry)
            }
        }
    }

    private func headerCell(_ entry: YarnEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Circle()
                .fill(entry.colorPreset?.color ?? Theme.muted)
                .frame(width: 24, height: 24)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
            Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func specRow(
        _ title: String,
        @ViewBuilder values: () -> some View
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .frame(width: 64, alignment: .leading)
            values()
        }
    }

    private func valueCell(_ text: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(color)
                .lineLimit(2)
            if color == Theme.terracotta {
                Circle()
                    .fill(Theme.terracotta)
                    .frame(width: 5, height: 5)
                    .padding(.top, 5)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Verdict

    private var verdict: some View {
        let entries = selectedEntries
        let weights = Set(entries.map(\.displayWeight))
        let lots = Set(entries.compactMap { entry -> String? in
            guard let lot = entry.dyeLot, !lot.isEmpty else { return nil }
            return lot.lowercased()
        })

        let icon: String
        let text: String
        let color: Color
        if weights.count > 1 {
            icon = "exclamationmark.triangle.fill"
            text = "Mixed weights — check gauge"
            color = Theme.terracotta
        } else if lots.count > 1 {
            icon = "exclamationmark.triangle.fill"
            text = "Different dye lots — results may vary"
            color = Theme.terracotta
        } else {
            icon = "checkmark.circle.fill"
            text = "Same weight — good substitutes"
            color = Theme.teal
        }

        return HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
            Spacer(minLength: 0)
        }
    }

    // MARK: - Helpers

    private func lotText(_ entry: YarnEntry) -> String {
        guard let lot = entry.dyeLot, !lot.isEmpty else { return "—" }
        return "Lot \(lot)"
    }

    private func remainingText(_ entry: YarnEntry) -> String {
        let available = store.availableAmount(for: entry)
        return "≈ \(YarnEntry.formatAmount(available)) \(entry.unit.rawValue)"
    }

    private func meters(of entry: YarnEntry) -> Double {
        if entry.unit.family == .length {
            return entry.amount * entry.unit.factorToBase
        }
        let grams = entry.amount * entry.unit.factorToBase
        return grams / 100 * entry.weight.metersPer100g
    }

    /// Teal when every value in the row matches, terracotta when they differ.
    private func rowColor(_ values: [String]) -> Color {
        let normalized = values.map {
            $0.trimmingCharacters(in: .whitespaces).lowercased()
        }
        return Set(normalized).count <= 1 ? Theme.teal : Theme.terracotta
    }

    private var emptyPrompt: some View {
        VStack(spacing: 10) {
            Image(systemName: "rectangle.split.2x1")
                .font(.system(size: 34))
                .foregroundStyle(Theme.teal)
            Text(selectedEntries.count == 1 ? "Pick one more skein to compare" : "Pick two or three skeins to compare")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Their weight, fiber, dye lot and amounts line up side by side.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 4)
    }
}

#Preview {
    NavigationStack {
        CompareYarnsView(store: StashStore())
            .environmentObject(ProManager())
    }
}