//
//  YearInStitchesView.swift
//  Untitled3
//

import SwiftUI

// MARK: - Year in stitches (annual wrap-up)

/// An annual wrap-up of finished projects: pick a year with a stepper and
/// see the yarn used, the most-knit weight class, the dominant color family
/// and the leftovers created. Reads existing finished-project data only.
struct YearInStitchesView: View {
    @ObservedObject var store: StashStore
    @State private var selectedYear: Int
    @State private var shareURL: URL?
    @State private var showShareSheet = false

    init(store: StashStore) {
        self.store = store
        _selectedYear = State(initialValue: Calendar.current.component(.year, from: Date()))
    }

    // MARK: Stats

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    /// The oldest year any finished project belongs to (today when none do).
    private var minYear: Int {
        let years = store.finishedProjects.map { Self.year(of: $0) }
        return min(years.min() ?? currentYear, currentYear)
    }

    private var maxYear: Int { currentYear }

    private var yearProjects: [Project] {
        store.finishedProjects
            .filter { Self.year(of: $0) == selectedYear }
            .sorted { ($0.finishedDate ?? $0.dateCreated) > ($1.finishedDate ?? $1.dateCreated) }
    }

    private var yearConsumed: [ConsumedYarn] {
        yearProjects.compactMap(\.consumed).flatMap { $0 }
    }

    private var yearUsedGrams: Double {
        yearConsumed.reduce(0.0) { $0 + StashStore.grams(of: $1) }
    }

    /// The weight class that appears most often among the year's consumed yarns.
    private var mostKnitWeight: YarnWeight? {
        Dictionary(grouping: yearConsumed, by: \.weight)
            .max { $0.value.count < $1.value.count }?.key
    }

    /// The color family that appears most often among the year's consumed yarns.
    private var dominantFamily: String? {
        Dictionary(grouping: yearConsumed) { YarnColorPreset.preset(named: $0.colorName)?.family ?? "Other" }
            .max { $0.value.count < $1.value.count }?.key
    }

    /// Leftovers the year's finishes left behind. nil when no project in the
    /// year recorded leftover counts (older finishes).
    private var leftoversCreatedCount: Int? {
        let counts = yearProjects.map(\.leftoversCreated)
        guard counts.contains(where: { $0 != nil }) else { return nil }
        return counts.compactMap { $0 }.reduce(0, +)
    }

    private func projectGrams(_ project: Project) -> Double {
        (project.consumed ?? []).reduce(0.0) { $0 + StashStore.grams(of: $1) }
    }

    private static func year(of project: Project) -> Int {
        Calendar.current.component(.year, from: project.finishedDate ?? project.dateCreated)
    }

    private static func dateText(_ date: Date?) -> String {
        guard let date else { return "" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private func gramText(_ grams: Double) -> String {
        grams >= 1000
            ? String(format: "%.2f kg", grams / 1000)
            : String(format: "%.0f g", grams)
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                yearPicker

                if yearProjects.isEmpty {
                    emptyState
                } else {
                    usedCard
                    highlightsCard
                    projectsCard
                }

                footnote
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Year in stitches")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    renderShareCard()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(yearProjects.isEmpty)
                .accessibilityLabel("Share year in stitches")
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ShareSheet(items: [shareURL])
            }
        }
    }

    // MARK: Sections

