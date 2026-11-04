//
//  WishlistView.swift
//  Untitled3
//

import SwiftUI

struct WishlistView: View {
    @ObservedObject var store: StashStore

    @State private var showAdd = false
    @State private var editingItem: WishlistItem?
    @State private var itemToDelete: WishlistItem?
    @State private var pendingMove: WishlistItem?
    @State private var showMove = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if store.wishlist.isEmpty {
                        emptyState
                    } else {
                        if !pricedItems.isEmpty {
                            budgetCard
                        }
                        VStack(spacing: 12) {
                            ForEach(store.wishlist.sorted { $0.dateAdded > $1.dateAdded }) { item in
                                wishlistCard(item)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(Theme.cream.ignoresSafeArea())
            .scrollContentBackground(.hidden)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Theme.terracotta)
                    }
                    .accessibilityLabel("Add wishlist yarn")
                }
            }
            .sheet(isPresented: $showAdd) {
                WishlistEditView(store: store, existing: nil)
            }
            .sheet(item: $editingItem) { item in
                WishlistEditView(store: store, existing: item)
            }
            .sheet(isPresented: $showMove, onDismiss: {
                // Only leave the wishlist when the yarn was actually saved
                // into the stash; cancelling the editor keeps the item.
                if let item = pendingMove, store.entry(id: item.id) != nil {
                    store.deleteWishlistItem(item)
                }
                pendingMove = nil
            }) {
                if let item = pendingMove {
                    YarnEditView(store: store, existing: store.makeStashEntry(from: item))
                }
            }
            .confirmationDialog(
                "Remove this item from your wishlist?",
                isPresented: Binding(
                    get: { itemToDelete != nil },
                    set: { if !$0 { itemToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive) {
                    if let item = itemToDelete {
                        store.deleteWishlistItem(item)
                    }
                    itemToDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    itemToDelete = nil
                }
            } message: {
                Text("This won't add anything to your stash.")
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Wishlist")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Yarn you want — move it to the stash when you buy it.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Budget

    /// Wishlist items with an expected price entered.
    private var pricedItems: [WishlistItem] {
        store.wishlist.filter { $0.expectedPrice != nil }
    }

    /// The entered prices summed per currency symbol, so mixed currencies
    /// never pretend to be one total. Alphabetical by symbol for stability.
    private var wishlistTotals: [(symbol: String, total: Double)] {
        let grouped = Dictionary(grouping: pricedItems) { $0.currencySymbol ?? "$" }
        return grouped
            .map { (symbol: $0.key, total: $0.value.reduce(0.0) { $0 + ($1.expectedPrice ?? 0) }) }
            .sorted { $0.symbol < $1.symbol }
    }

    /// The small expected-cost card: entered prices summed per currency,
    /// with a note that only priced items are counted.
    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "banknote")
                    .font(.subheadline)
                    .foregroundStyle(Theme.terracotta)
                Text("Expected cost")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(pricedItems.count == 1 ? "1 item priced" : "\(pricedItems.count) items priced")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }

            ForEach(wishlistTotals, id: \.symbol) { entry in
                HStack {
                    Text(entry.symbol)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    Spacer(minLength: 0)
                    Text(String(format: "%.2f", entry.total))
                        .font(.headline)
                        .foregroundStyle(Theme.teal)
                }
            }

            Text("The total reflects only the prices you've entered — items without a price aren't counted.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bag")
                .font(.system(size: 44))
                .foregroundStyle(Theme.terracotta)
            Text("Nothing on the list yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Add yarn you've got your eye on — it stays off your stash totals until you buy it and move it in.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button {
                showAdd = true
            } label: {
                Label("Add wishlist yarn", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.terracotta))
                    .foregroundStyle(.white)
            }
        }
        .padding(.vertical, 56)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }

    // MARK: Card

    private func wishlistCard(_ item: WishlistItem) -> some View {
        Button {
            editingItem = item
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(item.colorPreset?.color ?? Theme.muted)
                        .frame(width: 34, height: 34)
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
                            if let target = item.targetAmount {
                                Text("Want ≈ \(YarnEntry.formatAmount(target)) \(item.targetUnit.rawValue)")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    if let price = item.formattedPrice {
                        Text(price)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.terracotta)
                    }
                }

                if !item.fiber.isEmpty {
                    Text(item.fiber)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                if let url = Self.shopDestination(item.shopURL) {
                    Link(destination: url) {
                        HStack(spacing: 6) {
                            Image(systemName: "safari")
                                .font(.caption)
                            Text(item.shopURL)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(Theme.muted)
                        }
                        .foregroundStyle(Theme.teal)
                    }
                }

                Button {
                    pendingMove = item
                    showMove = true
                } label: {
                    Label("Move to stash", systemImage: "archivebox")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Theme.terracotta))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                pendingMove = item
                showMove = true
            } label: {
                Label("Move to stash", systemImage: "archivebox")
            }
            Button {
                editingItem = item
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                itemToDelete = item
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    /// Builds a valid web destination from the item's shop URL, adding the
    /// https:// scheme when the user left it off.
    private static func shopDestination(_ string: String) -> URL? {
        var trimmed = string.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }
        guard let url = URL(string: trimmed), url.host != nil else { return nil }
        return url
    }
}

// MARK: - Editor

