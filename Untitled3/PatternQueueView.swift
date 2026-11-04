//
//  PatternQueueView.swift
//  Untitled3
//

import SwiftUI

struct PatternQueueView: View {
    @ObservedObject var store: StashStore
    @State private var showAdd = false
    @State private var editTarget: QueueItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if store.queue.isEmpty {
                emptyState
            } else {
                queueList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Pattern queue")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.terracotta)
                }
                .accessibilityLabel("Add pattern to queue")
            }
        }
        .sheet(isPresented: $showAdd) {
            QueueEditView(store: store, existing: nil)
        }
        .sheet(item: $editTarget) { item in
            QueueEditView(store: store, existing: item)
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Cast on next")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(store.queue.isEmpty
                 ? "Patterns waiting in line"
                 : "\(store.queue.count) pattern\(store.queue.count == 1 ? "" : "s") waiting in line")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var queueList: some View {
        List {
            ForEach(Array(store.queue.enumerated()), id: \.element.id) { index, item in
                QueueRowView(
                    position: index + 1,
                    item: item,
                    entry: item.entryID.flatMap { store.entry(id: $0) },
                    store: store,
                    onEdit: { editTarget = item }
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 12))
            }
            .onMove(perform: store.moveQueueItems)

            Text("Links open in your browser — nothing is downloaded.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 24, trailing: 16))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bookmark")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Nothing queued yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Add a pattern to keep it handy — with its link, notes and the yarn you plan to use — and cast it on when you're ready.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button {
                showAdd = true
            } label: {
                Label("Add a pattern", systemImage: "plus")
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
        .padding(.horizontal, 16)
        .padding(.top, 24)
    }
}

// MARK: - Row

private struct QueueRowView: View {
    let position: Int
    let item: QueueItem
    let entry: YarnEntry?
    @ObservedObject var store: StashStore
    let onEdit: () -> Void

    private var hostText: String? {
        guard let url = item.patternURL?.trimmingCharacters(in: .whitespaces),
              !url.isEmpty else { return nil }
        return URL(string: url)?.host ?? url
    }

    /// One or two stash yarns that would suit this pattern's planned yarn.
    private var stashMatches: [SubstitutionHint] {
        guard let entry else { return [] }
        return SubstitutionHints.matches(forPlannedYarn: entry, in: store)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Text("\(position)")
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.teal)
                    .frame(width: 30, alignment: .center)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name.isEmpty ? "Untitled pattern" : item.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        if let host = hostText {
                            Label(host, systemImage: "link")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                        if let entry {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(entry.colorPreset?.color ?? Theme.muted)
                                    .frame(width: 10, height: 10)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                Button {
                    store.castOnQueueItem(item)
                } label: {
                    Text("Cast on")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.teal))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }

            if !stashMatches.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Could use from your stash")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)

                    ForEach(stashMatches) { hint in
                        NavigationLink {
                            YarnDetailView(entryID: hint.entry.id, store: store)
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(hint.entry.colorPreset?.color ?? Theme.muted)
                                    .frame(width: 10, height: 10)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: 1))

                                Text(hint.entry.name.isEmpty ? "Untitled yarn" : hint.entry.name)
                                    .font(.caption)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)

                                Spacer(minLength: 8)

                                Text(hint.reason)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)

                                Text("≈ \(YardagePlanner.format(hint.availableMeters))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Theme.teal)

                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.muted.opacity(0.6))
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Estimates depend on the amounts you entered.")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        .contextMenu {
            Button {
                onEdit()
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                store.deleteQueueItem(item)
            } label: {
                Label("Remove from queue", systemImage: "trash")
            }
        }
    }
}

// MARK: - Add / edit queued pattern

struct QueueEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let existing: QueueItem?

    @State private var name = ""
    @State private var patternURL = ""
    @State private var notes = ""
    @State private var entryID: UUID?
    @State private var loadedExisting = false

    private var sortedEntries: [YarnEntry] {
        store.entries.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Pattern") {
                    TextField("Pattern name (e.g. Harbour socks)", text: $name)
                    TextField("Pattern link (URL)", text: $patternURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("Notes") {
                    TextField("Optional — needles, gauge, planned tweaks...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section {
                    Picker("Planned yarn", selection: $entryID) {
                        Text("None").tag(UUID?.none)
                        ForEach(sortedEntries) { entry in
                            Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                                .tag(UUID?.some(entry.id))
                        }
                    }
                } header: {
                    Text("Planned yarn")
                } footer: {
                    Text("Optionally pick the stash entry you'll reserve for this pattern when you cast on.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(existing == nil ? "New Pattern" : "Edit Pattern")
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

    private func populate() {
        guard !loadedExisting, let item = existing else {
            loadedExisting = true
            return
        }
        name = item.name
        patternURL = item.patternURL ?? ""
        notes = item.notes ?? ""
        entryID = item.entryID
        loadedExisting = true
    }

    private func save() {
        var item = existing ?? QueueItem()
        item.name = name.trimmingCharacters(in: .whitespaces)
        let link = patternURL.trimmingCharacters(in: .whitespaces)
        item.patternURL = link.isEmpty ? nil : link
        let noteText = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        item.notes = noteText.isEmpty ? nil : noteText
        item.entryID = entryID

        if existing == nil {
            store.addQueueItem(item)
        } else {
            store.updateQueueItem(item)
        }
        dismiss()
    }
}

#Preview {
    NavigationStack {
        PatternQueueView(store: StashStore())
    }
}