    private var yearPicker: some View {
        HStack {
            Stepper(value: $selectedYear, in: minYear...maxYear) {
                Text("\(selectedYear)")
                    .font(.system(.largeTitle, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    private var usedCard: some View {
        card {
            Label("Yarn used", systemImage: "scale.3d")
                .font(.headline)
                .foregroundStyle(Theme.ink)

            Text(gramText(yearUsedGrams))
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.teal)

            Text("across \(yearProjects.count) finished \(yearProjects.count == 1 ? "project" : "projects")")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
    }

    private var highlightsCard: some View {
        card {
            cardTitle("Highlights", icon: "sparkles")

            HStack {
                Text("Most-knit weight")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(mostKnitWeight?.rawValue ?? "—")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.teal)
            }

            Divider()

            if let family = dominantFamily {
                HStack(spacing: 10) {
                    Circle()
                        .fill(familyColor(family))
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    Text("Dominant color family")
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    Text(family)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
                Divider()
            }

            HStack {
                Text("Leftovers created")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(leftoversCreatedCount.map { "\($0)" } ?? "—")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
            }

            if leftoversCreatedCount == nil {
                Text("Leftover counts are recorded as projects finish; this year's finishes predate that.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private var projectsCard: some View {
        card {
            cardTitle("Finished projects", icon: "checkmark.seal")
            ForEach(yearProjects) { project in
                projectRow(project)
                if project.id != yearProjects.last?.id {
                    Divider()
                }
            }
        }
    }

    private func projectRow(_ project: Project) -> some View {
        HStack(spacing: 12) {
            swatches(for: project)

            VStack(alignment: .leading, spacing: 2) {
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(Self.dateText(project.finishedDate))
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 0)

            Text(gramText(projectGrams(project)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "book")
                .font(.system(size: 40))
                .foregroundStyle(Theme.terracotta)
            Text("Nothing finished in \(selectedYear)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Step through the years, or finish a project to fill this page.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
    }

    private var footnote: some View {
        Label("All figures are user-entered estimates.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(Theme.muted)
    }

    // MARK: Swatches

    /// The project's swatches: its first photo, or overlapping dots of the
    /// yarns it consumed.
    @ViewBuilder
    private func swatches(for project: Project) -> some View {
        if let name = project.photoFiles?.first, let image = store.loadImage(name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 1.5))
        } else {
            swatchDots(project)
        }
    }

    private func swatchDots(_ project: Project) -> some View {
        var seen: Set<String> = []
        let colors = (project.consumed ?? []).compactMap { item -> Color? in
            guard let preset = YarnColorPreset.preset(named: item.colorName),
                  seen.insert(item.colorName).inserted else { return nil }
            return preset.color
        }
        let shown = Array(colors.prefix(3))

        return Group {
            if shown.isEmpty {
                Image(systemName: "circle.dashed")
                    .font(.title3)
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
            } else {
                ZStack {
                    ForEach(Array(shown.enumerated()), id: \.offset) { index, color in
                        Circle()
                            .fill(color)
                            .frame(width: 26, height: 26)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .offset(x: CGFloat(index) * 10 - CGFloat(shown.count - 1) * 5)
                    }
                }
                .frame(width: 44, height: 44)
            }
        }
    }

    // MARK: Pieces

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

    private func familyColor(_ family: String) -> Color {
        YarnColorPreset.all.first { $0.family == family }?.color ?? Theme.muted
    }

    // MARK: Sharing

    /// Renders the chosen year's wrap-up as a shareable image card and
    /// opens the standard share sheet with it.
    @MainActor
    private func renderShareCard() {
        let renderer = ImageRenderer(
            content: YearShareCardView(
                year: selectedYear,
                projects: yearProjects,
                usedGrams: yearUsedGrams,
                mostKnitWeight: mostKnitWeight,
                dominantFamily: dominantFamily,
                leftoversCount: leftoversCreatedCount,
                store: store
            )
            .frame(width: 390)
            .tint(Theme.teal)
        )
        renderer.scale = 3

        guard let image = renderer.uiImage, let data = image.pngData() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Year in stitches \(selectedYear).png")
        do {
            try data.write(to: url)
        } catch {
            return
        }
        shareURL = url
        showShareSheet = true
    }
}

// MARK: - Share sheet

/// A thin wrapper around the standard system share sheet.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Shareable year card

/// The year in stitches wrap-up laid out as a static image card in the
/// app's cream, teal and terracotta style.
struct YearShareCardView: View {
    let year: Int
    let projects: [Project]
    let usedGrams: Double
    let mostKnitWeight: YarnWeight?
    let dominantFamily: String?
    let leftoversCount: Int?
    let store: StashStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("YEAR IN STITCHES")
                    .font(.caption.weight(.bold))
                    .kerning(1.5)
                    .foregroundStyle(Theme.teal)
                Text("\(year)")
                    .font(.system(size: 44, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.ink)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(gramText(usedGrams))
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.teal)
                Spacer(minLength: 8)
                Text("across \(projects.count) finished \(projects.count == 1 ? "project" : "projects")")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.trailing)
            }

            shareRow(label: "Most-knit weight", value: mostKnitWeight?.rawValue ?? "—", valueColor: Theme.teal)
            if let family = dominantFamily {
                HStack(spacing: 10) {
                    Text("Dominant color family")
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    Circle()
                        .fill(familyColor(family))
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    Text(family)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }
            shareRow(label: "Leftovers created", value: leftoversCount.map { "\($0)" } ?? "—", valueColor: Theme.terracotta)

            Divider()

            ForEach(projects) { project in
                projectRow(project)
            }

            Divider()

            Text("Skeinkeeper · All figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(20)
        .background(Theme.cream)
    }

    private func shareRow(label: String, value: String, valueColor: Color) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(valueColor)
        }
    }

    private func projectRow(_ project: Project) -> some View {
        HStack(spacing: 12) {
            swatches(for: project)

            VStack(alignment: .leading, spacing: 2) {
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(dateText(project.finishedDate))
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 0)

            Text(gramText(projectGrams(project)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
        }
    }

    @ViewBuilder
    private func swatches(for project: Project) -> some View {
        if let name = project.photoFiles?.first, let image = store.loadImage(name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 1.5))
        } else {
            swatchDots(project)
        }
    }

    private func swatchDots(_ project: Project) -> some View {
        var seen: Set<String> = []
        let colors = (project.consumed ?? []).compactMap { item -> Color? in
            guard let preset = YarnColorPreset.preset(named: item.colorName),
                  seen.insert(item.colorName).inserted else { return nil }
            return preset.color
        }
        let shown = Array(colors.prefix(3))

        return Group {
            if shown.isEmpty {
                Image(systemName: "circle.dashed")
                    .font(.title3)
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
            } else {
                ZStack {
                    ForEach(Array(shown.enumerated()), id: \.offset) { index, color in
                        Circle()
                            .fill(color)
                            .frame(width: 26, height: 26)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .offset(x: CGFloat(index) * 10 - CGFloat(shown.count - 1) * 5)
                    }
                }
                .frame(width: 44, height: 44)
            }
        }
    }

    private func projectGrams(_ project: Project) -> Double {
        (project.consumed ?? []).reduce(0.0) { $0 + StashStore.grams(of: $1) }
    }

    private func dateText(_ date: Date?) -> String {
        guard let date else { return "" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private func gramText(_ grams: Double) -> String {
        grams >= 1000
            ? String(format: "%.2f kg", grams / 1000)
            : String(format: "%.0f g", grams)
    }

    private func familyColor(_ family: String) -> Color {
        YarnColorPreset.all.first { $0.family == family }?.color ?? Theme.muted
    }
}

#Preview {
    NavigationStack {
        YearInStitchesView(store: StashStore())
    }
}