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

/// One yarn a finished project consumed, recorded when it was finished.
struct ConsumedYarn: Codable, Equatable {
    var entryID: UUID
    var name: String
    var weight: YarnWeight
    var colorName: String
    var amount: Double
    var unit: AmountUnit
    var date: Date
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
    /// When this project was last changed on this device; used by the
    /// optional iCloud sync for last-writer-wins merging. Optional so older
    /// saved projects still decode.
    var editedAt: Date?
    /// Planner inputs (user-entered): own gauge in stitches per 10 cm and planned item.
    var gaugeStitches: Double?
    var plannedItem: PlannedItem?
    /// Planning details: needle or hook size, free-form notes and a pattern link.
    var needleSize: String?
    var notes: String?
    var patternURL: String?
    /// Yarn consumed when the project was finished (nil for projects finished before usage history existed).
    var consumed: [ConsumedYarn]?
    /// Progress as a percentage (0–100) set by the user in the edit sheet; nil means not tracked.
    var progressPercent: Double?
    /// Project photo gallery, stored like yarn photos in the shared photo folder. nil for older projects.
    var photoFiles: [String]?
    /// Striping plan for colorwork: colors in order with stripe counts. nil for older projects.
    var stripes: [StripeStop]?
    /// Optional deadline the user set in the edit sheet; nil means no deadline.
    var deadline: Date?
    /// How many days before the deadline a reminder fires, or nil when no
    /// reminder is armed. Only meaningful together with `deadline`.
    var deadlineReminderDays: Int?
    /// Optional date the project was cast on. Set automatically the first
    /// time yarn is reserved, editable in the edit sheet; nil means unknown.
    var castOnDate: Date?
    /// Gift bookkeeping: whether the project is a gift, plus who it is for
    /// (e.g. "Mum") and the occasion (e.g. "birthday"). The flag is an
    /// optional Bool so projects saved before gifts existed still decode.
    var giftFlag: Bool?
    var giftRecipient: String?
    var giftOccasion: String?
    /// Whether the project is archived (hidden from the Projects list,
    /// WIP dashboard and finished gallery until restored). Optional so
    /// older saved projects still decode.
    var archiveFlag: Bool?
    /// How many reserved yarns kept a remainder that stayed behind as a
    /// leftover when this project was finished. nil for projects finished
    /// before leftovers were tracked.
    var leftoversCreated: Int?
    /// Whether this project came from the onboarding sample stash. Optional
    /// so older saved projects still decode.
    var sampleFlag: Bool?
}

