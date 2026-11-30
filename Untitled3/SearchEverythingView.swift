//
//  SearchEverythingView.swift
//  Untitled3
//

import SwiftUI

/// One search field for the whole app: yarn, projects, the tool case and
/// the wishlist all match at the same time. Everything here is derived from
/// data that already exists on the device.
struct SearchEverythingView: View {
    @ObservedObject var store: StashStore

    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var editingTool: ToolItem?
    @State private var editingWishlistItem: WishlistItem?

    // MARK: Matching

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedQuery.isEmpty
    }

    private var yarnMatches: [YarnEntry] {
        guard isSearching else { return [] }
        let needle = trimmedQuery
        return store.entries
            .filter { entry in
                Self.matches(entry.name, needle)
                    || Self.matches(entry.fiber, needle)
                    || Self.matches(entry.brand, needle)
                    || Self.matches(entry.location, needle)
                    || Self.matches(entry.notes, needle)
            }
            .sorted { $0.dateAdded > $1.dateAdded }
    }

    private var projectMatches: [Project] {
        guard isSearching else { return [] }
        let needle = trimmedQuery
        return store.projects
            .filter { project in
                Self.matches(project.name, needle)
                    || Self.matches(project.notes, needle)
                    || Self.matches(project.patternURL, needle)
            }
            .sorted { $0.dateCreated > $1.dateCreated }
    }

    private var toolMatches: [ToolItem] {
        guard isSearching else { return [] }
        let needle = trimmedQuery
        return store.tools
            .filter { tool in
                Self.matches(tool.sizeLabel, needle)
                    || Self.matches(tool.kind.rawValue, needle)
                    || Self.matches(tool.material, needle)
            }
            .sorted { $0.sizeLabel.localizedStandardCompare($1.sizeLabel) == .orderedAscending }
    }

    private var wishlistMatches: [WishlistItem] {
        guard isSearching else { return [] }
        let needle = trimmedQuery
        return store.wishlist
            .filter { Self.matches($0.name, needle) }
            .sorted { $0.dateAdded > $1.dateAdded }
    }

    private var totalMatches: Int {
        yarnMatches.count + projectMatches.count
            + toolMatches.count + wishlistMatches.count
    }

    private var hasNothingToSearch: Bool {
        store.entries.isEmpty && store.projects.isEmpty
            && store.tools.isEmpty && store.wishlist.isEmpty
    }

    private static func matches(_ text: String?, _ needle: String) -> Bool {
        guard let text, !text.isEmpty else { return false }
        return text.localizedCaseInsensitiveContains(needle)
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                searchField

                if !isSearching {
                    coverageCard
                } else if totalMatches == 0 {
                    noResults
                } else {
                    results
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTool) { tool in
            ToolEditView(store: store, existing: tool)
        }
        .sheet(item: $editingWishlistItem) { item in
            WishlistEditView(store: store, existing: item)
        }
        .onAppear {
            // Give the push a moment to settle before raising the keyboard.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                searchFocused = true
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Search")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Yarn, projects, tools and your wishlist — all at once.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.muted)
            TextField("Search everything", text: $query)
                .focused($searchFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.muted)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Capsule().fill(Theme.card))
        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
    }

    private var coverageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.teal)
                Text("One search, the whole studio")
                    .font(.system(.title3, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }

            Text("Type a word once and Skeinkeeper looks through everything on this device at the same time.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)

            VStack(alignment: .leading, spacing: 12) {
                coverageRow(
                    icon: "scissors",
                    title: "Yarn",
                    detail: "Name, fiber, brand, location and notes."
                )
                coverageRow(
                    icon: "checklist",
                    title: "Projects",
                    detail: "Name, notes and pattern links."
                )
                coverageRow(
                    icon: "circle.dotted",
                    title: "Tools",
                    detail: "Size, kind and material in your needle case."
                )
                coverageRow(
                    icon: "bag",
                    title: "Wishlist",
                    detail: "The yarn names you've got your eye on."
                )
            }

            if hasNothingToSearch {
                Text("There's nothing to search yet — add a skein, a project or a tool and it'll turn up here.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
        .padding(.top, 4)
    }

    private func coverageRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                Circle()
                    .fill(Theme.tealSoft)
                    .frame(width: 32, height: 34)
                Image(systemName: icon)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.teal)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var noResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(Theme.muted)
            Text("Nothing matches “\(trimmedQuery)”")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("Try a shorter word — a yarn name, a brand, a colorway note or a needle size.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 8)
    }

    @ViewBuilder
    private var results: some View {
        VStack(alignment: .leading, spacing: 20) {
            if !yarnMatches.isEmpty {
                section(title: "Yarn", count: yarnMatches.count) {
                    ForEach(yarnMatches) { entry in
                        NavigationLink {
                            YarnDetailView(entryID: entry.id, store: store)
                        } label: {
                            SearchYarnRow(entry: entry, store: store)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !projectMatches.isEmpty {
                section(title: "Projects", count: projectMatches.count) {
                    ForEach(projectMatches) { project in
                        NavigationLink {
                            ProjectDetailView(projectID: project.id, store: store)
                        } label: {
                            SearchProjectRow(project: project)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !toolMatches.isEmpty {
                section(title: "Tools", count: toolMatches.count) {
                    ForEach(toolMatches) { tool in
                        Button {
                            editingTool = tool
                        } label: {
                            SearchToolRow(tool: tool)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !wishlistMatches.isEmpty {
                section(title: "Wishlist", count: wishlistMatches.count) {
                    ForEach(wishlistMatches) { item in
                        Button {
                            editingWishlistItem = item
                        } label: {
                            SearchWishlistRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private func section<Content: View>(
        title: String,
        count: Int,
        @ViewBuilder rows: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(.title3, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("\(count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
            }
            VStack(spacing: 10) {
                rows()
            }
        }
    }
}

// MARK: - Yarn row

private struct SearchYarnRow: View {
    let entry: YarnEntry
    @ObservedObject var store: StashStore

    private var available: Double {
        store.availableAmount(for: entry)
    }

    private var isReserved: Bool {
        entry.amount - available > 0.001
    }

    var body: some View {
        HStack(spacing: 12) {
            swatch

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(entry.displayWeight)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)

                    if !entry.fiber.isEmpty {
                        Text(entry.fiber)
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                }

                if let caption = captionText {
                    Text(caption)
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Text(isReserved
                 ? "≈ \(YarnEntry.formatAmount(available)) \(entry.unit.rawValue) free"
                 : "≈ \(entry.formattedAmount) \(entry.unit.rawValue)")
                .font(.caption2.weight(.medium))
                .foregroundStyle(Theme.teal)
                .lineLimit(1)

            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    @ViewBuilder
    private var swatch: some View {
        Group {
            if let fileName = entry.photoFiles.first, !fileName.isEmpty {
                PhotoThumb(store: store, fileName: fileName)
            } else {
                (entry.colorPreset?.color ?? Theme.teal)
                    .overlay(
                        Image(systemName: "scissors")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                    )
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(.white, lineWidth: 2)
        )
    }

    private var captionText: String? {
        if let location = entry.location, !location.isEmpty {
            return "In \(location)"
        }
        if let brand = entry.brand, !brand.isEmpty {
            return brand
        }
        return nil
    }
}

// MARK: - Project row

private struct SearchProjectRow: View {
    let project: Project

    private var title: String {
        project.name.isEmpty ? "Untitled project" : project.name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(project.craft.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)

                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            if !project.isFinished, let progress = project.progressPercent {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.tealSoft)
                        Capsule()
                            .fill(Theme.teal)
                            .frame(width: geo.size.width * min(1, max(0, progress) / 100))
                    }
                }
                .frame(height: 4)
                .accessibilityLabel("Progress \(Int(progress)) percent")
            }

            HStack(spacing: 6) {
                if project.isFinished {
                    Text("Finished")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                } else if let caption = project.deadlineCaption {
                    Text(caption.text)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(caption.overdue ? Theme.terracottaSoft : Theme.tealSoft))
                        .foregroundStyle(caption.overdue ? Theme.terracotta : Theme.teal)
                } else if let castOn = project.castOnAgoCaption {
                    Text(castOn)
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

// MARK: - Tool row

private struct SearchToolRow: View {
    let tool: ToolItem

    var body: some View {
        HStack(spacing: 12) {
            ToolIcon(kind: tool.kind)

            VStack(alignment: .leading, spacing: 2) {
                Text(tool.sizeLabel.isEmpty ? "Unlabelled size" : tool.sizeLabel)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                if !tool.detailLine.isEmpty {
                    Text(tool.detailLine)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Text(tool.isInUse ? "In use" : "Free")
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(tool.isInUse ? Theme.terracottaSoft : Theme.tealSoft))
                .foregroundStyle(tool.isInUse ? Theme.terracotta : Theme.teal)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

// MARK: - Wishlist row

private struct SearchWishlistRow: View {
    let item: WishlistItem

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.terracottaSoft)
                    .frame(width: 34, height: 34)
                Image(systemName: "bag")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
            }

            Circle()
                .fill(item.colorPreset?.color ?? Theme.muted)
                .frame(width: 24, height: 24)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name.isEmpty ? "Untitled yarn" : item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(item.displayWeight)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                    if !item.fiber.isEmpty {
                        Text(item.fiber)
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            if let price = item.formattedPrice {
                Text(price)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

#Preview {
    NavigationStack {
        SearchEverythingView(store: StashStore())
    }
    .environmentObject(ProManager())
}
