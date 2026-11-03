//
//  YardagePlanner.swift
//  Untitled3
//

import SwiftUI

// MARK: - Estimate engine

struct YardageEstimate {
    enum Verdict {
        case enough
        case close
        case short
    }

    let verdict: Verdict
    let requiredMeters: Double
    let reservedMeters: Double
    let surplusHint: String?
    let shortfallMeters: Double
    let usesWeightConversion: Bool
}

enum YardagePlanner {
    /// Produces a rough suitability estimate from user-entered data only:
    /// the planner's gauge and item type, the yarn amounts reserved for the
    /// project, and standard yarn-weight averages for gram/ounce conversions.
    static func estimate(for project: Project, entries: [YarnEntry]) -> YardageEstimate? {
        guard let gauge = project.gaugeStitches, gauge > 0,
              let item = project.plannedItem else { return nil }

        var reserved = 0.0
        var factorWeighted = 0.0
        var factorTotal = 0.0
        var dominantMetersByWeight: [YarnWeight: Double] = [:]
        var usesWeightConversion = false

        for reservation in project.reservations {
            guard let entry = entries.first(where: { $0.id == reservation.entryID }) else { continue }
            let meters: Double
            if reservation.unit.family == .length {
                meters = reservation.amount * reservation.unit.factorToBase
            } else {
                meters = reservation.amount * reservation.unit.factorToBase * entry.weight.metersPer100g / 100
                usesWeightConversion = true
            }
            reserved += meters
            factorWeighted += meters * entry.weight.sizeFactor
            factorTotal += meters
            dominantMetersByWeight[entry.weight, default: 0] += meters
        }

        // Scale the item baseline by the yarn's thickness (weighted across
        // the reserved yarn) and by how the user's own gauge compares to
        // the typical gauge for that yarn weight.
        let dominantWeight = dominantMetersByWeight.max { $0.value < $1.value }?.key ?? .dk
        let avgSizeFactor = factorTotal > 0 ? factorWeighted / factorTotal : dominantWeight.sizeFactor
        let gaugeFactor = min(1.8, max(0.6, gauge / dominantWeight.typicalGauge))
        let required = item.baseMeters * avgSizeFactor * gaugeFactor

        let ratio = required > 0 ? reserved / required : 0
        var surplusHint: String?
        var shortfall = 0.0
        var verdict: YardageEstimate.Verdict

        if ratio >= 1.0 {
            verdict = .enough
            let surplus = reserved - required
            if surplus >= 350 {
                surplusHint = "About \(format(surplus)) m spare — enough for another pair of socks."
            } else if surplus >= 200 {
                surplusHint = "About \(format(surplus)) m spare — enough for mittens."
            } else if surplus >= 150 {
                surplusHint = "About \(format(surplus)) m spare — enough for a hat."
            } else if surplus >= 30 {
                surplusHint = "About \(format(surplus)) m spare — enough for small accents like stripes."
            }
        } else {
            shortfall = required - reserved
            verdict = ratio >= 0.85 ? .close : .short
        }

        return YardageEstimate(
            verdict: verdict,
            requiredMeters: required,
            reservedMeters: reserved,
            surplusHint: surplusHint,
            shortfallMeters: shortfall,
            usesWeightConversion: usesWeightConversion
        )
    }

    static func format(_ meters: Double) -> String {
        meters >= 1000
            ? String(format: "%.1f", meters / 1000) + " km"
            : String(format: "%.0f", meters) + " m"
    }

    /// Warns when reservations for a project mix different dye lots of the
    /// same yarn name — results (color, gauge, yardage) may differ between lots.
    static func mixedLotWarning(for project: Project, entries: [YarnEntry]) -> String? {
        var lotsByName: [String: Set<String>] = [:]

        for reservation in project.reservations {
            guard let entry = entries.first(where: { $0.id == reservation.entryID }),
                  let lot = entry.dyeLot?.trimmingCharacters(in: .whitespaces), !lot.isEmpty else { continue }
            let name = entry.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            lotsByName[name, default: []].insert(lot)
        }

        let mixed = lotsByName
            .filter { $0.value.count > 1 }
            .keys.sorted()
        guard !mixed.isEmpty else { return nil }

        let details = mixed
            .map { name in "\(name) (lots \(lotsByName[name]!.sorted().joined(separator: ", ")))" }
            .joined(separator: ", ")
        return "You've reserved mixed dye lots of \(details). Results may differ between lots — check gauge and color before casting on."
    }
}

