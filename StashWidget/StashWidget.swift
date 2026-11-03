//
//  StashWidget.swift
//  StashWidget
//

import WidgetKit
import SwiftUI

// MARK: - Shared summary (read from the App Group container)

/// Mirrors the summary file the app writes into the shared App Group
/// container after every stash change.
struct StashSummary: Codable {
    var entryCount: Int = 0
    var grams: Double = 0
    var meters: Double = 0
    var swatches: [String] = []
    var updatedAt: Date = Date()
}

private func loadSummary() -> StashSummary {
    guard let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: "group.com.organizationName.Untitled3.shared"
    ) else { return StashSummary() }
    let url = container.appendingPathComponent("stash-summary.json")
    guard let data = try? Data(contentsOf: url) else { return StashSummary() }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return (try? decoder.decode(StashSummary.self, from: data)) ?? StashSummary()
}

// MARK: - Theme (matches the app)

private enum WidgetTheme {
    static let cream = Color(red: 0.96, green: 0.94, blue: 0.90)
    static let teal = Color(red: 0.07, green: 0.34, blue: 0.35)
    static let ink = Color(red: 0.16, green: 0.17, blue: 0.16)
    static let muted = Color(red: 0.46, green: 0.45, blue: 0.43)
    static let terracotta = Color(red: 0.78, green: 0.40, blue: 0.29)

    static func color(fromHex hex: String) -> Color? {
        var value = hex
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt64(value, radix: 16) else { return nil }
        return Color(
            red: Double((number >> 16) & 0xFF) / 255,
            green: Double((number >> 8) & 0xFF) / 255,
            blue: Double(number & 0xFF) / 255
        )
    }
}

private let stashDeepLink = URL(string: "skeinkeeper://stash")!

// MARK: - Timeline

struct StashWidgetEntry: TimelineEntry {
    let date: Date
    let summary: StashSummary
}

struct StashWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> StashWidgetEntry {
        StashWidgetEntry(date: Date(), summary: Self.sampleSummary)
    }

    func getSnapshot(in context: Context, completion: @escaping (StashWidgetEntry) -> Void) {
        completion(
            StashWidgetEntry(
                date: Date(),
                summary: context.isPreview ? Self.sampleSummary : loadSummary()
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StashWidgetEntry>) -> Void) {
        let entry = StashWidgetEntry(date: Date(), summary: loadSummary())
        // Safety net refresh; the app also asks for a reload whenever the
        // stash changes, so the widget stays current.
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
            ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private static var sampleSummary: StashSummary {
        var summary = StashSummary()
        summary.entryCount = 12
        summary.grams = 3480
        summary.meters = 1250
        summary.swatches = ["#2E7C7B", "#C26B4A", "#9DBA94"]
        return summary
    }
}

// MARK: - View

struct StashWidgetEntryView: View {
    var entry: StashWidgetProvider.Entry

    private var summary: StashSummary { entry.summary }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "tortoise.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WidgetTheme.terracotta)
                Text("Skeinkeeper")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetTheme.teal)
                Spacer(minLength: 0)
            }

            Text("\(summary.entryCount) \(summary.entryCount == 1 ? "entry" : "entries")")
                .font(.system(.title3, design: .serif).weight(.bold))
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            VStack(alignment: .leading, spacing: 2) {
                if summary.grams > 0 {
                    Text(String(format: "%.1f kg", summary.grams / 1000))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WidgetTheme.teal)
                }
                if summary.meters > 0 {
                    Text(String(format: "≈ %.0f m", summary.meters))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WidgetTheme.teal)
                }
                if summary.grams <= 0 && summary.meters <= 0 {
                    Text(summary.entryCount == 0 ? "Nothing in the stash yet" : "No amounts recorded")
                        .font(.caption)
                        .foregroundStyle(WidgetTheme.muted)
                }
            }

            Spacer(minLength: 0)

            if summary.swatches.isEmpty {
                Text(summary.entryCount == 0 ? "Add yarn to see it here" : "Latest colors")
                    .font(.caption2)
                    .foregroundStyle(WidgetTheme.muted)
            } else {
                HStack(spacing: 7) {
                    ForEach(summary.swatches, id: \.self) { hex in
                        Circle()
                            .fill(WidgetTheme.color(fromHex: hex) ?? WidgetTheme.muted)
                            .frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(WidgetTheme.cream)
        .widgetURL(stashDeepLink)
    }
}

// MARK: - Configuration

struct StashWidgetWidget: Widget {
    let kind: String = "com.organizationName.Untitled3.stashwidget.widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StashWidgetProvider()) { entry in
            StashWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Stash at a glance")
        .description("Your yarn count, combined kilograms and approximate meters, with the latest color swatches. Tap to open the Stash tab.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct StashWidgetBundle: WidgetBundle {
    var body: some Widget {
        StashWidgetWidget()
    }
}