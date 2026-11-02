//
//  Models.swift
//  Untitled3
//

import SwiftUI

// MARK: - Theme

enum Theme {
    static let cream = Color(red: 0.96, green: 0.94, blue: 0.90)
    static let card = Color(red: 1.0, green: 0.99, blue: 0.97)
    static let teal = Color(red: 0.07, green: 0.34, blue: 0.35)
    static let tealSoft = Color(red: 0.07, green: 0.34, blue: 0.35).opacity(0.10)
    static let terracotta = Color(red: 0.78, green: 0.40, blue: 0.29)
    static let terracottaSoft = Color(red: 0.78, green: 0.40, blue: 0.29).opacity(0.12)
    static let ink = Color(red: 0.16, green: 0.17, blue: 0.16)
    static let muted = Color(red: 0.46, green: 0.45, blue: 0.43)
}

// MARK: - Yarn weight

enum YarnWeight: String, Codable, CaseIterable, Identifiable {
    case lace = "Lace"
    case fingering = "Fingering"
    case sport = "Sport"
    case dk = "DK"
    case worsted = "Worsted"
    case aran = "Aran"
    case bulky = "Bulky"
    case superBulky = "Super Bulky"
    case jumbo = "Jumbo"
    case custom = "Custom"

    var id: String { rawValue }
}

// MARK: - Amount units

enum AmountFamily {
    case weight
    case length
}

enum AmountUnit: String, Codable, CaseIterable, Identifiable {
    case grams = "g"
    case ounces = "oz"
    case meters = "m"
    case yards = "yd"

    var id: String { rawValue }

    var family: AmountFamily {
        (self == .grams || self == .ounces) ? .weight : .length
    }

    var factorToBase: Double {
        switch self {
        case .grams: return 1
        case .ounces: return 28.3495
        case .meters: return 1
        case .yards: return 0.9144
        }
    }

    /// Converts an amount of this unit into another unit of the same family.
    func convert(_ value: Double, to other: AmountUnit) -> Double {
        guard family == other.family else { return value }
        return value * factorToBase / other.factorToBase
    }
}

// MARK: - Color presets

struct YarnColorPreset: Identifiable, Equatable {
    let name: String
    let hex: String
    let family: String

    var id: String { name }

    var color: Color {
        Self.color(fromHex: hex) ?? .gray
    }

    static let all: [YarnColorPreset] = [
        .init(name: "Cream", hex: "#F1E3CB", family: "Neutrals"),
        .init(name: "Sand", hex: "#D9C3A3", family: "Neutrals"),
        .init(name: "Teal", hex: "#2E7C7B", family: "Blues & Teals"),
        .init(name: "Sky", hex: "#8FBBD9", family: "Blues & Teals"),
        .init(name: "Navy", hex: "#27354F", family: "Blues & Teals"),
        .init(name: "Sage", hex: "#9DBA94", family: "Greens"),
        .init(name: "Forest", hex: "#3D5A3E", family: "Greens"),
        .init(name: "Terracotta", hex: "#C26B4A", family: "Reds & Pinks"),
        .init(name: "Rose", hex: "#D88A9C", family: "Reds & Pinks"),
        .init(name: "Berry", hex: "#7E3B54", family: "Reds & Pinks"),
        .init(name: "Mustard", hex: "#D9A93F", family: "Yellows & Oranges"),
        .init(name: "Rust", hex: "#A0522D", family: "Browns"),
        .init(name: "Lilac", hex: "#A99BD1", family: "Purples"),
        .init(name: "Plum", hex: "#5B3A63", family: "Purples"),
        .init(name: "Charcoal", hex: "#3A3A3C", family: "Blacks & Greys"),
        .init(name: "Silver", hex: "#B9BCBE", family: "Blacks & Greys")
    ]

    static var families: [String] {
        var seen: Set<String> = []
        return all.compactMap { seen.insert($0.family).inserted ? $0.family : nil }
    }

    static func preset(named name: String) -> YarnColorPreset? {
        all.first { $0.name == name }
    }

    static func color(fromHex hex: String) -> Color? {
        var value = hex
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6,
              let number = UInt64(value, radix: 16) else { return nil }
        let r = Double((number >> 16) & 0xFF) / 255
        let g = Double((number >> 8) & 0xFF) / 255
        let b = Double(number & 0xFF) / 255
        return Color(red: r, green: g, blue: b)
    }
}

// MARK: - Projects & reservations

enum Craft: String, Codable, CaseIterable, Identifiable {
    case knit = "Knit"
    case crochet = "Crochet"

    var id: String { rawValue }
}

/// A quantity of one stash entry held for a project.
struct Reservation: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var entryID: UUID
    var amount: Double
    var unit: AmountUnit
}

struct Project: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""
    var craft: Craft = .knit
    var targetAmount: Double?
    var targetUnit: AmountUnit = .meters
    var isFinished: Bool = false
    var finishedDate: Date?
    var reservations: [Reservation] = []
    var dateCreated: Date = Date()
}

// MARK: - Yarn entry

struct YarnEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""
    var weight: YarnWeight = .worsted
    var customWeight: String = ""
    var fiber: String = ""
    var colorName: String = YarnColorPreset.all[0].name
    var amount: Double = 0
    var unit: AmountUnit = .grams
    var photoFiles: [String] = []
    var notes: String = ""
    var isLeftover: Bool = false
    var dateAdded: Date = Date()

    var displayWeight: String {
        weight == .custom
            ? (customWeight.isEmpty ? "Custom" : customWeight)
            : weight.rawValue
    }

    var colorPreset: YarnColorPreset? {
        YarnColorPreset.preset(named: colorName)
    }

    var colorFamily: String {
        colorPreset?.family ?? "Other"
    }

    var formattedAmount: String {
        Self.formatAmount(amount)
    }

    static func formatAmount(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.05 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }
}