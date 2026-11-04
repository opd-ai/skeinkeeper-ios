//
 //  NeedlesHooksView.swift
 //  Untitled3
 //

 import SwiftUI

 struct NeedlesHooksView: View {
    @ObservedObject var store: StashStore
    @State private var filter: Filter = .all
    @State private var showAdd = false

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All"
        case needles = "Needles"
        case hooks = "Hooks"
        case inUse = "In use"

        var id: String { rawValue }
    }

    private var filteredTools: [ToolItem] {
        store.tools.filter { tool in
            switch filter {
            case .all: return true
            case .needles: return tool.kind != .hook
            case .hooks: return tool.kind == .hook
            case .inUse: return tool.isInUse
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                summaryCard

                if !store.tools.isEmpty {
                    Picker("Filter", selection: $filter) {
                        ForEach(Filter.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if store.tools.isEmpty {
                    emptyState
                } else if filteredTools.isEmpty {
                    noMatches
                } else {
                    VStack(spacing: 10) {
                        ForEach(filteredTools) { tool in
                            ToolRowView(tool: tool, store: store)
                        }
                    }
                }

                Text("Sizes come from what you enter — nothing here is automatic.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Needles & hooks")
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
                .accessibilityLabel("Add needle or hook")
            }
        }
        .sheet(isPresented: $showAdd) {
            ToolEditView(store: store, existing: nil)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Needles & hooks")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("What you own, and what you're missing")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Summary

    private var summaryCard: some View {
        let missing = store.missingToolSizes
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.tools.count)")
                        .font(.system(.title, design: .serif).weight(.bold))
                        .foregroundStyle(Theme.ink)
                    Text("tools in the case")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.tools.filter(\.isInUse).count)")
                        .font(.system(.title, design: .serif).weight(.bold))
                        .foregroundStyle(Theme.terracotta)
                    Text("in use right now")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }

            if !missing.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Missing for your projects")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.terracotta)
                    ForEach(missing, id: \.project.id) { item in
                        HStack(spacing: 8) {
                            Text(item.size)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Theme.terracottaSoft))
                                .foregroundStyle(Theme.terracotta)
                            Text(item.project.name.isEmpty ? "Untitled project" : item.project.name)
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    // MARK: Empty states

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "circle.dotted")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Your needle case is empty")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Add the needles and hooks you own, mark them in use or free, and see which sizes your projects need that you don't have.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button {
                showAdd = true
            } label: {
                Label("Add a tool", systemImage: "plus")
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
        .padding(.top, 4)
    }

    private var noMatches: some View {
        Text("Nothing matches this filter.")
            .font(.subheadline)
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
            .padding(.top, 4)
    }
}

// MARK: - Row

struct ToolRowView: View {
    let tool: ToolItem
    @ObservedObject var store: StashStore
    @State private var showEdit = false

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

            Spacer(minLength: 8)

            Button {
                store.setToolInUse(tool, isInUse: !tool.isInUse)
            } label: {
                Text(tool.isInUse ? "In use" : "Free")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(tool.isInUse ? Theme.terracottaSoft : Theme.tealSoft))
                    .foregroundStyle(tool.isInUse ? Theme.terracotta : Theme.teal)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tool.isInUse ? "Mark free" : "Mark in use")
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        .contextMenu {
            Button {
                showEdit = true
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                store.deleteTool(tool)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .sheet(isPresented: $showEdit) {
            ToolEditView(store: store, existing: tool)
        }
    }
}

// MARK: - Icon

struct ToolIcon: View {
    let kind: ToolItem.Kind

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.tealSoft)
                .frame(width: 34, height: 34)

            if kind == .hook {
                VStack(spacing: 0) {
                    Circle()
                        .strokeBorder(Theme.teal, lineWidth: 2)
                        .frame(width: 7, height: 7)
                        .offset(x: 1.5)
                    Capsule()
                        .fill(Theme.teal)
                        .frame(width: 2, height: 13)
                        .offset(y: -1)
                }
                .offset(y: 2)
            } else {
                Capsule()
                    .fill(Theme.teal)
                    .frame(width: 2.5, height: 19)
                    .rotationEffect(.degrees(30))
                    .offset(x: -2.5)
                Capsule()
                    .fill(Theme.teal)
                    .frame(width: 2.5, height: 19)
                    .rotationEffect(.degrees(-30))
                    .offset(x: 2.5)
            }
        }
    }
}

// MARK: - Create / edit tool

struct ToolEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let existing: ToolItem?

    @State private var sizeLabel = ""
    @State private var kind: ToolItem.Kind = .straight
    @State private var material = ""
    @State private var lengthText = ""
    @State private var isInUse = false
    @State private var loadedExisting = false

    private var lengthCm: Double? {
        let trimmed = lengthText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")),
              value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !sizeLabel.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tool") {
                    TextField("Size (e.g. 3.5 mm, US 7, 5.5)", text: $sizeLabel)
                    Picker("Type", selection: $kind) {
                        ForEach(ToolItem.Kind.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    TextField("Material (e.g. Birch, Steel)", text: $material)
                    HStack {
                        Text("Length (cm)")
                        Spacer()
                        TextField("Optional", text: $lengthText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                }
                Section {
                    Toggle("In use right now", isOn: $isInUse)
                } footer: {
                    Text("Mark a tool in use while a project is on the needles — free tools are ready for the next cast-on.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(existing == nil ? "New Tool" : "Edit Tool")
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
        guard !loadedExisting, let tool = existing else {
            loadedExisting = true
            return
        }
        sizeLabel = tool.sizeLabel
        kind = tool.kind
        material = tool.material
        if let length = tool.lengthCm {
            lengthText = YarnEntry.formatAmount(length)
        }
        isInUse = tool.isInUse
        loadedExisting = true
    }

    private func save() {
        var tool = existing ?? ToolItem()
        tool.sizeLabel = sizeLabel.trimmingCharacters(in: .whitespaces)
        tool.kind = kind
        tool.material = material.trimmingCharacters(in: .whitespaces)
        tool.lengthCm = lengthCm
        tool.isInUse = isInUse

        if existing == nil {
            store.addTool(tool)
        } else {
            store.updateTool(tool)
        }
        dismiss()
    }
}

#Preview {
    NavigationStack {
        NeedlesHooksView(store: StashStore())
    }
}