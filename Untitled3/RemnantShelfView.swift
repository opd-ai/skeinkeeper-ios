//
//  RemnantShelfView.swift
//  Untitled3
//

import SwiftUI

struct RemnantShelfView: View {
    @ObservedObject var store: StashStore

    @AppStorage("remnantThresholdGrams") private var thresholdGrams: Double = 50.0

    @State private var filterLot: String?

    static let thresholdOptions: [Double] = [25, 50, 100, 150, 200]

    // MARK: Grouping

    struct RemnantGroup: Identifiable {
        let id: String
        let family: String
        let weight: YarnWeight
        let entries: [YarnEntry]
        let totalGrams: Double
        let totalMeters: Double
        let hint: String
    }

    private var remnants: [YarnEntry] {
        store.entries.filter { entry in
            guard entry.isLeftover, entry.unit.family == .weight else { return false }
            if entry.amount >= thresholdGrams { return false }
            if let lot = filterLot, entry.dyeLot?.lowercased() != lot.lowercased() { return false }
            return true
        }
    }

    private var dyeLotOptions: [String] {
        var seen: Set<String> = []
        return store.entries
            .compactMap { entry in
                guard entry.isLeftover, let lot = entry.dyeLot, !lot.isEmpty else { return nil }
                return lot
            }
            .sorted()
            .compactMap { seen.insert($0.lowercased()).inserted ? $0 : nil }
    }

    private var groups: [RemnantGroup] {
        let grouped = Dictionary(grouping: remnants) { "\($0.colorFamily)|\($0.weight.rawValue)" }
        let familyOrder = YarnColorPreset.families
        let weightOrder = YarnWeight.allCases

        return grouped.map { key, entries in
            let sortedEntries = entries.sorted { $0.amount > $1.amount }
            let family = sortedEntries[0].colorFamily
            let weight = sortedEntries[0].weight
            let grams = sortedEntries
                .filter { $0.unit.family == .weight }
                .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
            let meters = sortedEntries
                .filter { $0.unit.family == .length }
                .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
            return RemnantGroup(
                id: key,
                family: family,
                weight: weight,
                entries: sortedEntries,
                totalGrams: grams,
                totalMeters: meters,
                hint: Self.suitabilityHint(totalGrams: grams, totalMeters: meters, weight: weight)
            )
        }
        .sorted { lhs, rhs in
            let lf = familyOrder.firstIndex(of: lhs.family) ?? Int.max
            let rf = familyOrder.firstIndex(of: rhs.family) ?? Int.max
            if lf != rf { return lf < rf }
            let lw = weightOrder.firstIndex(of: lhs.weight) ?? Int.max
            let rw = weightOrder.firstIndex(of: rhs.weight) ?? Int.max
            return lw < rw
        }
    }

    /// Rough suggestion of what a group of remnants could suit, based on the
    /// user-entered amounts. Deliberately vague — real yardage depends on
    /// gauge and the yarn itself.
    static func suitabilityHint(totalGrams: Double, totalMeters: Double, weight: YarnWeight) -> String {
        if totalMeters >= 400 { return "enough for socks" }
        if totalMeters >= 250 { return "good for mittens" }
        if totalMeters >= 150 { return "enough for a hat" }
        if totalMeters >= 80 { return "headband or patch panel" }
        if totalMeters > 0 { return "stripes and patches" }

        let multiplier: Double
        switch weight {
        case .lace: multiplier = 0.5
        case .fingering: multiplier = 0.7
        case .sport: multiplier = 0.8
        case .dk: multiplier = 1.0
        case .worsted: multiplier = 1.2
        case .aran: multiplier = 1.4
        case .bulky: multiplier = 1.8
        case .superBulky: multiplier = 2.4
        case .jumbo: multiplier = 3.0
        case .custom: multiplier = 1.0
        }
        let adjusted = totalGrams / multiplier
        if adjusted >= 280 { return "enough for socks" }
        if adjusted >= 170 { return "good for mittens" }
        if adjusted >= 110 { return "enough for a hat" }
        if adjusted >= 60 { return "headband or patch panel" }
        return "stripes and patches"
    }