extension Project {
    /// Days from today to the deadline: positive = days left, negative = overdue. nil when no deadline.
    var deadlineDaysRemaining: Int? {
        guard let deadline else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: Date()),
            to: calendar.startOfDay(for: deadline)
        ).day
    }

    /// Countdown text for the deadline; `overdue` marks it for terracotta coloring.
    var deadlineCaption: (text: String, overdue: Bool)? {
        guard let days = deadlineDaysRemaining else { return nil }
        switch days {
        case 2...: return ("\(days) days left", false)
        case 1: return ("1 day left", false)
        case 0: return ("Due today", true)
        default:
            let late = -days
            return late == 1 ? ("1 day overdue", true) : ("\(late) days overdue", true)
        }
    }

    static let deadlineDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }()

    /// "Casted on X days ago" for unfinished projects;
    /// nil when no cast-on date is recorded.
    var castOnAgoCaption: String? {
        guard !isFinished, let castOn = castOnDate else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: castOn),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
        if days <= 0 { return "Casted on today" }
        return days == 1 ? "Casted on 1 day ago" : "Casted on \(days) days ago"
    }

    /// Days between cast on and bind off for a finished project;
    /// nil when either date is missing.
    var benchDays: Int? {
        guard isFinished, let castOn = castOnDate, let finishedDate else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: castOn),
            to: calendar.startOfDay(for: finishedDate)
        ).day
    }

    /// Human duration text for a number of days, e.g. "6 weeks".
    static func durationText(forDays days: Int) -> String {
        let clamped = max(0, days)
        if clamped < 1 { return "less than a day" }
        if clamped < 7 { return clamped == 1 ? "1 day" : "\(clamped) days" }
        if clamped < 30 {
            let weeks = max(1, Int((Double(clamped) / 7).rounded()))
            return weeks == 1 ? "1 week" : "\(weeks) weeks"
        }
        if clamped < 365 {
            let months = max(1, Int((Double(clamped) / 30.44).rounded()))
            return months == 1 ? "1 month" : "\(months) months"
        }
        let years = max(1, Int((Double(clamped) / 365.25).rounded()))
        return years == 1 ? "1 year" : "\(years) years"
    }

    /// How long a finished project was on the needles,
    /// e.g. "On the needles for 6 weeks"; nil when no
    /// cast-on date is recorded.
    var benchTimeCaption: String? {
        guard isFinished, let castOn = castOnDate, let finishedDate else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: castOn),
            to: calendar.startOfDay(for: finishedDate)
        ).day ?? 0
        return "On the needles for \(Self.durationText(forDays: days))"
    }

    /// Whether this project is a gift; backed by the decode-safe optional flag.
    var isGift: Bool {
        get { giftFlag ?? false }
        set { giftFlag = newValue }
    }

    /// Whether this project is sample data; backed by the decode-safe optional flag.
    var isSample: Bool {
        get { sampleFlag ?? false }
        set { sampleFlag = newValue }
    }

    /// Whether this project is archived; backed by the decode-safe optional flag.
    var isArchived: Bool {
        get { archiveFlag ?? false }
        set { archiveFlag = newValue }
    }

    /// "Mum — birthday" style caption for a gift project; falls back
    /// to whichever part is set, or just "Gift".
    var giftCaption: String? {
        guard isGift else { return nil }
        let recipient = (giftRecipient ?? "").trimmingCharacters(in: .whitespaces)
        let occasion = (giftOccasion ?? "").trimmingCharacters(in: .whitespaces)
        if recipient.isEmpty && occasion.isEmpty { return "Gift" }
        if recipient.isEmpty { return "Gift — \(occasion)" }
        if occasion.isEmpty { return "For \(recipient)" }
        return "\(recipient) — \(occasion)"
    }
}

// MARK: - Striping plan

/// One color band group in a project's striping plan: a stash entry worked for a number of stripes.
struct StripeStop: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    /// The stash entry (or leftover) this color comes from.
    var entryID: UUID
    /// How many stripes this color is worked for.
    var stripeCount: Int = 1
    /// Amount of yarn per stripe, in the entry's own unit.
    var amountPerStripe: Double = 0
}

// MARK: - Planned items & yardage estimation

enum PlannedItem: String, Codable, CaseIterable, Identifiable {
    case socks = "Socks"
    case hat = "Hat"
    case mittens = "Mittens"
    case scarf = "Scarf"
    case shawl = "Shawl"
    case sweater = "Sweater"
    case blanket = "Blanket"

    var id: String { rawValue }

    /// Typical yarn requirement for an average-sized piece, in meters (DK as baseline).
    var baseMeters: Double {
        switch self {
        case .socks: return 350
        case .hat: return 180
        case .mittens: return 200
        case .scarf: return 450
        case .shawl: return 800
        case .sweater: return 1200
        case .blanket: return 2000
        }
    }
}

extension YarnWeight {
    /// Typical meters per 100 g for this weight class (standard yarn averages).
    var metersPer100g: Double {
        switch self {
        case .lace: return 800
        case .fingering: return 400
        case .sport: return 330
        case .dk: return 250
        case .worsted: return 180
        case .aran: return 150
        case .bulky: return 110
        case .superBulky: return 70
        case .jumbo: return 40
        case .custom: return 250
        }
    }

    /// Typical stitch gauge (stitches per 10 cm) for this weight class.
    var typicalGauge: Double {
        switch self {
        case .lace: return 36
        case .fingering: return 30
        case .sport: return 26
        case .dk: return 22
        case .worsted: return 20
        case .aran: return 18
        case .bulky: return 14
        case .superBulky: return 11
        case .jumbo: return 8
        case .custom: return 20
        }
    }

