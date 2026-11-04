//
//  StashDivingView.swift
//  Untitled3
//
//  Stash-diving: pick what you want to make and see which skeins,
//  skein combos and weight groups in your stash could cover it.
//

import SwiftUI

// MARK: - Suggestion model

/// One stash entry scored against the planned item.
struct DiveCandidate: Identifiable {
    let entry: YarnEntry
    let availableMeters: Double
    let requiredMeters: Double

    var id: UUID { entry.id }
    var ratio: Double { requiredMeters > 0 ? availableMeters / requiredMeters : 0 }
    var isReady: Bool { ratio >= 1.0 }
    var surplusMeters: Double { max(0, availableMeters - requiredMeters) }
    var shortfallMeters: Double { max(0, requiredMeters - availableMeters) }
}

/// Several skeins of the same weight that reach the total together.
struct DiveCombo: Identifiable {
    let entries: [YarnEntry]
    let totalMeters: Double
    let requiredMeters: Double

    var id: String { entries.map(\.id.uuidString).joined(separator: "-") }
    var ratio: Double { requiredMeters > 0 ? totalMeters / requiredMeters : 0 }
}

/// All yarn of one weight class, scored against the planned item.
struct DiveWeightGroup: Identifiable {
    let weight: YarnWeight
    let totalMeters: Double
    let requiredMeters: Double

    var id: String { weight.rawValue }
    var isReady: Bool { totalMeters >= requiredMeters }
}

// MARK: - Screen

struct StashDivingView: View {
    @ObservedObject var store: StashStore
    @State private var item: PlannedItem = .socks

    private var candidates: [DiveCandidate] {
        store.entries.compactMap { entry in
            let available = store.availableAmount(for: entry)
            guard available > 0.001 else { return nil }
            let meters: Double
            if entry.unit.family == .length {
                meters = available * entry.unit.factorToBase
            } else {
                meters = available * entry.unit.factorToBase * entry.weight.metersPer100g / 100
            }
            guard meters > 0 else { return nil }
            return DiveCandidate(
                entry: entry,
                availableMeters: meters,
                requiredMeters: item.baseMeters * entry.weight.sizeFactor
            )
        }
    }

    /// Singles that cover the item on their own, best fit first.
    private var readySingles: [DiveCandidate] {
        candidates
            .filter { $0.isReady }
            .sorted { $0.ratio < $1.ratio }
            .prefix(10)
            .map { $0 }
    }

    /// Singles that come close but might fall just short.
    private var closeSingles: [DiveCandidate] {
        candidates
            .filter { $0.ratio >= 0.85 && !$0.isReady }
            .sorted { $0.ratio > $1.ratio }
            .prefix(6)
            .map { $0 }
    }

    /// Same-weight skein pairs (or trios when no pair does) that reach the
    /// total together, least surplus first.
    private var combos: [DiveCombo] {
        let groups = Dictionary(grouping: candidates, by: { $0.entry.weight })
        var results: [DiveCombo] = []
        for (weight, group) in groups where group.count >= 2 {
            let required = item.baseMeters * weight.sizeFactor

            var pairCount = 0
            for i in 0..<group.count {
                for j in (i + 1)..<group.count {
                    let pair = [group[i], group[j]]
                    let total = pair.reduce(0.0) { $0 + $1.availableMeters }
                    if total >= required {
                        results.append(DiveCombo(entries: pair.map(\.entry), totalMeters: total, requiredMeters: required))
                        pairCount += 1
                    }
                }
            }

            if pairCount == 0, group.count >= 3 {
                for i in 0..<group.count {
                    for j in (i + 1)..<group.count {
                        for k in (j + 1)..<group.count {
                            let trio = [group[i], group[j], group[k]]
                            let total = trio.reduce(0.0) { $0 + $1.availableMeters }
                            if total >= required {
                                results.append(DiveCombo(entries: trio.map(\.entry), totalMeters: total, requiredMeters: required))
                            }
                        }
                    }
                }
            }
        }
        return Array(results.sorted { $0.ratio < $1.ratio }.prefix(8))
    }

    /// Every weight class in the stash, grouped with its combined total.
    private var weightGroups: [DiveWeightGroup] {
        Dictionary(grouping: candidates, by: { $0.entry.weight })
            .map { weight, group in
                DiveWeightGroup(
                    weight: weight,
                    totalMeters: group.reduce(0.0) { $0 + $1.availableMeters },
                    requiredMeters: item.baseMeters * weight.sizeFactor
                )
            }
            .sorted {
                if $0.isReady != $1.isReady { return $0.isReady }
                return $0.totalMeters > $1.totalMeters
            }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                itemPicker
                needLine

                if candidates.isEmpty {
                    emptyStash
                } else {
                    if !readySingles.isEmpty {
                        singlesSection(title: "Ready to go", candidates: readySingles, readyStyle: true)
                    }
                    if !combos.isEmpty {
                        combosSection
                    }
                    if !closeSingles.isEmpty {
                        singlesSection(title: "Close call", candidates: closeSingles, readyStyle: false, withSubstitutionHints: true)
                    }
                    if !weightGroups.isEmpty {
                        weightsSection
                    }
                }

                disclaimer
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Stash diving")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Find a project")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Pick what you want to make — we'll check your stash.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var itemPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(PlannedItem.allCases) { candidate in
                    Button {
                        withAnimation(.snappy) { item = candidate }
                    } label: {
                        Text(candidate.rawValue)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(item == candidate ? Theme.teal : Theme.card))
                            .foregroundStyle(item == candidate ? .white : Theme.ink)
                            .shadow(color: .black.opacity(item == candidate ? 0 : 0.04), radius: 5, y: 2)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var needLine: some View {
        Text("A typical \(item.rawValue.lowercased()) uses ≈ \(YardagePlanner.format(item.baseMeters)) of DK-weight yarn — thicker and thinner weights scale automatically.")
            .font(.caption)
            .foregroundStyle(Theme.muted)
    }