// MARK: - Planner section

struct YardagePlannerSection: View {
    @ObservedObject var store: StashStore
    let project: Project

    @State private var gaugeText = ""
    @State private var loadedGauge = false

    private var gaugeValue: Double? {
        let trimmed = gaugeText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
    }

    private var currentEstimate: YardageEstimate? {
        var copy = project
        copy.gaugeStitches = gaugeValue
        return YardagePlanner.estimate(for: copy, entries: store.entries)
    }

    private var itemBinding: Binding<PlannedItem?> {
        Binding(
            get: { project.plannedItem },
            set: { newValue in
                var copy = project
                copy.plannedItem = newValue
                store.updateProject(copy)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Yardage planner")
                .font(.headline)
                .foregroundStyle(Theme.ink)

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "ruler")
                        .foregroundStyle(Theme.muted)
                    TextField("Sts per 10 cm", text: $gaugeText)
                        .keyboardType(.decimalPad)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.tealSoft))

                Menu {
                    Picker("Planned item", selection: itemBinding) {
                        Text("No item selected").tag(PlannedItem?.none)
                        ForEach(PlannedItem.allCases) { item in
                            Text(item.rawValue).tag(PlannedItem?.some(item))
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(project.plannedItem?.rawValue ?? "Planned item")
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
                }
            }

            if let estimate = currentEstimate, let item = project.plannedItem {
                verdictCard(estimate, item: item)
            } else {
                Text("Enter your own gauge and what you're planning, and Skeinkeeper will estimate whether the yarn reserved for this project will do.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let warning = YardagePlanner.mixedLotWarning(for: project, entries: store.entries) {
                    Label {
                        Text(warning)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.terracotta)
                }

                Label {
                    Text("A rough estimate only — it depends entirely on the data you enter, your gauge and standard yarn averages. Not a guarantee.")
                } icon: {
                    Image(systemName: "info.circle")
                }
                .font(.caption2)
                .foregroundStyle(Theme.muted)

                if currentEstimate?.usesWeightConversion == true {
                    Label {
                        Text("Gram and ounce reservations are converted with a typical meters-per-100 g for their yarn weight.")
                    } icon: {
                        Image(systemName: "arrow.triangle.swap")
                    }
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
        .onAppear {
            guard !loadedGauge else { return }
            if let gauge = project.gaugeStitches {
                gaugeText = YarnEntry.formatAmount(gauge)
            }
            loadedGauge = true
        }
        .onChange(of: gaugeText) { _, newValue in
            saveGauge(newValue)
        }
    }

    private func verdictCard(_ estimate: YardageEstimate, item: PlannedItem) -> some View {
        let style: (icon: String, title: String, color: Color, background: Color)
        switch estimate.verdict {
        case .enough:
            style = ("checkmark.circle.fill", "Likely enough", Theme.teal, Theme.tealSoft)
        case .close:
            style = ("exclamationmark.triangle.fill", "Might be short", Theme.terracotta, Theme.terracottaSoft)
        case .short:
            style = ("exclamationmark.octagon.fill", "Likely short", Theme.terracotta, Theme.terracottaSoft)
        }

        let gaugeText = project.gaugeStitches.map { YarnEntry.formatAmount($0) } ?? gaugeText

        return VStack(alignment: .leading, spacing: 6) {
            Label(style.title, systemImage: style.icon)
                .font(.headline)
                .foregroundStyle(style.color)

            Text("Estimated need for a \(item.rawValue.lowercased()) at \(gaugeText) sts/10 cm: ≈ \(YardagePlanner.format(estimate.requiredMeters))")
                .font(.subheadline)
                .foregroundStyle(Theme.ink)

            Text("Reserved for this project: ≈ \(YardagePlanner.format(estimate.reservedMeters))")
                .font(.subheadline)
                .foregroundStyle(Theme.ink)

            if let hint = estimate.surplusHint {
                Text(hint)
                    .font(.subheadline)
                    .foregroundStyle(Theme.teal)
            }

            if estimate.verdict != .enough {
                Text("You may need about \(YardagePlanner.format(estimate.shortfallMeters)) more — reserve another skein or a remnant.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.terracotta)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(style.background))
    }

    private func saveGauge(_ text: String) {
        guard loadedGauge else { return }
        var copy = project
        copy.gaugeStitches = gaugeValue
        store.updateProject(copy)
    }
}