struct WishlistEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let existing: WishlistItem?

    @State private var name = ""
    @State private var weight: YarnWeight = .worsted
    @State private var customWeight = ""
    @State private var fiber = ""
    @State private var colorPresetName = YarnColorPreset.all[0].name
    @State private var shopURL = ""
    @State private var priceText = ""
    @State private var currencySymbol = "$"
    @State private var hasTarget = false
    @State private var targetText = ""
    @State private var targetUnit: AmountUnit = .grams
    @State private var loadedExisting = false

    private var targetValue: Double? {
        let trimmed = targetText.trimmingCharacters(in: .whitespaces)
        guard hasTarget, !trimmed.isEmpty,
              let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")),
              value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                detailsSection
                colorSection
                shopSection
                targetSection
                if existing != nil {
                    Section {
                        Button(role: .destructive) {
                            if let item = existing {
                                store.deleteWishlistItem(item)
                            }
                            dismiss()
                        } label: {
                            Label("Remove from wishlist", systemImage: "trash")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(existing == nil ? "Add Wishlist Yarn" : "Edit Wishlist Yarn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(.body.weight(.semibold))
                        .disabled(!canSave)
                }
            }
            .onAppear { populate() }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var detailsSection: some View {
        Section("Details") {
            TextField("Yarn name (e.g. Malabrigo Ríos)", text: $name)

            Picker("Weight", selection: $weight) {
                ForEach(YarnWeight.allCases) { weight in
                    Text(weight.rawValue).tag(weight)
                }
            }

            if weight == .custom {
                TextField("Describe the weight (e.g. 8-ply)", text: $customWeight)
            }

            TextField("Fiber (e.g. 100% Merino)", text: $fiber)
        }
    }

    private var colorSection: some View {
        Section("Color") {
            let selected = YarnColorPreset.preset(named: colorPresetName)
            HStack(spacing: 10) {
                Circle()
                    .fill(selected?.color ?? Theme.teal)
                    .frame(width: 28, height: 28)
                Text("\(colorPresetName) · \(selected?.family ?? "Other")")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                ForEach(YarnColorPreset.all) { preset in
                    Button {
                        colorPresetName = preset.name
                    } label: {
                        ZStack {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 40, height: 40)
                            if colorPresetName == preset.name {
                                Circle()
                                    .strokeBorder(Theme.teal, lineWidth: 2.5)
                                    .frame(width: 46, height: 46)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var shopSection: some View {
        Section("Shop link") {
            TextField("Shop URL (optional)", text: $shopURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    /// Currency symbols offered with the expected price.
    private static let currencySymbols = ["$", "€", "£", "¥", "₹", "kr"]

    private var priceSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("Expected price (optional)", text: $priceText)
                    .keyboardType(.decimalPad)
                Spacer(minLength: 8)
                Picker("Currency", selection: $currencySymbol) {
                    ForEach(Self.currencySymbols, id: \.self) { symbol in
                        Text(symbol).tag(symbol)
                    }
                }
                .pickerStyle(.menu)
            }
        } header: {
            Text("Expected price")
        } footer: {
            Text("What you expect to pay. The Wishlist's total card sums only the items with a price entered.")
        }
    }

    private var targetSection: some View {
        Section {
            Toggle(isOn: $hasTarget) {
                Text("I know roughly how much I need")
            }
            if hasTarget {
                HStack {
                    Text("Wanted")
                    Spacer()
                    TextField("0", text: $targetText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
                Picker("Unit", selection: $targetUnit) {
                    ForEach(AmountUnit.allCases) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
            }
        } footer: {
            Text("Optional — the amount you're aiming to buy. The stash entry starts as a fresh full skein in this unit and you can adjust it when you move the yarn in.")
        }
    }

    // MARK: Actions

    private func populate() {
        guard !loadedExisting, let item = existing else {
            loadedExisting = true
            return
        }
        name = item.name
        weight = item.weight
        customWeight = item.customWeight
        fiber = item.fiber
        colorPresetName = item.colorName
        shopURL = item.shopURL
        if let amount = item.targetAmount {
            hasTarget = true
            targetText = YarnEntry.formatAmount(amount)
            targetUnit = item.targetUnit
        }
        if let price = item.expectedPrice {
            priceText = String(format: "%.2f", price)
        } else {
            priceText = ""
        }
        currencySymbol = item.currencySymbol ?? "$"
        loadedExisting = true
    }

    private func save() {
        var item = existing ?? WishlistItem()
        item.name = name.trimmingCharacters(in: .whitespaces)
        item.weight = weight
        item.customWeight = customWeight
        item.fiber = fiber.trimmingCharacters(in: .whitespaces)
        item.colorName = colorPresetName
        item.shopURL = shopURL.trimmingCharacters(in: .whitespaces)
        item.targetAmount = targetValue
        item.targetUnit = targetUnit
        let trimmedPrice = priceText.trimmingCharacters(in: .whitespaces)
        if let value = Double(trimmedPrice.replacingOccurrences(of: ",", with: ".")), value >= 0 {
            item.expectedPrice = value
            item.currencySymbol = currencySymbol
        } else {
            item.expectedPrice = nil
            item.currencySymbol = nil
        }

        if existing == nil {
            store.addWishlistItem(item)
        } else {
            store.updateWishlistItem(item)
        }
        dismiss()
    }
}

#Preview {
    WishlistView(store: StashStore())
}