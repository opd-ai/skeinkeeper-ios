//
//  StashHomeView.swift
//  Untitled3
//

import SwiftUI

struct StashHomeView: View {
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @State private var searchText = ""
    @State private var filterWeight: YarnWeight?
    @State private var filterFiber: String?
    @State private var filterFamily: String?
    @State private var filterLot: String?
    @State private var filterBrand: String?
    @State private var filterCollection: String?
    @State private var filterLocation: String?
    @State private var filterFavoritesOnly = false
    @State private var showAmountFilter = false
    @State private var minAmountText = ""
    @State private var minUnit: AmountUnit = .grams
    @State private var showAdd = false
    @State private var showBackup = false
    @State private var showLowStock = false
    @State private var showCSVImport = false
    @State private var showShareListDialog = false
    @State private var shareListItems: [Any] = []
    @State private var showShareSheet = false
    @State private var destashEntry: YarnEntry?

    @AppStorage("hasSeenEstimateHint") private var hasSeenEstimateHint = false

    private var fiberOptions: [String] {
        var seen: Set<String> = []
        return store.entries
            .map(\.fiber)
            .filter { !$0.isEmpty }
            .sorted()
            .compactMap { seen.insert($0.lowercased()).inserted ? $0 : nil }
    }

    private var dyeLotOptions: [String] {
        var seen: Set<String> = []
        return store.entries
            .compactMap { entry in
                guard let lot = entry.dyeLot, !lot.isEmpty else { return nil }
                return lot
            }
            .sorted()
            .compactMap { seen.insert($0.lowercased()).inserted ? $0 : nil }
    }

    private var locationOptions: [String] {
        var seen: Set<String> = []
        return store.entries
            .compactMap { entry in
                guard let location = entry.location, !location.isEmpty else { return nil }
                return location
            }
            .sorted()
            .compactMap { seen.insert($0.lowercased()).inserted ? $0 : nil }
    }

    private var brandOptions: [String] {
        var seen: Set<String> = []
        return store.entries
            .compactMap { entry -> String? in
                guard let brand = entry.brand, !brand.isEmpty else { return nil }
                return seen.insert(brand.lowercased()).inserted ? brand : nil
            }
            .sorted()
    }

    private var hasActiveFilters: Bool {
        filterWeight != nil || filterFiber != nil || filterFamily != nil || filterLot != nil
            || filterBrand != nil || filterCollection != nil || filterLocation != nil || filterFavoritesOnly
            || (showAmountFilter && !(minAmountText.isEmpty || Double(minAmountText) == 0))
    }

    private var filteredEntries: [YarnEntry] {
        store.entries
            .sorted { $0.dateAdded > $1.dateAdded }
            .filter { entry in
                if filterFavoritesOnly, !entry.isFavorite { return false }
                if !searchText.isEmpty {
                    let q = searchText.lowercased()
                    let hit = entry.name.lowercased().contains(q)
                        || entry.fiber.lowercased().contains(q)
                        || entry.displayWeight.lowercased().contains(q)
                        || entry.notes.lowercased().contains(q)
                        || (entry.location?.lowercased().contains(q) ?? false)
                    if !hit { return false }
                }
                if let weight = filterWeight, entry.weight != weight { return false }
                if let fiber = filterFiber, entry.fiber.lowercased() != fiber.lowercased() { return false }
                if let family = filterFamily, entry.colorFamily != family { return false }
                if let lot = filterLot, entry.dyeLot?.lowercased() != lot.lowercased() { return false }
                if let brand = filterBrand,
                   entry.brand?.lowercased() != brand.lowercased() { return false }
                if let collection = filterCollection,
                   entry.collectionName?.lowercased() != collection.lowercased() { return false }
                if let location = filterLocation,
                   entry.location?.lowercased() != location.lowercased() { return false }
                if showAmountFilter, let minVal = Double(minAmountText), minVal > 0 {
                    // Compare within the same unit family; entries in the other
                    // family keep their place in the list.
                    if entry.unit.family == minUnit.family {
                        let base = entry.amount * entry.unit.factorToBase
                        if base < minVal * minUnit.factorToBase { return false }
                    }
                }
                return true
            }
    }

    private var summaryText: String {
        let grams = store.entries
            .filter { $0.unit.family == .weight }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
        let meters = store.entries
            .filter { $0.unit.family == .length }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }

