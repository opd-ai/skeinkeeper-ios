//
//  SubstitutionHints.swift
//  Untitled3
//
//  Substitution hints: for any stash entry, surface other stash entries
//  of the same yarn weight whose fiber families complement it and whose
//  available meters come close.
//

import Foundation

// MARK: - Fiber families

/// A broad fiber family, classified from the entry's free-text fiber field.
enum FiberFamily: String {
    case animal = "Animal fiber"
    case plant = "Plant fiber"
    case synthetic = "Synthetic"
    case silk = "Silk"
    case unknown = "Fiber not set"

    static func of(_ fiber: String) -> FiberFamily {
        let lower = fiber.lowercased()
        if lower.contains("silk") { return .silk }
        let animalKeywords = ["wool", "merino", "alpaca", "cashmere", "mohair", "angora", "lambswool", "camel", "yak", "qiviut", "llama"]
        let plantKeywords = ["cotton", "linen", "flax", "hemp", "bamboo", "jute", "ramie", "tencel", "lyocell", "modal", "viscose", "rayon", "soy"]
        let syntheticKeywords = ["acrylic", "nylon", "polyamide", "polyester", "elastane", "spandex", "lycra", "microfiber", "polypropylene"]
        if animalKeywords.contains(where: lower.contains) { return .animal }
        if plantKeywords.contains(where: lower.contains) { return .plant }
        if syntheticKeywords.contains(where: lower.contains) { return .synthetic }
        return .unknown
    }
}

// MARK: - Hints

/// One suggested substitute entry, with the meters it can offer.
struct SubstitutionHint: Identifiable {
    let entry: YarnEntry
    let availableMeters: Double
    let reason: String

    var id: UUID { entry.id }
}

@MainActor
enum SubstitutionHints {
    /// The entry's available (unreserved) amount converted to meters,
    /// using the yarn weight's typical meters per 100 g for weight units.
    static func availableMeters(of entry: YarnEntry, in store: StashStore) -> Double {
        let available = store.availableAmount(for: entry)
        guard available > 0.001 else { return 0 }
        if entry.unit.family == .length {
            return available * entry.unit.factorToBase
        }
        return available * entry.unit.factorToBase * entry.weight.metersPer100g / 100
    }

    /// Same-weight entries whose fiber family complements the entry's and
    /// whose available meters come close to its own (within about ±35%).
    /// Best fiber matches first, then the smallest meter gap.
    static func substitutes(for entry: YarnEntry, in store: StashStore, limit: Int = 4) -> [SubstitutionHint] {
        let base = availableMeters(of: entry, in: store)
        guard base > 0 else { return [] }
        let ownFamily = FiberFamily.of(entry.fiber)

        var scored: [(hint: SubstitutionHint, score: Int, gap: Double)] = []
        for other in store.entries
        where other.id != entry.id && other.weight == entry.weight {
            let meters = availableMeters(of: other, in: store)
            guard meters > 0, meters >= base * 0.65, meters <= base * 1.35 else { continue }
            let family = FiberFamily.of(other.fiber)
            let score: Int
            let reason: String
            if ownFamily != .unknown, family == ownFamily {
                score = 2
                reason = "Same \(ownFamily.rawValue.lowercased())"
            } else if ownFamily != .unknown, family != .unknown {
                score = 1
                reason = "Complementary fiber"
            } else {
                score = 0
                reason = "Same weight"
            }
            scored.append((SubstitutionHint(entry: other, availableMeters: meters, reason: reason), score, abs(meters - base)))
        }

        return scored
            .sorted {
                if $0.score != $1.score { return $0.score > $1.score }
                if $0.gap != $1.gap { return $0.gap < $1.gap }
                return $0.hint.entry.name < $1.hint.entry.name
            }
            .prefix(limit)
            .map(\.hint)
    }

    /// One or two stash entries that would suit a queued pattern's planned
    /// yarn: same yarn weight, complementary fiber family, at least one
    /// fresh-skein equivalent of the yarn left, and closest in color family.
    /// Best fiber matches first, then color, then the largest amount left.
    static func matches(forPlannedYarn entry: YarnEntry, in store: StashStore, limit: Int = 2) -> [SubstitutionHint] {
        let minimum = entry.freshSkeinAmount / max(entry.weight.metersPer100g, 1) * 100
        let ownFamily = FiberFamily.of(entry.fiber)
        let ownColor = entry.colorPreset?.family

        var scored: [(hint: SubstitutionHint, score: Int, colorMatch: Bool)] = []
        for other in store.entries
        where other.id != entry.id && other.weight == entry.weight {
            let meters = availableMeters(of: other, in: store)
            guard meters >= minimum else { continue }
            let family = FiberFamily.of(other.fiber)
            let score: Int
            let reason: String
            if ownFamily != .unknown, family == ownFamily {
                score = 2
                reason = "Same \(ownFamily.rawValue.lowercased())"
            } else if ownFamily != .unknown, family != .unknown {
                score = 1
                reason = "Complementary fiber"
            } else {
                score = 0
                reason = "Same weight"
            }
            let colorMatch = ownColor != nil && other.colorPreset?.family == ownColor
            scored.append((SubstitutionHint(entry: other, availableMeters: meters, reason: reason), score, colorMatch))
        }

        return scored
            .sorted {
                if $0.score != $1.score { return $0.score > $1.score }
                if $0.colorMatch != $1.colorMatch { return $0.colorMatch }
                return $0.hint.availableMeters > $1.hint.availableMeters
            }
            .prefix(limit)
            .map(\.hint)
    }
}