    /// Relative yarn-consumption factor for this weight class (DK ≈ 1).
    var sizeFactor: Double {
        switch self {
        case .lace: return 0.6
        case .fingering: return 0.7
        case .sport: return 0.85
        case .dk: return 1.0
        case .worsted: return 1.2
        case .aran: return 1.4
        case .bulky: return 1.8
        case .superBulky: return 2.4
        case .jumbo: return 3.2
        case .custom: return 1.0
        }
    }
}

// MARK: - Yarn entry

struct YarnEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""
    var weight: YarnWeight = .worsted
    var customWeight: String = ""
    var fiber: String = ""
    var dyeLot: String?
    /// Optional brand or dyer (e.g. "Brooklyn Tweed"); shown as a caption on
    /// the yarn detail, as a stash filter and in the Top brands insights card.
    /// Optional so older stash files (without this key) still decode.
    var brand: String?
    var colorName: String = YarnColorPreset.all[0].name
    var amount: Double = 0
    var unit: AmountUnit = .grams
    var photoFiles: [String] = []
    var notes: String = ""
    var isLeftover: Bool = false
    var dateAdded: Date = Date()
    /// When this entry was last changed on this device; used by the
    /// optional iCloud sync for last-writer-wins merging. Optional so older
    /// stash files (without this key) still decode.
    var editedAt: Date?
    /// Low-yarn reminder threshold as a percentage of a full skein.
    /// nil means "use the app-wide default from Settings".
    var lowThresholdPct: Double?
    /// Optional collection this entry belongs to (e.g. "Sock yarn").
    /// An entry belongs to at most one collection; nil means uncategorized.
    var collectionName: String?
    /// Optional storage location (e.g. "Box 2 — closet shelf").
    var location: String?
    /// Optional care instructions (e.g. "Hand wash, dry flat"); printed on yarn tags.
    var careInstructions: String?
    /// Optional price paid for this entry, in the chosen currency symbol;
    /// nil means no price was recorded.
    var pricePaid: Double?
    /// The currency symbol shown with the price (e.g. "$").
    var currencySymbol: String?
    /// Reminder bookkeeping for the current low episode. Optional so older
    /// stash files (without these keys) still decode.
    var lowReminderFired: Bool?
    var lowReminderDismissed: Bool?
    /// Whether this skein is a favorite. Optional so older stash files
    /// (without this key) still decode.
    var favoriteFlag: Bool?
    /// Whether this entry came from the onboarding sample stash. Optional
    /// so older stash files (without this key) still decode.
    var sampleFlag: Bool?

    /// Whether this skein is a favorite; backed by the decode-safe optional flag.
    var isFavorite: Bool {
        get { favoriteFlag ?? false }
        set { favoriteFlag = newValue }
    }

    /// Whether this entry is sample data; backed by the decode-safe optional flag.
    var isSample: Bool {
        get { sampleFlag ?? false }
        set { sampleFlag = newValue }
    }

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

    /// A fresh full-skein amount for this yarn's weight, expressed in the
    /// entry's own unit: a standard 100 g skein for weight units, or the
    /// typical meters for the weight class for length units.
    var freshSkeinAmount: Double {
        unit.family == .weight
            ? unit.convert(100, to: unit)
            : unit.convert(weight.metersPer100g, to: unit)
    }

    /// Price text, e.g. "$18.50"; nil when no price is recorded.
    var formattedPrice: String? {
        guard let pricePaid else { return nil }
        return (currencySymbol ?? "$") + String(format: "%.2f", pricePaid)
    }

    /// What this entry is worth now: the price paid scaled by how many
    /// full-skein equivalents the entered amount holds. nil when no price
    /// is recorded.
    var stashValue: Double? {
        guard let pricePaid else { return nil }
        let skein = freshSkeinAmount
        guard skein > 0 else { return pricePaid }
        return pricePaid * max(0, amount / skein)
    }

    /// Approximate meters an amount in the given unit represents for this
    /// yarn weight. Length units convert directly; weight units go through
    /// the weight class's typical meters per 100 g.
    func meters(of amount: Double, in unit: AmountUnit) -> Double {
        if unit.family == .length {
            return amount * unit.factorToBase
        }
        let grams = amount * unit.factorToBase
        return grams / weight.metersPer100g * 100
    }
}
// MARK: - Wishlist