    static func formattedWeight(_ grams: Double) -> String {
        grams >= 1000 ? String(format: "%.1f kg", grams / 1000) : "\(Int(grams.rounded())) g"
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let featured = featuredGroup {
                    featuredBanner(featured)
                }
                if groups.isEmpty {
                    emptyShelf
                } else {
                    ForEach(groups) { group in
                        groupSection(group)
                    }
                    hintFootnote
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Remnant Shelf")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                dyeLotMenu
                thresholdMenu
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    private var featuredGroup: RemnantGroup? {
        groups.max { $0.totalGrams < $1.totalGrams }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Remnant Shelf")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryText: String {
        let count = remnants.count
        guard count > 0 else {
            return "Leftovers under \(Int(thresholdGrams)) g land here"
        }
        return "\(count) \(count == 1 ? "remnant" : "remnants") under \(Int(thresholdGrams)) g, grouped by color and weight"
    }

    private var dyeLotMenu: some View {
        Menu {
            Picker("Dye lot", selection: $filterLot) {
                Text("Any dye lot").tag(String?.none)
                ForEach(dyeLotOptions, id: \.self) { lot in
                    Text("Lot \(lot)").tag(String?.some(lot))
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "tag")
                Text(filterLot == nil ? "Dye lot" : "Lot \(filterLot!)")
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(filterLot == nil ? Theme.card : Theme.tealSoft))
            .foregroundStyle(filterLot == nil ? Theme.ink : Theme.teal)
        }
    }

    private var thresholdMenu: some View {
        Menu {
            ForEach(Self.thresholdOptions, id: \.self) { value in
                Button("Under \(Int(value)) g") {
                    thresholdGrams = value
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "line.3.horizontal.decrease")
                Text("Under \(Int(thresholdGrams)) g")
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Theme.card))
            .foregroundStyle(Theme.ink)
        }
    }

    private func featuredBanner(_ group: RemnantGroup) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
            Text("\(group.entries.count) remnants in \(group.family) \(group.weight.rawValue) — \(group.hint)")
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(Theme.terracotta)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.terracottaSoft))
    }

    private func groupSection(_ group: RemnantGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(group.entries.first?.colorPreset?.color ?? Theme.muted)
                    .frame(width: 12, height: 12)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                Text("\(group.family) · \(group.weight.rawValue)")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }

            Text("Together: ~\(Self.formattedWeight(group.totalGrams)) — \(group.hint)")
                .font(.footnote)
                .foregroundStyle(Theme.teal)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                ForEach(group.entries) { entry in
                    NavigationLink {
                        YarnDetailView(entryID: entry.id, store: store)
                    } label: {
                        remnantTile(entry)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button {
                            store.setIsLeftover(entry.id, isLeftover: false)
                        } label: {
                            Label("Promote to full stash entry", systemImage: "arrow.up.bin")
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private func remnantTile(_ entry: YarnEntry) -> some View {
        VStack(spacing: 6) {
            ZStack {
                if let fileName = entry.photoFiles.first {
                    PhotoThumb(store: store, fileName: fileName)
                        .frame(height: 46)
                        .frame(maxWidth: .infinity)
                        .clipped()
                } else {
                    (entry.colorPreset?.color ?? Theme.teal)
                        .frame(height: 46)
                        .frame(maxWidth: .infinity)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text(entry.name.isEmpty ? "Untitled" : entry.name)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)

            if let lot = entry.dyeLot, !lot.isEmpty {
                Text("Lot \(lot)")
                    .font(.caption2)
                    .foregroundStyle(Theme.terracotta)
                    .lineLimit(1)
            }

            Text("≈ \(entry.formattedAmount) \(entry.unit.rawValue)")
                .font(.caption2.weight(.medium))
                .foregroundStyle(Theme.teal)
        }
    }

    private var hintFootnote: some View {
        Text("Suitability hints are rough — what a remnant group really suits depends on your gauge and the yarn itself.")
            .font(.caption2)
            .foregroundStyle(Theme.muted)
    }

    private var emptyShelf: some View {
        VStack(spacing: 14) {
            Image(systemName: "archivebox")
                .font(.system(size: 44))
                .foregroundStyle(Theme.terracotta)
            Text("The shelf is empty")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Leftovers you mark below \(Int(thresholdGrams)) g appear here, grouped so you can spot stripes, colorwork and small projects.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 56)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }
}

#Preview {
    NavigationStack {
        RemnantShelfView(store: StashStore())
    }
}