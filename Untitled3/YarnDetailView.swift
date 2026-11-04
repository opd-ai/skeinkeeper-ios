//
//  YarnDetailView.swift
//  Untitled3
//

import SwiftUI

struct YarnDetailView: View {
    let entryID: UUID
    @ObservedObject var store: StashStore

    @Environment(\.dismiss) private var dismiss
    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var showDestash = false
    @State private var selectedPhotoIndex = 0

    private var entry: YarnEntry? {
        store.entries.first { $0.id == entryID }
    }

    var body: some View {
        Group {
            if let entry {
                content(for: entry)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .sheet(isPresented: $showEdit) {
            if let entry {
                YarnEditView(store: store, existing: entry)
            }
        }
        .confirmationDialog(
            "Delete this yarn entry?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete entry", role: .destructive) {
                if let entry {
                    store.delete(entry)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the yarn and its photos from your stash. It can't be undone.")
        }
    }

    private func content(for entry: YarnEntry) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                photoCarousel(for: entry)
                titleBlock(for: entry)
                amountCard(for: entry)
                factsCard(for: entry)
                substitutionsCard(for: entry)
                if !entry.notes.isEmpty {
                    notesCard(for: entry)
                }
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle(entry.name.isEmpty ? "Yarn" : entry.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    store.setFavorite(entry.id, isFavorite: !entry.isFavorite)
                } label: {
                    Image(systemName: entry.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(entry.isFavorite ? Theme.terracotta : Theme.teal)
                }
                .accessibilityLabel(entry.isFavorite ? "Remove from favorites" : "Add to favorites")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        store.duplicateEntry(entry)
                    } label: {
                        Label("Add another skein", systemImage: "plus.square.on.square")
                    }
                    Button {
                        showEdit = true
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button {
                        showDestash = true
                    } label: {
                        Label("Destash…", systemImage: "shippingbox.and.arrow.backward")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.body)
                }
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
        .sheet(isPresented: $showDestash) {
            DestashView(entry: entry, store: store)
        }
    }

    // MARK: Sections

    private func photoCarousel(for entry: YarnEntry) -> some View {
        Group {
            if !entry.photoFiles.isEmpty {
                TabView(selection: $selectedPhotoIndex) {
                    ForEach(Array(entry.photoFiles.enumerated()), id: \.offset) { index, file in
                        PhotoThumb(store: store, fileName: file)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: entry.photoFiles.count > 1 ? .automatic : .never))
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
            }
        }
    }

    private func titleBlock(for entry: YarnEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if entry.isLeftover {
                    Text("Leftover")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.terracottaSoft))
                        .foregroundStyle(Theme.terracotta)
                }
                Text(entry.displayWeight)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
                if let lot = entry.dyeLot, !lot.isEmpty {
                    Text("Lot \(lot)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.terracottaSoft))
                        .foregroundStyle(Theme.terracotta)
                }
            }
            if !entry.fiber.isEmpty {
                Text(entry.fiber)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            if let brand = entry.brand, !brand.isEmpty {
                Label(brand, systemImage: "seal")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Label(Self.addedText(entry.dateAdded), systemImage: "calendar")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
            if let location = entry.location, !location.isEmpty {
                Label(location, systemImage: "shippingbox")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// How long the skein has been in the stash, from its add date.
    private static func addedText(_ date: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
        if days <= 0 { return "Added today" }
        if days == 1 { return "Added yesterday" }
        return "Added \(days) days ago"
    }

    private func amountCard(for entry: YarnEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Approximately remaining")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(entry.formattedAmount)")
                    .font(.system(size: 40, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.ink)
                Text(entry.unit.rawValue)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.teal)
                Spacer()
                if entry.unit.family == .weight {
                    let kg = entry.unit.convert(entry.amount, to: .grams) / 1000
                    Text(String(format: "%.2f kg", kg))
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                } else {
                    let yd = entry.unit.convert(entry.amount, to: .yards)
                    Text(String(format: "≈ %.0f yd", yd))
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
            }
            Text("Based on what you entered — an estimate, not a measurement.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)

            let reserved = store.reservedAmount(for: entry)
            if reserved > 0.001 {
                Divider()
                    .padding(.vertical, 6)
                HStack {
                    Text("Reserved for projects")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("≈ \(YarnEntry.formatAmount(reserved)) \(entry.unit.rawValue)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.terracotta)
                }
                HStack {
                    Text("Available")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                    Spacer()
                    Text("≈ \(YarnEntry.formatAmount(store.availableAmount(for: entry))) \(entry.unit.rawValue)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.teal)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private func factsCard(for entry: YarnEntry) -> some View {
        VStack(spacing: 0) {
            factRow("Weight", value: entry.displayWeight)
            Divider()
            factRow("Fiber", value: entry.fiber.isEmpty ? "Not set" : entry.fiber)
            if let lot = entry.dyeLot, !lot.isEmpty {
                Divider()
                factRow("Dye lot", value: lot)
            }
            if let care = entry.careInstructions, !care.isEmpty {
                Divider()
                factRow("Care", value: care)
            }
            if let location = entry.location, !location.isEmpty {
                Divider()
                factRow("Location", value: location)
            }
            if let price = entry.formattedPrice {
                Divider()
                factRow("Price paid", value: price)
            }
            Divider()
            colorRow(for: entry)
            if !entry.photoFiles.isEmpty && entry.photoFiles.count > 1 {
                Divider()
                factRow("Photos", value: "\(entry.photoFiles.count)")
            }
        }
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private func factRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func colorRow(for entry: YarnEntry) -> some View {
        HStack {
            Text("Color")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            Spacer()
            HStack(spacing: 6) {
                Text("\(entry.colorName)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Circle()
                    .fill(entry.colorPreset?.color ?? Theme.muted)
                    .frame(width: 18, height: 18)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    /// A small 'Could substitute' list: same-weight stash entries whose
    /// fiber complements this one and whose available meters come close.
    private func substitutionsCard(for entry: YarnEntry) -> some View {
        let hints = SubstitutionHints.substitutes(for: entry, in: store)
        return Group {
            if !hints.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Could substitute")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    ForEach(hints) { hint in
                        NavigationLink {
                            YarnDetailView(entryID: hint.entry.id, store: store)
                        } label: {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(hint.entry.colorPreset?.color ?? Theme.muted)
                                    .frame(width: 12, height: 12)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(hint.entry.name.isEmpty ? "Untitled yarn" : hint.entry.name)
                                        .font(.subheadline)
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text(hint.reason)
                                        .font(.caption2)
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer(minLength: 8)
                                Text("≈ \(YardagePlanner.format(hint.availableMeters))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Theme.teal)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.muted.opacity(0.6))
                            }
                        }
                        .buttonStyle(.plain)
                        if hint.id != hints.last?.id {
                            Divider()
                        }
                    }
                    Divider()
                    Text("Estimates depend entirely on the amounts you entered and typical yarn averages — not a guarantee.")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
            }
        }
    }

    private func notesCard(for entry: YarnEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            Text(entry.notes)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }
}

#Preview {
    NavigationStack {
        YarnDetailView(entryID: UUID(), store: StashStore())
    }
}