/// A yarn the user wants to buy. Lives outside the stash until it is moved in.
struct WishlistItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""
    var weight: YarnWeight = .worsted
    var customWeight: String = ""
    var fiber: String = ""
    var colorName: String = YarnColorPreset.all[0].name
    var shopURL: String = ""
    var targetAmount: Double?
    var targetUnit: AmountUnit = .grams
    /// Optional expected price for this item, in the chosen currency symbol;
    /// nil means no price is recorded. Optional so older wishlist files
    /// (without this key) still decode.
    var expectedPrice: Double?
    /// The currency symbol shown with the expected price (e.g. "$").
    var currencySymbol: String?
    var dateAdded: Date = Date()
    /// When this wishlist item was last changed on this device; used by the
    /// optional iCloud sync for last-writer-wins merging.
    var editedAt: Date?

    var displayWeight: String {
        weight == .custom
            ? (customWeight.isEmpty ? "Custom" : customWeight)
            : weight.rawValue
    }

    var colorPreset: YarnColorPreset? {
        YarnColorPreset.preset(named: colorName)
    }

    /// Price text, e.g. "$18.50"; nil when no price is recorded.
    var formattedPrice: String? {
        guard let expectedPrice else { return nil }
        return (currencySymbol ?? "$") + String(format: "%.2f", expectedPrice)
    }
}

// MARK: - Tools

/// A knitting needle or crochet hook in the user's needle case.
struct ToolItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case straight = "Straight"
        case circular = "Circular"
        case dpn = "DPN"
        case hook = "Hook"

        var id: String { rawValue }
    }

    var id: UUID = UUID()
    /// Size as the user entered it: "3.5 mm", "US 7" or a custom label.
    var sizeLabel: String = ""
    var kind: Kind = .straight
    var material: String = ""
    var lengthCm: Double?
    var isInUse: Bool = false
    var dateAdded: Date = Date()
    /// When this tool was last changed on this device; used by the
    /// optional iCloud sync for last-writer-wins merging.
    var editedAt: Date?

    /// The caption under the size, e.g. "Circular · 80 cm · Birch".
    var detailLine: String {
        var parts: [String] = [kind.rawValue]
        if let length = lengthCm, length > 0 {
            parts.append(YarnEntry.formatAmount(length) + " cm")
        }
        if !material.isEmpty { parts.append(material) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Destash

/// Why yarn left the stash without being knit.
enum DestashReason: String, Codable, CaseIterable, Identifiable {
    case gifted = "Gifted"
    case sold = "Sold"
    case traded = "Traded"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .gifted: return "gift"
        case .sold: return "banknote"
        case .traded: return "arrow.left.arrow.right"
        }
    }
}

/// Yarn that left the stash without being knit. Recorded when the user
/// destashes an entry (or part of it), with its date, so the stash-down
/// story in Insights includes yarn that left without being knit.
struct DestashRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var entryID: UUID
    var entryName: String
    var colorName: String
    var weight: YarnWeight
    var reason: DestashReason
    /// Optional free-text destination note, e.g. "to Priya".
    var note: String?
    /// How much left, in the entry's own unit.
    var amount: Double
    var unit: AmountUnit
    var date: Date = Date()
}

extension DestashRecord {
    /// Grams that left: weight units convert directly, length units go
    /// through the yarn weight's typical meters per 100 g.
    var grams: Double {
        if unit.family == .weight {
            return amount * unit.factorToBase
        }
        let meters = amount * unit.factorToBase
        return meters / weight.metersPer100g * 100
    }
}

// MARK: - Pattern queue

/// A pattern the user plans to knit or crochet next, waiting in the queue.
struct QueueItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""
    /// Optional link to the pattern (Ravelry, a blog, a PDF page...).
    var patternURL: String?
    /// Optional notes — needles, gauge, planned tweaks.
    var notes: String?
    /// Optional stash entry the user plans to reserve against the project later.
    var entryID: UUID?
    var dateAdded: Date = Date()
}