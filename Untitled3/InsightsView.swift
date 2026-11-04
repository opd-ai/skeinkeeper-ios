//
//  InsightsView.swift
//  Untitled3
//

import SwiftUI

// MARK: - Insights dashboard

struct InsightsView: View {
    @ObservedObject var store: StashStore

    private var entries: [YarnEntry] { store.entries }

    // MARK: Stats

    private var totalGrams: Double {
        entries
            .filter { $0.unit.family == .weight }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
    }

    private var totalMeters: Double {
        entries
            .filter { $0.unit.family == .length }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
    }

    private var subtitleText: String {
        var parts: [String] = []
        parts.append("\(entries.count) \(entries.count == 1 ? "entry" : "entries")")
        if totalGrams > 0 { parts.append(String(format: "%.1f kg", totalGrams / 1000)) }
        if totalMeters > 0 { parts.append(String(format: "≈ %.0f m", totalMeters)) }
        return parts.joined(separator: " · ")
    }

    private var weightStats: [(label: String, count: Int)] {
        Dictionary(grouping: entries) { $0.displayWeight }
            .map { (label: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count || ($0.count == $1.count && $0.label < $1.label) }
    }

    private var familyStats: [(family: String, count: Int)] {
        var seen: Set<String> = []
        let order = YarnColorPreset.families.enumerated().compactMap { seen.insert($1).inserted ? $1 : nil }
        return Dictionary(grouping: entries) { $0.colorFamily }
            .map { (family: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count || ($0.count == $1.count && order.firstIndex(of: $0.family) ?? 99 < order.firstIndex(of: $1.family) ?? 99) }
    }

    private func familyColor(_ family: String) -> Color {
        YarnColorPreset.all.first { $0.family == family }?.color ?? Theme.muted
    }

    private var topFibers: [(fiber: String, count: Int)] {
        var counts: [String: Int] = [:]
        var display: [String: String] = [:]
        for entry in entries where !entry.fiber.isEmpty {
            let key = entry.fiber.lowercased()
            counts[key, default: 0] += 1
            if display[key] == nil { display[key] = entry.fiber }
        }

        var rows: [(fiber: String, count: Int)] = []
        for (key, count) in counts {
            let name = display[key] ?? key
            rows.append((fiber: name, count: count))
        }

        let sorted = rows.sorted { left, right in
            if left.count != right.count { return left.count > right.count }
            return left.fiber < right.fiber
        }
        return Array(sorted.prefix(5))
    }

    private var collectionStats: [(name: String, count: Int, grams: Double)] {
        var buckets: [String: (count: Int, grams: Double)] = [:]
        for entry in entries {
            guard let name = entry.collectionName, !name.isEmpty else { continue }
            buckets[name, default: (0, 0)].count += 1
            buckets[name, default: (0, 0)].grams += Self.grams(of: entry)
        }
        return buckets
            .map { (name: $0.key, count: $0.value.count, grams: $0.value.grams) }
            .sorted { $0.count > $1.count || ($0.count == $1.count && $0.name < $1.name) }
    }

    private var brandStats: [(name: String, count: Int, grams: Double)] {
        var buckets: [String: (count: Int, grams: Double)] = [:]
        var display: [String: String] = [:]
        for entry in entries {
            guard let brand = entry.brand, !brand.isEmpty else { continue }
            let key = brand.lowercased()
            buckets[key, default: (0, 0)].count += 1
            buckets[key, default: (0, 0)].grams += Self.grams(of: entry)
            if display[key] == nil { display[key] = brand }
        }
        return buckets
            .map { (name: display[$0.key] ?? $0.key, count: $0.value.count, grams: $0.value.grams) }
            .sorted { $0.count > $1.count || ($0.count == $1.count && $0.name < $1.name) }
    }

    /// Combined grams for one entry: weight units convert directly, length
    /// units use the yarn weight's typical meters per 100 g.
    private static func grams(of entry: YarnEntry) -> Double {
        if entry.unit.family == .weight {
            return entry.amount * entry.unit.factorToBase
        }
        let meters = entry.amount * entry.unit.factorToBase
        return meters / entry.weight.metersPer100g * 100
    }

    private var leftoverCount: Int {
        entries.filter(\.isLeftover).count
    }

    /// The five entries that have sat in the stash the longest.
    private var oldestEntries: [YarnEntry] {
        Array(entries.sorted { $0.dateAdded < $1.dateAdded }.prefix(5))
    }

    private static func daysInStash(_ date: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
    }

    private var skeinCount: Int {
        entries.count - leftoverCount
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                yearCard

                if !finishedProjects.isEmpty {
                    historyCard
                    yearsCard
                    benchCard
                }

                momentumCard

                if !store.destashes.isEmpty {
                    stashOutsCard
                }

                if entries.isEmpty {
                    emptyState
                } else {
                    weightCard
                    goalCard
                    stashValueCard
                    colorCard
                    if !collectionStats.isEmpty {
                        collectionCard
                    }
                    if !brandStats.isEmpty {
                        brandCard
                    }
                    fiberCard
                    oldestCard
                    shapeCard
                }

                footnote
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationBarBackButtonHidden(false)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Insights")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(subtitleText)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    private func cardTitle(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.headline)
            .foregroundStyle(Theme.ink)
    }

    private var weightCard: some View {
        card {
            cardTitle("By yarn weight", icon: "scale.3d")
            ForEach(weightStats, id: \.label) { stat in
                barRow(
                    label: stat.label,
                    value: stat.count,
                    fraction: maxFraction(count: stat.count, max: weightStats.map(\.count).max() ?? 1),
                    color: Theme.teal
                )
            }
        }
    }

    private var colorCard: some View {
        card {
            cardTitle("By color family", icon: "paintpalette")
            ForEach(familyStats, id: \.family) { stat in
                familyRow(family: stat.family, count: stat.count)
            }
        }
    }

    private var collectionCard: some View {
        card {
            cardTitle("By collection", icon: "folder")
            ForEach(collectionStats, id: \.name) { stat in
                HStack(spacing: 10) {
                    Image(systemName: "folder")
                        .font(.caption)
                        .foregroundStyle(Theme.teal)
                    Text(stat.name)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("\(stat.count) · \(gramText(stat.grams))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }
            Text("Collection grams include entries entered in meters or yards, converted with typical yarn averages.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private var brandCard: some View {
        card {
            cardTitle("Top brands", icon: "seal")
            ForEach(brandStats, id: \.name) { stat in
                HStack(spacing: 10) {
                    Image(systemName: "seal")
                        .font(.caption)
                        .foregroundStyle(Theme.teal)
                    Text(stat.name)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("\(stat.count) · \(gramText(stat.grams))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }
            Text("Brand grams include entries entered in meters or yards, converted with typical yarn averages.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: Stash-down goal

    private var goalGrams: Double {
        store.stashDownGoalKg * 1000
    }

    private var goalFraction: Double {
        guard goalGrams > 0 else { return 0 }
        return min(1, store.totalStashGrams / goalGrams)
    }

    private var goalPercentText: String {
        guard goalGrams > 0 else { return "" }
        let pct = store.totalStashGrams / goalGrams * 100
        return "\(Int(pct.rounded()))%"
    }

    private var goalRemainingText: String {
        let remaining = store.totalStashGrams - goalGrams
        if remaining <= 0.5 {
            return "You're at or under your goal — keep stitching!"
        }
        return "\(gramText(remaining)) remain to use up"
    }

    private var goalValueText: String {
        store.stashDownGoalKg <= 0
            ? "Not set"
            : String(format: "%.1f kg", store.stashDownGoalKg)
    }

    private var goalCard: some View {
        card {
            cardTitle("Stash-down goal", icon: "target")

            if store.stashDownGoalKg > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.tealSoft)
                        Capsule()
                            .fill(Theme.teal)
                            .frame(width: max(8, geo.size.width * goalFraction))
                    }
                }
                .frame(height: 14)
                .animation(.snappy, value: goalFraction)

                HStack {
                    Text("\(gramText(store.totalStashGrams)) in stash")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    Text(goalPercentText)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.teal)
                }

                Text(goalRemainingText)
                    .font(.caption)
                    .foregroundStyle(Theme.terracotta)
            } else {
                Text("Set a target total weight, then use your projects to whittle the stash down to it.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            HStack {
                Text("Goal")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Stepper(value: $store.stashDownGoalKg, in: 0...50, step: 0.5) {
                    Text(goalValueText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(store.stashDownGoalKg > 0 ? Theme.teal : Theme.muted)
                }
            }

            Text("All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: Stash value

    /// Value totals per currency symbol: each priced entry counts its price
    /// scaled by how many full-skein equivalents it currently holds.
    private var stashValueBuckets: [(symbol: String, total: Double)] {
        var buckets: [String: Double] = [:]
        for entry in entries {
            guard let value = entry.stashValue else { continue }
            buckets[entry.currencySymbol ?? "$", default: 0] += value
        }
        return buckets
            .map { (symbol: $0.key, total: $0.value) }
            .sorted { $0.total > $1.total }
    }

    private var pricedEntryCount: Int {
        entries.filter { $0.pricePaid != nil }.count
    }

    private var stashValueCard: some View {
        let buckets = stashValueBuckets
        return card {
            cardTitle("Stash value", icon: "banknote")

            if buckets.isEmpty {
                Text("Add a price paid to your entries to see what your stash is worth.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            } else if buckets.count == 1, let only = buckets.first {
                Text(Self.moneyText(only.total, symbol: only.symbol))
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.teal)
                Text(valueBasisText)
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            } else {
                ForEach(buckets, id: \.symbol) { bucket in
                    HStack {
                        Text(bucket.symbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 0)
                        Text(Self.moneyText(bucket.total, symbol: bucket.symbol))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.teal)
                    }
                }
                Text(valueBasisText)
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            Text("All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private var valueBasisText: String {
        let priced = pricedEntryCount
        let unit = entries.count == 1 ? "entry" : "entries"
        return "From the price paid for each entry, scaled by how much remains compared with a fresh full skein. \(priced) of \(entries.count) \(unit) priced."
    }

    private static func moneyText(_ value: Double, symbol: String) -> String {
        symbol + String(format: "%.2f", value)
    }

    private var fiberCard: some View {
        card {
            cardTitle("Top fibers", icon: "leaf")
            ForEach(topFibers, id: \.fiber) { stat in
                HStack {
                    Text(stat.fiber)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("\(stat.count)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
                if stat.fiber != topFibers.last?.fiber {
                    Divider()
                }
            }
        }
    }

    private var oldestCard: some View {
        card {
            cardTitle("Oldest skeins", icon: "calendar")
            ForEach(oldestEntries) { entry in
                HStack(spacing: 10) {
                    Circle()
                        .fill(entry.colorPreset?.color ?? Theme.muted)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.name.isEmpty ? "Unnamed yarn" : entry.name)
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text("Added \(Self.dateText(entry.dateAdded))")
                            .font(.caption2)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    Text(Self.daysInStash(entry.dateAdded) <= 0
                         ? "New"
                         : "\(Self.daysInStash(entry.dateAdded)) days")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.terracotta)
                }
            }
            Text("The skeins that have waited the longest — perfect candidates for stash diving.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private var shapeCard: some View {
        card {
            cardTitle("Stash shape", icon: "scissors")
            GeometryReader { geo in
                let fraction = entries.isEmpty ? 0 : Double(leftoverCount) / Double(entries.count)
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.tealSoft)
                    HStack(spacing: 2) {
                        if skeinCount > 0 {
                            Capsule()
                                .fill(Theme.teal)
                                .frame(width: max(10, geo.size.width * (1 - fraction) - (leftoverCount > 0 ? 1 : 0)))
                        }
                        if leftoverCount > 0 {
                            Capsule()
                                .fill(Theme.terracotta)
                                .frame(width: max(10, geo.size.width * fraction - (skeinCount > 0 ? 1 : 0)))
                        }
                    }
                }
            }
            .frame(height: 14)

            HStack {
                legendDot(color: Theme.teal, text: "\(skeinCount) \(skeinCount == 1 ? "skein" : "skeins")")
                Spacer()
                legendDot(color: Theme.terracotta, text: "\(leftoverCount) \(leftoverCount == 1 ? "leftover" : "leftovers")")
            }
        }
    }

    private var footnote: some View {
        Label("All figures are user-entered estimates.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(Theme.muted)
    }

    // MARK: Year in stitches

    private var yearCard: some View {
        NavigationLink {
            YearInStitchesView(store: store)
        } label: {
            card {
                HStack(spacing: 10) {
                    Label("Year in stitches", systemImage: "book")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                }
                Text("Your annual wrap-up: yarn used, favorite weights and colors, and the leftovers you made.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Usage history

    private var finishedProjects: [Project] { store.finishedProjects }

    private var lifetimeUsedText: String {
        gramText(store.lifetimeUsedGrams)
    }

    private var historyCard: some View {
        card {
            cardTitle("Usage history", icon: "clock.arrow.circlepath")

            HStack {
                Label("Yarn used so far", systemImage: "scale.3d")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(lifetimeUsedText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.teal)
            }

            Divider()

            ForEach(finishedProjects) { project in
                historyRow(project)
                if project.id != finishedProjects.last?.id {
                    Divider()
                }
            }
        }
    }

    // MARK: Stash-down momentum

    /// Whether any finished project recorded the yarn it consumed.
    private var hasConsumedRecords: Bool {
        finishedProjects.contains { !($0.consumed ?? []).isEmpty }
    }

    /// Grams of yarn consumed in the rolling 30-day window that ends
    /// `daysAgo` days before today (0 = the last 30 days, 30 = the
    /// 30 days before that).
    private func gramsUsed(daysAgo: Int) -> Double {
        let calendar = Calendar.current
        let now = Date()
        guard let end = calendar.date(byAdding: .day, value: -daysAgo, to: now),
              let start = calendar.date(byAdding: .day, value: -30, to: end) else { return 0 }
        var total = 0.0
        for project in finishedProjects {
            for item in project.consumed ?? [] where item.date > start && item.date <= end {
                total += StashStore.grams(of: item)
            }
        }
        return total
    }

    private var last30Grams: Double { gramsUsed(daysAgo: 0) }

    private var previous30Grams: Double { gramsUsed(daysAgo: 30) }

    /// One line calling out the difference between the two windows.
    private var momentumDifferenceText: String {
        let difference = last30Grams - previous30Grams
        if last30Grams < 1 && previous30Grams < 1 {
            return "No yarn recorded in the last two months."
        }
        if abs(difference) < 1 {
            return "You used about the same as the month before."
        }
        let grams = gramText(Double(abs(difference).rounded()))
        return difference > 0
            ? "You used \(grams) more than last month."
            : "You used \(grams) less than last month."
    }

    private var momentumCard: some View {
        card {
            cardTitle("Stash-down momentum", icon: "chart.line.downtrend.xyaxis")

            if hasConsumedRecords {
                momentumBars
                Text(momentumDifferenceText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.ink)

                Divider()

                streakCounter
            } else {
                Text("Finish a project and record its yarn to see how fast your stash is shrinking.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            Text("All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: Used-yarn streak

    /// Yarn used per calendar week across the last 12 weeks, oldest first.
    private var weeklyUsage: [Bool] {
        let calendar = Calendar.current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        var weeks: [Bool] = []
        for offset in stride(from: -11, through: 0, by: 1) {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: offset, to: thisWeek),
                  let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) else {
                weeks.append(false)
                continue
            }
            var used = false
            outer: for project in finishedProjects {
                for item in project.consumed ?? [] where item.date >= weekStart && item.date < weekEnd {
                    used = true
                    break outer
                }
            }
            weeks.append(used)
        }
        return weeks
    }

    /// Consecutive weeks with yarn used. The current week is still in
    /// progress, so an empty current week doesn't break a running streak.
    private var usedWeekStreak: Int {
        let weeks = weeklyUsage
        var streak = 0
        var index = weeks.count - 1
        if let last = weeks.last, !last { index -= 1 }
        while index >= 0, weeks[index] {
            streak += 1
            index -= 1
        }
        return streak
    }

    /// The small habit loop under the momentum card: a row of week dots —
    /// one per week, filled when yarn was used — with the streak count.
    private var streakCounter: some View {
        let weeks = weeklyUsage
        let streak = usedWeekStreak
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "flame")
                    .font(.subheadline)
                    .foregroundStyle(Theme.terracotta)
                Text(streak == 0
                     ? "No streak yet"
                     : streak == 1 ? "1-week streak" : "\(streak)-week streak")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text("Last \(weeks.count) weeks")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            HStack(spacing: 6) {
                ForEach(weeks.indices, id: \.self) { index in
                    Circle()
                        .fill(weeks[index] ? Theme.teal : Theme.tealSoft)
                        .frame(width: index == weeks.count - 1 ? 12 : 10,
                               height: index == weeks.count - 1 ? 12 : 10)
                }
            }

            Text("A dot fills for every week you used yarn — consecutive weeks make a streak.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private var momentumBars: some View {
        let last = last30Grams
        let previous = previous30Grams
        let maxGrams = max(last, previous)
        return HStack(alignment: .bottom, spacing: 8) {
            momentumBar(
                label: "Last 30 days",
                grams: last,
                fraction: maxGrams > 0 ? last / maxGrams : 0,
                color: Theme.teal
            )
            momentumBar(
                label: "Previous 30 days",
                grams: previous,
                fraction: maxGrams > 0 ? previous / maxGrams : 0,
                color: Theme.tealSoft
            )
        }
        .frame(height: 120, alignment: .bottom)
    }

    private func momentumBar(label: String, grams: Double, fraction: Double, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(gramText(grams))
                .font(.caption2)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            RoundedRectangle(cornerRadius: 5)
                .fill(color)
                .frame(height: max(4, 88 * fraction))
                .frame(maxWidth: .infinity)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Stash outs

    /// Destashes newest first.
    private var destashRecords: [DestashRecord] {
        store.destashes.sorted { $0.date > $1.date }
    }

    private var destashTotalGrams: Double {
        store.destashes.reduce(0.0) { $0 + $1.grams }
    }

    private var stashOutsCard: some View {
        card {
            cardTitle("Stash outs", icon: "shippingbox.and.arrow.backward")

            ForEach(destashRecords) { record in
                HStack(spacing: 10) {
                    Image(systemName: record.reason.icon)
                        .font(.subheadline)
                        .foregroundStyle(Theme.terracotta)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(record.entryName.isEmpty ? "Untitled yarn" : record.entryName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(outCaption(record))
                            .font(.caption2)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Text(gramText(record.grams))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
                if record.id != destashRecords.last?.id {
                    Divider()
                }
            }

            Divider()

            HStack {
                Text("Total yarn out")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(gramText(destashTotalGrams))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.teal)
            }

            Text("Yarn that left the stash without being knit, alongside what your projects used. All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private func outCaption(_ record: DestashRecord) -> String {
        var text = "\(record.reason.rawValue) · \(Self.dateText(record.date))"
        if let note = record.note?.trimmingCharacters(in: .whitespaces), !note.isEmpty {
            text += " · \(note)"
        }
        return text
    }

    // MARK: Across the years

    /// Grams of yarn used per year, grouped from the finished projects'
    /// consumed records.
    private var yearGrams: [(year: Int, grams: Double)] {
        let calendar = Calendar.current
        var buckets: [Int: Double] = [:]
        for project in finishedProjects {
            let year = calendar.component(.year, from: project.finishedDate ?? project.dateCreated)
            let grams = (project.consumed ?? []).reduce(0.0) { $0 + StashStore.grams(of: $1) }
            buckets[year, default: 0] += grams
        }
        return buckets.keys.sorted().map { (year: $0, grams: buckets[$0] ?? 0) }
    }

    /// The year with the most yarn used; the earliest wins on ties.
    private var bestYear: (year: Int, grams: Double)? {
        var best: (year: Int, grams: Double)? = nil
        for stat in yearGrams where stat.grams > 0 {
            if best == nil || stat.grams > best!.grams {
                best = stat
            }
        }
        return best
    }

    private var yearsCard: some View {
        card {
            cardTitle("Across the years", icon: "chart.bar")
            yearBars
            if let best = bestYear {
                Label("Best year: \(best.year) · \(gramText(best.grams)) used", systemImage: "star")
                    .font(.caption)
                    .foregroundStyle(Theme.ink)
            } else {
                Text("Finish projects with recorded yarn to see which year used the most.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
            Text("All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private var yearBars: some View {
        let stats = yearGrams
        let currentYear = Calendar.current.component(.year, from: Date())
        let maxGrams = stats.map(\.grams).max() ?? 0
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(stats, id: \.year) { stat in
                VStack(spacing: 4) {
                    Text(gramText(stat.grams))
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(stat.year == currentYear ? Theme.teal : Theme.tealSoft)
                        .frame(height: max(4, 108 * (maxGrams > 0 ? stat.grams / maxGrams : 0)))
                        .frame(maxWidth: .infinity)
                    Text(String(stat.year))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(stat.year == currentYear ? Theme.teal : Theme.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 158, alignment: .bottom)
    }

    // MARK: Bench time

    /// Finished projects with both a cast-on and a bind-off date.
    private var benchProjects: [(name: String, days: Int)] {
        finishedProjects.compactMap { project in
            guard let days = project.benchDays else { return nil }
            return (name: project.name.isEmpty ? "Untitled project" : project.name, days: days)
        }
    }

    /// Mean bench time across the dated finished projects, in days.
    private var averageBenchDays: Int? {
        let stats = benchProjects
        guard !stats.isEmpty else { return nil }
        let total = stats.reduce(0) { $0 + max(0, $1.days) }
        return Int((Double(total) / Double(stats.count)).rounded())
    }

    private var fastestBench: (name: String, days: Int)? {
        benchProjects.min { max(0, $0.days) < max(0, $1.days) }
    }

    private var longestBench: (name: String, days: Int)? {
        benchProjects.max { max(0, $0.days) < max(0, $1.days) }
    }

    private var benchCard: some View {
        card {
            cardTitle("Bench time", icon: "hourglass")

            if let average = averageBenchDays {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Project.durationText(forDays: average))
                        .font(.system(.title2, design: .serif).weight(.bold))
                        .foregroundStyle(Theme.teal)
                    Text("average across \(benchProjects.count) finished \(benchProjects.count == 1 ? "project" : "projects")")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }

                Divider()

                if let fastest = fastestBench {
                    benchRow(icon: "hare", label: "Fastest", name: fastest.name, days: fastest.days)
                }
                if let longest = longestBench {
                    benchRow(icon: "tortoise", label: "Longest", name: longest.name, days: longest.days)
                }
            } else {
                Text("Record cast-on dates on finished projects to see how long they took.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            Text("All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private func benchRow(icon: String, label: String, name: String, days: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(Theme.terracotta)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(Project.durationText(forDays: days))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
        }
    }

    private func historyRow(_ project: Project) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(Self.dateText(project.finishedDate))
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }

            if let lines = consumedLines(project.consumed ?? []), !lines.isEmpty {
                ForEach(lines, id: \.name) { line in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(line.color)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                        Text(line.name)
                            .font(.caption)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(line.quantityText)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.teal)
                    }
                }
            } else {
                Text("No yarn recorded for this project.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private struct ConsumedLine {
        let name: String
        let color: Color
        let quantityText: String
    }

    /// Combines the consumed records of one project into one line per yarn,
    /// with the total amount converted to grams.
    private func consumedLines(_ consumed: [ConsumedYarn]) -> [ConsumedLine]? {
        guard !consumed.isEmpty else { return nil }
        var order: [UUID] = []
        var names: [UUID: String] = [:]
        var colors: [UUID: Color] = [:]
        var grams: [UUID: Double] = [:]

        for item in consumed {
            if names[item.entryID] == nil {
                order.append(item.entryID)
                names[item.entryID] = item.name
                colors[item.entryID] = YarnColorPreset.preset(named: item.colorName)?.color ?? Theme.muted
            }
            grams[item.entryID, default: 0] += StashStore.grams(of: item)
        }

        return order.map { id in
            ConsumedLine(
                name: names[id] ?? "Unknown yarn",
                color: colors[id] ?? Theme.muted,
                quantityText: gramText(grams[id] ?? 0)
            )
        }
    }

    private func gramText(_ grams: Double) -> String {
        grams >= 1000
            ? String(format: "%.2f kg", grams / 1000)
            : String(format: "%.0f g", grams)
    }

    private static func dateText(_ date: Date?) -> String {
        guard let date else { return "" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.pie")
                .font(.system(size: 40))
                .foregroundStyle(Theme.terracotta)
            Text("Nothing to analyze yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Add yarn to your stash and insights will appear here.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 16)
    }

    // MARK: Pieces

    private func maxFraction(count: Int, max: Int) -> Double {
        guard max > 0 else { return 0 }
        return Double(count) / Double(max)
    }

    private func barRow(label: String, value: Int, fraction: Double, color: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .frame(width: 92, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.tealSoft)
                    Capsule()
                        .fill(color)
                        .frame(width: max(6, geo.size.width * fraction))
                }
            }
            .frame(height: 10)

            Text("\(value)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
                .frame(width: 26, alignment: .trailing)
        }
    }

    private func familyRow(family: String, count: Int) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(familyColor(family))
                .frame(width: 12, height: 12)
                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            Text(family)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Text("\(count)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.muted)
        }
    }
}

#Preview {
    NavigationStack {
        InsightsView(store: StashStore())
    }
}