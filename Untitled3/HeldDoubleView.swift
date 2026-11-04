//
//  HeldDoubleView.swift
//  Untitled3
//

import SwiftUI

/// A yarn-math screen for marls: pick two stash yarns and see the combined
/// effective weight class when held double, the combined meters per 100 g,
/// and the total available meters across both yarns.
struct HeldDoubleView: View {
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var showPaywall = false

    private var sortedEntries: [YarnEntry] {
        store.entries.sorted { $0.dateAdded > $1.dateAdded }
    }

    private var first: YarnEntry? {
        firstID.flatMap { id in store.entries.first { $0.id == id } }
    }

    private var second: YarnEntry? {
        secondID.flatMap { id in store.entries.first { $0.id == id } }
    }

    /// Effective meters per 100 g when both strands are worked together:
    /// 200 g of yarn now contains (m1 + m2) meters, so the combined figure
    /// is the average of each yarn's typical meters per 100 g.
    private var combinedMetersPer100g: Double? {
        guard let first, let second else { return nil }
        return (first.weight.metersPer100g + second.weight.metersPer100g) / 2
    }

    /// The standard weight class whose typical meters per 100 g comes
    /// closest to the combined figure (custom is a label, not a class).
    private var combinedWeight: YarnWeight? {
        guard let combined = combinedMetersPer100g else { return nil }
        let candidates = YarnWeight.allCases.filter { $0 != .custom }
        return candidates.min {
            abs($0.metersPer100g - combined) < abs($1.metersPer100g - combined)
        }
    }

    /// Total meters available across both yarns, computed from each entry's
    /// own amounts (weight amounts via their typical meters per 100 g).
    private var totalAvailableMeters: Double? {
        guard let first, let second else { return nil }
        let availableMeters: (YarnEntry) -> Double = { entry in
            entry.meters(of: store.availableAmount(for: entry), in: entry.unit)
        }
        return availableMeters(first) + availableMeters(second)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Marl two yarns into one thicker strand")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)

                if sortedEntries.isEmpty {
                    emptyStashPrompt
                } else {
                    pickerRow(1)
                    swapRow
                    pickerRow(2)
                    resultCard
                }

                Text("Combines typical averages for each yarn weight — figures are estimates, not guarantees.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Held double")
        .navigationBarTitleDisplayMode(.inline)
        .proRibbon()
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
        }
    }

    // MARK: - Pickers

    private func pickerRow(_ position: Int) -> some View {
        let entry = position == 1 ? first : second
        let selection = position == 1 ? $firstID : $secondID

        return Group {
            if pro.isPro {
                Menu {
                    Picker(position == 1 ? "First yarn" : "Second yarn", selection: selection) {
                        Text("None").tag(UUID?.none)
                        ForEach(sortedEntries) { candidate in
                            Text(candidate.name.isEmpty ? "Untitled yarn" : candidate.name)
                                .tag(UUID?.some(candidate.id))
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    pickerLabel(entry, position: position)
                }
            } else {
                // Held double is a Pro tool: the screen stays browsable, but
                // choosing a yarn opens the paywall until Pro is unlocked.
                Button {
                    showPaywall = true
                } label: {
                    pickerLabel(entry, position: position)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func pickerLabel(_ entry: YarnEntry?, position: Int) -> some View {
        HStack(spacing: 12) {
                Group {
                    if let color = entry?.colorPreset?.color {
                        Circle().fill(color)
                    } else {
                        Circle()
                            .fill(Theme.tealSoft)
                            .overlay(
                                Image(systemName: "plus")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.teal)
                            )
                    }
                }
                .frame(width: 40, height: 40)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)

                VStack(alignment: .leading, spacing: 3) {
                    Text(entry?.name.isEmpty == false ? entry!.name : (position == 1 ? "Choose first yarn" : "Choose second yarn"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(entry == nil ? Theme.muted : Theme.ink)
                        .lineLimit(1)
                    if let entry {
                        HStack(spacing: 6) {
                            Text(entry.displayWeight)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.tealSoft))
                                .foregroundStyle(Theme.teal)
                            Text("≈ \(String(format: "%.0f", entry.meters(of: store.availableAmount(for: entry), in: entry.unit))) m free")
                                .font(.caption2)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }

                Spacer(minLength: 0)
                Image(systemName: "chevron.up.down")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var swapRow: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(Theme.muted.opacity(0.25))
                .frame(height: 1)
            Button {
                withAnimation(.snappy) { swap() }
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.footnote.weight(.semibold))
                    .padding(8)
                    .background(Circle().fill(Theme.card))
                    .foregroundStyle(Theme.terracotta)
                    .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
            }
            .disabled(firstID == nil && secondID == nil)
            .accessibilityLabel("Swap yarns")
            Rectangle()
                .fill(Theme.muted.opacity(0.25))
                .frame(height: 1)
        }
    }

    private func swap() {
        let temporary = firstID
        firstID = secondID
        secondID = temporary
    }

    // MARK: - Result

    private var resultCard: some View {
        Group {
            if let combined = combinedMetersPer100g,
               let weight = combinedWeight,
               let total = totalAvailableMeters {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: -10) {
                        ForEach(Array([first, second].compactMap { $0 }.enumerated()), id: \.offset) { _, entry in
                            Circle()
                                .fill(entry.colorPreset?.color ?? Theme.muted)
                                .frame(width: 34, height: 34)
                                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                                .zIndex(Double(2 - (entry.id == first?.id ? 0 : 1)))
                        }
                    }
                    .accessibilityHidden(true)

                    Text("Held together, these yarns make…")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)

                    Text("≈ \(weight.rawValue) when held double")
                        .font(.system(.title2, design: .serif).weight(.bold))
                        .foregroundStyle(Theme.teal)

                    Divider()

                    statRow("Combined thickness", "≈ \(String(format: "%.0f", combined)) m per 100 g")
                    statRow("Total available", "≈ \(String(format: "%.0f", total)) m across both yarns")
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.triangle.merge")
                        .font(.system(size: 34))
                        .foregroundStyle(Theme.teal)
                    Text("Pick two stash yarns to combine")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Text("The screen works out how thick they are together and how many meters you have.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 44)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
            }
        }
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 12)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
                .multilineTextAlignment(.trailing)
        }
    }

    private var emptyStashPrompt: some View {
        VStack(spacing: 10) {
            Image(systemName: "arrow.triangle.merge")
                .font(.system(size: 34))
                .foregroundStyle(Theme.teal)
            Text("No yarn in the stash yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Add skeins to your stash, then pick two here to see how thick they work together.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 44)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
    }
}

#Preview {
    NavigationStack {
        HeldDoubleView(store: StashStore())
            .environmentObject(ProManager())
    }
}