    private func singlesSection(title: String, candidates: [DiveCandidate], readyStyle: Bool, withSubstitutionHints: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(title, count: candidates.count)
            VStack(spacing: 10) {
                ForEach(candidates) { candidate in
                    VStack(spacing: 8) {
                        NavigationLink {
                            YarnDetailView(entryID: candidate.entry.id, store: store)
                        } label: {
                            candidateCard(candidate, readyStyle: readyStyle)
                        }
                        .buttonStyle(.plain)
                        if withSubstitutionHints {
                            substitutionHints(for: candidate.entry)
                        }
                    }
                }
            }
        }
    }

    /// A small 'Could substitute' list shown under close-call skeins:
    /// same-weight yarns whose fiber complements and whose available
    /// meters come close to the skein's own.
    private func substitutionHints(for entry: YarnEntry) -> some View {
        let hints = SubstitutionHints.substitutes(for: entry, in: store, limit: 2)
        return Group {
            if !hints.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Could substitute")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.muted)
                    ForEach(hints) { hint in
                        NavigationLink {
                            YarnDetailView(entryID: hint.entry.id, store: store)
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(hint.entry.colorPreset?.color ?? Theme.muted)
                                    .frame(width: 12, height: 12)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                                Text(hint.entry.name.isEmpty ? "Untitled yarn" : hint.entry.name)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text("≈ \(YardagePlanner.format(hint.availableMeters))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Theme.teal)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.muted.opacity(0.6))
                            }
                        }
                        .buttonStyle(.plain)
                        if hint.id != hints.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.tealSoft))
            }
        }
    }

    private func candidateCard(_ candidate: DiveCandidate, readyStyle: Bool) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(candidate.entry.colorPreset?.color ?? Theme.muted)
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.06), radius: 3, y: 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(candidate.entry.name.isEmpty ? "Untitled yarn" : candidate.entry.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(candidate.entry.displayWeight)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                    if !candidate.entry.fiber.isEmpty {
                        Text(candidate.entry.fiber)
                            .font(.caption2)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text("≈ \(YardagePlanner.format(candidate.availableMeters))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.teal)
                if readyStyle {
                    Text("Enough for \(item.rawValue.lowercased())")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                } else {
                    Text("≈ \(YardagePlanner.format(candidate.shortfallMeters)) short")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.terracotta)
                }
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.muted.opacity(0.6))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private var combosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Skein combos", count: combos.count)
            VStack(spacing: 10) {
                ForEach(combos) { combo in
                    comboCard(combo)
                }
            }
        }
    }

    private func comboCard(_ combo: DiveCombo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                HStack(spacing: -8) {
                    ForEach(combo.entries) { entry in
                        Circle()
                            .fill(entry.colorPreset?.color ?? Theme.muted)
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                    }
                }
                .shadow(color: .black.opacity(0.06), radius: 3, y: 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(combo.entries.count) skeins together")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text(combo.entries[0].displayWeight)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("≈ \(YardagePlanner.format(combo.totalMeters))")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.teal)
                    Text("Enough for \(item.rawValue.lowercased())")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }

            Divider()

            ForEach(combo.entries) { entry in
                NavigationLink {
                    YarnDetailView(entryID: entry.id, store: store)
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(entry.colorPreset?.color ?? Theme.muted)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text("≈ \(YarnEntry.formatAmount(store.availableAmount(for: entry))) \(entry.unit.rawValue)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.teal)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.muted.opacity(0.6))
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private var weightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Your weights for this", count: nil)
            VStack(spacing: 0) {
                ForEach(weightGroups) { group in
                    HStack {
                        Text(group.weight.rawValue)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Text("≈ \(YardagePlanner.format(group.totalMeters)) available")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                        Text(group.isReady ? "Enough" : "Not quite")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(group.isReady ? Theme.tealSoft : Theme.terracottaSoft))
                            .foregroundStyle(group.isReady ? Theme.teal : Theme.terracotta)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)

                    if group.id != weightGroups.last?.id {
                        Divider()
                            .padding(.horizontal, 14)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
        }
    }

    private var emptyStash: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkle.magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(Theme.muted)
            Text("Nothing to dive into yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Add yarn with an amount and your stash will show up here.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
    }

    private var disclaimer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("Estimates depend entirely on the data you entered and typical yarn averages — not a guarantee.")
            } icon: {
                Image(systemName: "info.circle")
            }
            .font(.caption2)
            .foregroundStyle(Theme.muted)

            Label {
                Text("Gram and ounce amounts are converted with a typical meters-per-100 g for their yarn weight.")
            } icon: {
                Image(systemName: "arrow.triangle.swap")
            }
            .font(.caption2)
            .foregroundStyle(Theme.muted)
        }
    }

    private func sectionTitle(_ title: String, count: Int?) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)
            if let count, count > 1 {
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.terracottaSoft))
                    .foregroundStyle(Theme.terracotta)
            }
            Spacer(minLength: 0)
        }
    }
}

#Preview {
    NavigationStack {
        StashDivingView(store: StashStore())
    }
}