        let count = store.entries.count
        var parts = ["\(count) \(count == 1 ? "entry" : "entries")"]
        if grams > 0 { parts.append(String(format: "%.1f kg", grams / 1000)) }
        if meters > 0 { parts.append(String(format: "≈ %.0f m", meters)) }
        let favorites = store.entries.filter(\.isFavorite).count
        if favorites > 0 {
            parts.append("\(favorites) \(favorites == 1 ? "favorite" : "favorites")")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if !hasSeenEstimateHint {
                        estimateHint
                    }
                    filterBar
                    if showAmountFilter {
                        amountFilterRow
                    }
                    if store.entries.isEmpty {
                        emptyStash
                    } else if filteredEntries.isEmpty {
                        noResults
                    } else {
                        grid
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(Theme.cream.ignoresSafeArea())
            .scrollContentBackground(.hidden)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    NavigationLink {
                        StashDivingView(store: store)
                    } label: {
                        Image(systemName: "sparkle.magnifyingglass")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Stash diving")
                    NavigationLink {
                        YarnPhotoWallView(store: store)
                    } label: {
                        Image(systemName: "photo.on.rectangle.angled")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Photo wall")
                    NavigationLink {
                        CompareYarnsView(store: store)
                    } label: {
                        Image(systemName: "rectangle.split.2x1")
                            .foregroundStyle(Theme.teal)
                            .overlay(alignment: .topTrailing) {
                                if !pro.isPro {
                                    ProRibbon()
                                        .scaleEffect(0.8)
                                        .offset(x: 13, y: -6)
                                }
                            }
                    }
                    .accessibilityLabel("Compare yarns")
                    NavigationLink {
                        InsightsView(store: store)
                    } label: {
                        Image(systemName: "chart.pie")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Insights")
                    NavigationLink {
                        RemnantShelfView(store: store)
                    } label: {
                        Image(systemName: "archivebox")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Remnant shelf")
                    NavigationLink {
                        HeldDoubleView(store: store)
                    } label: {
                        Image(systemName: "arrow.triangle.merge")
                            .foregroundStyle(Theme.teal)
                            .overlay(alignment: .topTrailing) {
                                if !pro.isPro {
                                    ProRibbon()
                                        .scaleEffect(0.8)
                                        .offset(x: 13, y: -6)
                                }
                            }
                    }
                    .accessibilityLabel("Held double")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink {
                        SearchEverythingView(store: store)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Search everything")
                    Button {
                        showLowStock = true
                    } label: {
                        Image(systemName: store.lowEntries.isEmpty ? "bell" : "bell.fill")
                            .foregroundStyle(Theme.teal)
                            .overlay(alignment: .topTrailing) {
                                if !store.lowEntries.isEmpty {
                                    Circle()
                                        .fill(Theme.terracotta)
                                        .frame(width: 8, height: 8)
                                        .offset(x: 3, y: -3)
                                }
                            }
                    }
                    .accessibilityLabel("Low yarn reminders")
                    Button {
                        showShareListDialog = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(Theme.teal)
                    }
                    .disabled(store.entries.isEmpty)
                    .accessibilityLabel("Share a yarn list")
                    Button {
                        showBackup = true
                    } label: {
                        Image(systemName: "externaldrive")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Export and backup")
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Theme.terracotta)
                    }
                    .accessibilityLabel("Add yarn")
                }
            }
            .sheet(isPresented: $showAdd) {
                YarnEditView(store: store, existing: nil)
            }
            .sheet(isPresented: $showBackup) {
                BackupView(store: store)
            }
            .sheet(isPresented: $showLowStock) {
                LowStockView(store: store)
            }
            .sheet(isPresented: $showCSVImport) {
                CSVImportFlowView(store: store)
            }
            .confirmationDialog(
                "Share a yarn list",
                isPresented: $showShareListDialog,
                titleVisibility: .visible
            ) {
                Button("Whole stash") {
                    shareList(store.entries, title: "My yarn stash")
                }
                ForEach(store.collectionNames, id: \.self) { name in
                    Button(name) {
                        let entries = store.entries.filter {
                            $0.collectionName?.lowercased() == name.lowercased()
                        }
                        shareList(entries, title: name)
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                ShareSheet(items: shareListItems)
            }
            .sheet(item: $destashEntry) { entry in
                DestashView(entry: entry, store: store)
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Stash")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(summaryText)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var estimateHint: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(Theme.teal)
            Text("Yardage and amounts are estimates you enter yourself — Skeinkeeper doesn't measure your yarn.")
                .font(.footnote)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Button {
                withAnimation(.snappy) { hasSeenEstimateHint = true }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.tealSoft))
        .accessibilityLabel("Yardage figures are user-entered estimates")
    }

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.muted)
                TextField("Search yarn", text: $searchText)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Capsule().fill(Theme.card))
            .shadow(color: .black.opacity(0.04), radius: 5, y: 2)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterMenu(
                        title: filterWeight?.rawValue ?? "Weight",
                        icon: "scale.3d",
                        isActive: filterWeight != nil
                    ) {
                        Picker("Weight", selection: $filterWeight) {
                            Text("Any weight").tag(YarnWeight?.none)
                            ForEach(YarnWeight.allCases) { weight in
                                Text(weight.rawValue).tag(YarnWeight?.some(weight))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterFiber ?? "Fiber",
                        icon: "leaf",
                        isActive: filterFiber != nil
                    ) {
                        Picker("Fiber", selection: $filterFiber) {
                            Text("Any fiber").tag(String?.none)
                            ForEach(fiberOptions, id: \.self) { fiber in
                                Text(fiber).tag(String?.some(fiber))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterFamily ?? "Color",
                        icon: "paintpalette",
                        isActive: filterFamily != nil
                    ) {
                        Picker("Color", selection: $filterFamily) {
                            Text("Any color").tag(String?.none)
                            ForEach(YarnColorPreset.families, id: \.self) { family in
                                Text(family).tag(String?.some(family))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterLot ?? "Dye lot",
                        icon: "tag",
                        isActive: filterLot != nil
                    ) {
                        Picker("Dye lot", selection: $filterLot) {
                            Text("Any dye lot").tag(String?.none)
                            ForEach(dyeLotOptions, id: \.self) { lot in
                                Text("Lot \(lot)").tag(String?.some(lot))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterBrand ?? "Brand",
                        icon: "seal",
                        isActive: filterBrand != nil
                    ) {
                        Picker("Brand", selection: $filterBrand) {
                            Text("Any brand").tag(String?.none)
                            ForEach(brandOptions, id: \.self) { brand in
                                Text(brand).tag(String?.some(brand))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterCollection ?? "Collection",
                        icon: "folder",
                        isActive: filterCollection != nil
                    ) {
                        Picker("Collection", selection: $filterCollection) {
                            Text("Any collection").tag(String?.none)
                            ForEach(store.collectionNames, id: \.self) { name in
                                Text(name).tag(String?.some(name))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterLocation ?? "Location",
                        icon: "shippingbox",
                        isActive: filterLocation != nil
                    ) {
                        Picker("Location", selection: $filterLocation) {
                            Text("Any location").tag(String?.none)
                            ForEach(locationOptions, id: \.self) { location in
                                Text(location).tag(String?.some(location))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    Button {
                        withAnimation(.snappy) { filterFavoritesOnly.toggle() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: filterFavoritesOnly ? "heart.fill" : "heart")
                            Text("Favorites")
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(filterFavoritesOnly ? Theme.terracotta : Theme.card))
                        .foregroundStyle(filterFavoritesOnly ? .white : Theme.ink)
                    }
                    .accessibilityLabel("Show only favorites")

                    Button {
                        withAnimation(.snappy) { showAmountFilter.toggle() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "ruler")
                            Text("Amount")
                            Image(systemName: "chevron.down")
                                .font(.caption2)
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(showAmountFilter ? Theme.teal : Theme.card))
                        .foregroundStyle(showAmountFilter ? .white : Theme.ink)
                    }

                    if hasActiveFilters {
                        Button {
                            withAnimation(.snappy) {
                                filterWeight = nil
                                filterFiber = nil
                                filterFamily = nil
                                filterLot = nil
                                filterBrand = nil
                                filterCollection = nil
                                filterLocation = nil
                                filterFavoritesOnly = false
                                showAmountFilter = false
                                minAmountText = ""
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(Theme.muted)
                        }
                        .accessibilityLabel("Clear filters")
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func filterMenu<Content: View>(
        title: String,
        icon: String,
        isActive: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Menu {
            content()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isActive ? Theme.teal : Theme.card))
            .foregroundStyle(isActive ? .white : Theme.ink)
        }
    }

    private var amountFilterRow: some View {
        HStack(spacing: 10) {
            Text("At least")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            TextField("0", text: $minAmountText)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
            Picker("Unit", selection: $minUnit) {
                ForEach(AmountUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
    }

    private var grid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 160), spacing: 12)],
            spacing: 12
        ) {
            ForEach(filteredEntries) { entry in
                NavigationLink {
                    YarnDetailView(entryID: entry.id, store: store)
                } label: {
                    YarnCardView(entry: entry, store: store)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        store.duplicateEntry(entry)
                    } label: {
                        Label("Add another skein", systemImage: "plus.square.on.square")
                    }
                    Button {
                        destashEntry = entry
                    } label: {
                        Label("Destash…", systemImage: "shippingbox.and.arrow.backward")
                    }
                }
            }
        }
    }

    private var emptyStash: some View {
        VStack(spacing: 14) {
            Image(systemName: "tortoise.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.terracotta)
            Text("Your stash lives here")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Add your first skein or leftover — with its weight, fiber, color and how much you think is left.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button {
                showAdd = true
            } label: {
                Label("Add yarn", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.terracotta))
                    .foregroundStyle(.white)
            }
            Button {
                showCSVImport = true
            } label: {
                Label("Import a spreadsheet", systemImage: "square.and.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().strokeBorder(Theme.teal, lineWidth: 1.5))
                    .foregroundStyle(Theme.teal)
            }
        }
        .padding(.vertical, 56)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }

    // MARK: Sharing

    /// Renders the chosen entries as one or more shareable yarn-list pages
    /// and opens the standard share sheet with them.
    private func shareList(_ entries: [YarnEntry], title: String) {
        let chunkSize = 20
        let chunks = stride(from: 0, to: entries.count, by: chunkSize)
            .map { Array(entries[$0..<min($0 + chunkSize, entries.count)]) }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        let dateText = formatter.string(from: Date())

        let safeTitle = title.replacingOccurrences(of: "/", with: "-")
        var items: [Any] = []

        for (index, chunk) in chunks.enumerated() {
            let renderer = ImageRenderer(
                content: YarnListShareCard(
                    title: title,
                    subtitle: dateText,
                    entries: chunk,
                    pageCount: chunks.count,
                    pageIndex: index + 1,
                    store: store
                )
                .frame(width: 390)
                .tint(Theme.teal)
            )
            renderer.scale = 2
            guard let image = renderer.uiImage, let data = image.pngData() else { continue }

            let name = chunks.count > 1
                ? "Yarn list — \(safeTitle) (\(index + 1) of \(chunks.count)).png"
                : "Yarn list — \(safeTitle).png"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            do {
                try data.write(to: url)
            } catch {
                continue
            }
            items.append(url)
        }

        guard !items.isEmpty else { return }
        shareListItems = items
        showShareSheet = true
    }

    private var noResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 36))
                .foregroundStyle(Theme.muted)
            Text("No yarn matches your filters")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Try loosening a filter or clearing your search.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }
}

// MARK: - Card

struct YarnCardView: View {
    let entry: YarnEntry
    @ObservedObject var store: StashStore

    private var available: Double {
        store.availableAmount(for: entry)
    }

    private var isReserved: Bool {
        entry.amount - available > 0.001
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                if let fileName = entry.photoFiles.first {
                    PhotoThumb(store: store, fileName: fileName)
                        .frame(height: 108)
                        .frame(maxWidth: .infinity)
                        .clipped()
                } else {
                    (entry.colorPreset?.color ?? Theme.teal)
                        .frame(height: 108)
                        .frame(maxWidth: .infinity)
                        .overlay(
                            Image(systemName: "scissors")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.55))
                        )
                }

                HStack(spacing: 5) {
                    if entry.isLeftover {
                        badge("Leftover", fill: Theme.terracotta, text: .white)
                    }
                    if isReserved {
                        badge("Reserved", fill: .white.opacity(0.92), text: Theme.terracotta)
                    }
                    if let lot = entry.dyeLot, !lot.isEmpty {
                        badge("Lot \(lot)", fill: .white.opacity(0.92), text: Theme.teal)
                    }
                }
                .padding(6)

                HStack {
                    Spacer(minLength: 0)
                    if entry.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.terracotta)
                            .padding(5)
                            .background(Circle().fill(.white.opacity(0.92)))
                            .accessibilityLabel("Favorite")
                    }
                }
                .padding(6)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18))

            VStack(alignment: .leading, spacing: 4) {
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
                    Spacer(minLength: 0)
                    Circle()
                        .fill(entry.colorPreset?.color ?? Theme.muted)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                }

                Text(entry.fiber.isEmpty ? "Fiber not set" : entry.fiber)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)

                if let location = entry.location, !location.isEmpty {
                    Label(location, systemImage: "shippingbox")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                if let collection = entry.collectionName, !collection.isEmpty {
                    Label(collection, systemImage: "folder")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                        .lineLimit(1)
                }

                HStack(spacing: 3) {
                    Text(isReserved
                         ? "≈ \(YarnEntry.formatAmount(available)) \(entry.unit.rawValue) free"
                         : "≈ \(entry.formattedAmount) \(entry.unit.rawValue)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.teal)
                    Spacer(minLength: 0)
                }
            }
            .padding(10)
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    private func badge(_ text: String, fill: Color, text color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(fill))
            .foregroundStyle(color)
    }
}

// MARK: - Photo thumbnail

struct PhotoThumb: View {
    @ObservedObject var store: StashStore
    let fileName: String

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(Theme.tealSoft)
            }
        }
        .onAppear {
            if image == nil {
                image = store.loadImage(fileName)
            }
        }
    }
}

#Preview {
    StashHomeView(store: StashStore())
        .environmentObject(ProManager())
}