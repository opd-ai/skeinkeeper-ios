//
//  CSVImportView.swift
//  Untitled3
//
//  Import an existing stash from a spreadsheet or a Ravelry CSV export:
//  pick a file, preview the rows, map the columns, import.
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: - CSV parsing

/// A parsed CSV file: the header row plus aligned data rows.
struct CSVParsedFile {
    let header: [String]
    let rows: [[String]]
}

enum CSVParser {
    /// Parses CSV text into a header and data rows, handling quoted fields
    /// with embedded commas, escaped quotes and newlines. Fully empty
    /// records (blank lines) are dropped.
    static func parse(_ raw: String) -> CSVParsedFile? {
        var text = raw
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let chars = Array(text)

        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var inQuotes = false
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 2
                    } else {
                        inQuotes = false
                        i += 1
                    }
                } else {
                    field.append(ch)
                    i += 1
                }
            } else {
                switch ch {
                case "\"":
                    inQuotes = true
                    i += 1
                case ",":
                    record.append(field)
                    field = ""
                    i += 1
                case "\r":
                    i += 1
                case "\n":
                    record.append(field)
                    field = ""
                    if record.contains(where: { !$0.isEmpty }) {
                        records.append(record)
                    }
                    record = []
                    i += 1
                default:
                    field.append(ch)
                    i += 1
                }
            }
        }
        record.append(field)
        if record.contains(where: { !$0.isEmpty }) {
            records.append(record)
        }

        guard let header = records.first,
              header.contains(where: { !$0.isEmpty }) else { return nil }
        return CSVParsedFile(header: header, rows: Array(records.dropFirst()))
    }

    /// Lowercased alphanumeric form of a header or value, for fuzzy matching.
    static func normalized(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

// MARK: - Fields & mapping

/// The entry fields a CSV column can feed.
enum ImportField: String, CaseIterable, Identifiable {
    case name = "Name"
    case weight = "Weight"
    case fiber = "Fiber"
    case color = "Color"
    case amount = "Amount"
    case unit = "Unit"
    case price = "Price paid"

    var id: String { rawValue }

    /// Header names recognized during auto-mapping (normalized).
    var aliases: [String] {
        switch self {
        case .name: return ["name", "yarnname", "yarn", "title", "brand"]
        case .weight: return ["weight", "yarnweight", "weightclass"]
        case .fiber: return ["fiber", "fibre", "material", "content", "fibercontent", "fibrecontent"]
        case .color: return ["color", "colour", "colorway", "colourway", "colorname", "colourname"]
        case .amount: return ["amount", "quantity", "qty", "amountleft", "remaining", "amountremaining", "howmuch"]
        case .unit: return ["unit", "units"]
        case .price: return ["price", "pricepaid", "cost", "paid"]
        }
    }
}

enum CSVColumnMapper {
    /// Guesses which column feeds which field, in field priority order so
    /// two fields never claim the same column. Unrecognized headers stay
    /// unmapped for the user to assign.
    static func autoMap(header: [String]) -> [ImportField: Int] {
        let normalizedColumns = header.map(CSVParser.normalized)
        var mapping: [ImportField: Int] = [:]
        var used = Set<Int>()
        for field in ImportField.allCases {
            guard let index = normalizedColumns.enumerated().first(where: { offset, column in
                !used.contains(offset) && field.aliases.contains(column)
            })?.offset else { continue }
            mapping[field] = index
            used.insert(index)
        }
        return mapping
    }
}

// MARK: - Value parsing

enum CSVValueParsers {
    /// The first number found in a value, ignoring letters and symbols
    /// ("100 g", "$18.50", "1,000" all work).
    static func number(in raw: String) -> Double? {
        let cleaned = raw.filter { $0.isNumber || $0 == "." }
        guard !cleaned.isEmpty, let value = Double(cleaned) else { return nil }
        return value
    }

    static func unit(in raw: String) -> AmountUnit? {
        switch CSVParser.normalized(raw) {
        case "g", "gram", "grams": return .grams
        case "oz", "ounce", "ounces": return .ounces
        case "m", "meter", "meters", "metre", "metres": return .meters
        case "yd", "yard", "yards": return .yards
        default: return nil
        }
    }

    static func weight(in raw: String) -> YarnWeight {
        let value = CSVParser.normalized(raw)
        guard !value.isEmpty else { return .worsted }
        if value.contains("superbulky") || value.contains("superchunky") { return .superBulky }
        if value.contains("jumbo") { return .jumbo }
        if value.contains("bulky") || value.contains("chunky") || value.contains("12ply") { return .bulky }
        if value.contains("aran") || value.contains("10ply") || value.contains("heavyworsted") { return .aran }
        if value.contains("dk") || value.contains("doubleknit") || value.contains("8ply") || value.contains("lightworsted") { return .dk }
        if value.contains("sport") || value.contains("5ply") { return .sport }
        if value.contains("fingering") || value.contains("4ply") || value.contains("sock") { return .fingering }
        if value.contains("lace") || value.contains("2ply") || value.contains("1ply") { return .lace }
        return .worsted
    }

    /// The matching color preset's name, or nil when the value doesn't
    /// match one of the app's color presets.
    static func colorName(in raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        return YarnColorPreset.all
            .first { $0.name.lowercased() == value.lowercased() }?
            .name
    }

    /// A price and its currency symbol when one leads the value
    /// ("$18.50" → (18.5, "$")).
    static func price(in raw: String) -> (value: Double, symbol: String?)? {
        guard let value = number(in: raw) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var symbol: String?
        if let first = trimmed.first, !first.isNumber, first != "." {
            symbol = String(first)
        }
        return (value, symbol)
    }
}

// MARK: - Draft rows

/// One CSV data row turned into either a draft entry or a skip reason.
struct CSVRowDraft: Identifiable {
    let rowNumber: Int
    let entry: YarnEntry?
    let skipReason: String?

    var id: Int { rowNumber }
}

enum CSVDraftBuilder {
    /// Turns every data row into a draft, using the current column mapping.
    /// Rows without a yarn name are skipped with a reason; unmapped amount
    /// and unit fall back to a full skein in grams.
    static func makeDrafts(from parsed: CSVParsedFile, mapping: [ImportField: Int]) -> [CSVRowDraft] {
        parsed.rows.enumerated().map { offset, row in
            let rowNumber = offset + 2 // 1-based; the header is row 1
            func value(_ field: ImportField) -> String {
                guard let column = mapping[field], row.indices.contains(column) else { return "" }
                return row[column].trimmingCharacters(in: .whitespacesAndNewlines)
            }

            let name = value(.name)
            guard !name.isEmpty else {
                return CSVRowDraft(rowNumber: rowNumber, entry: nil, skipReason: "No yarn name")
            }

            var entry = YarnEntry()
            entry.name = name
            entry.weight = CSVValueParsers.weight(in: value(.weight))
            entry.fiber = value(.fiber)
            entry.colorName = CSVValueParsers.colorName(in: value(.color)) ?? YarnColorPreset.all[0].name
            entry.unit = CSVValueParsers.unit(in: value(.unit)) ?? .grams
            entry.amount = CSVValueParsers.number(in: value(.amount)) ?? entry.freshSkeinAmount
            if let price = CSVValueParsers.price(in: value(.price)) {
                entry.pricePaid = price.value
                entry.currencySymbol = price.symbol
            }
            return CSVRowDraft(rowNumber: rowNumber, entry: entry, skipReason: nil)
        }
    }
}

// MARK: - Import flow

struct CSVImportFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    var onComplete: ((String) -> Void)?

    private enum Stage { case pick, mapping, done }

    @State private var stage: Stage = .pick
    @State private var showFilePicker = false
    @State private var parsedFile: CSVParsedFile?
    @State private var mapping: [ImportField: Int] = [:]
    @State private var errorMessage: String?
    @State private var summary: StashStore.CSVImportSummary?

    private var drafts: [CSVRowDraft] {
        guard let parsedFile else { return [] }
        return CSVDraftBuilder.makeDrafts(from: parsedFile, mapping: mapping)
    }

    private var readyCount: Int {
        drafts.filter { $0.entry != nil }.count
    }

    var body: some View {
        NavigationStack {
            Group {
                switch stage {
                case .pick: pickStage
                case .mapping: mappingStage
                case .done: doneStage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.cream.ignoresSafeArea())
            .navigationTitle("Import stash")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if stage != .done {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        }
        .tint(Theme.teal)
        .preferredColorScheme(.light)
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleFile(result)
        }
    }

    // MARK: Stages

    private var pickStage: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "tablecells")
                .font(.system(size: 40))
                .foregroundStyle(Theme.teal)
            Text("Import your stash")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Bring yarn in from a spreadsheet or a Ravelry CSV export — map the columns once and Skeinkeeper does the rest.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button {
                errorMessage = nil
                showFilePicker = true
            } label: {
                Label("Choose CSV file", systemImage: "square.and.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Theme.teal))
                    .foregroundStyle(.white)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Theme.terracotta)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            Text("Your file stays on your device — nothing is uploaded.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
            Spacer()
        }
    }

    private var mappingStage: some View {
        VStack(spacing: 0) {
            ScrollView {
                if let parsedFile {
                    VStack(alignment: .leading, spacing: 16) {
                        previewCard(parsedFile)
                        mappingCard(parsedFile)
                    }
                    .padding(16)
                }
            }
            footer
        }
    }

    private var doneStage: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.teal)
                    .padding(.top, 24)
                Text(summary?.imported == 1 ? "Imported 1 entry" : "Imported \(summary?.imported ?? 0) entries")
                    .font(.system(.title3, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
                if let summary {
                    if summary.merged > 0 {
                        Text("Merged \(summary.merged) duplicate \(summary.merged == 1 ? "row" : "rows") into matching yarns.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    if !summary.skipped.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Skipped rows")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                            ForEach(summary.skipped, id: \.row) { skip in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "exclamationmark.triangle")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.terracotta)
                                    Text("Row \(skip.row): \(skip.reason)")
                                        .font(.caption)
                                        .foregroundStyle(Theme.muted)
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
                    }
                }
                Button {
                    finishFlow()
                } label: {
                    Text("Done")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Theme.teal))
                        .foregroundStyle(.white)
                }
                .padding(.top, 8)
            }
            .padding(16)
        }
    }

    // MARK: Mapping pieces

    private func previewCard(_ file: CSVParsedFile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Preview", systemImage: "eye")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
            ForEach(drafts.prefix(4)) { draft in
                HStack(spacing: 10) {
                    Circle()
                        .fill(draft.entry?.colorPreset?.color ?? Theme.muted)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.entry?.name ?? "—")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        if let entry = draft.entry {
                            Text("\(entry.displayWeight) · ≈ \(entry.formattedAmount) \(entry.unit.rawValue)")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        } else if let reason = draft.skipReason {
                            Text(reason)
                                .font(.caption)
                                .foregroundStyle(Theme.terracotta)
                        }
                    }
                    Spacer(minLength: 0)
                    if draft.entry != nil {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.teal)
                    }
                }
            }
            if file.rows.count > 4 {
                Text("+ \(file.rows.count - 4) more rows")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
    }

    private func mappingCard(_ file: CSVParsedFile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Map columns", systemImage: "arrow.left.arrow.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
            ForEach(ImportField.allCases) { field in
                HStack {
                    Text(field.rawValue)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 8)
                    Menu {
                        Button("Not mapped") { mapping[field] = nil }
                        ForEach(file.header.indices, id: \.self) { index in
                            Button("Column \(index + 1): \(file.header[index])") {
                                mapping[field] = index
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(columnTitle(for: field, in: file))
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.caption2)
                        }
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(mapping[field] != nil ? Theme.tealSoft : Theme.cream))
                        .foregroundStyle(chipColor(for: field))
                    }
                }
            }
            if mapping[.name] == nil {
                Text("Pick a column for the yarn name to import.")
                    .font(.caption)
                    .foregroundStyle(Theme.terracotta)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
    }

    private func columnTitle(for field: ImportField, in file: CSVParsedFile) -> String {
        guard let column = mapping[field], file.header.indices.contains(column) else {
            return "Not mapped"
        }
        return file.header[column]
    }

    private func chipColor(for field: ImportField) -> Color {
        if mapping[field] != nil { return Theme.teal }
        return field == .name ? Theme.terracotta : Theme.muted
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Text("\(readyCount) of \(drafts.count) rows ready to import")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            Button {
                summary = store.importCSV(drafts)
                stage = .done
            } label: {
                Text(readyCount == 1 ? "Import 1 skein" : "Import \(readyCount) skeins")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(readyCount == 0 ? Theme.teal.opacity(0.3) : Theme.teal))
                    .foregroundStyle(.white)
            }
            .disabled(readyCount == 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Theme.cream)
    }

    // MARK: Actions

    private func handleFile(_ result: Result<[URL], Error>) {
        guard let url = try? result.get().first else { return }
        let gainedAccess = url.startAccessingSecurityScopedResource()
        defer {
            if gainedAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let text = readText(from: url),
              let file = CSVParser.parse(text),
              !file.rows.isEmpty else {
            errorMessage = "That file doesn't look like a CSV with a header row and at least one entry."
            return
        }
        parsedFile = file
        mapping = CSVColumnMapper.autoMap(header: file.header)
        errorMessage = nil
        stage = .mapping
    }

    private func readText(from url: URL) -> String? {
        if let text = try? String(contentsOf: url, encoding: .utf8) { return text }
        return try? String(contentsOf: url, encoding: .isoLatin1)
    }

    private func finishFlow() {
        if let summary {
            let message = summary.merged > 0
                ? "Imported \(summary.imported) entries and merged \(summary.merged) duplicates from CSV."
                : "Imported \(summary.imported) entries from CSV."
            onComplete?(message)
        }
        dismiss()
    }
}

#Preview {
    CSVImportFlowView(store: StashStore())
}