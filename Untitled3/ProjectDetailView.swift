//
//  ProjectDetailView.swift
//  Untitled3
//

import SwiftUI

struct ProjectDetailView: View {
    let projectID: UUID
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @Environment(\.dismiss) private var dismiss
    @State private var showReserve = false
    @State private var showFinish = false
    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var remakeProjectID: UUID?

    private var project: Project? {
        store.projects.first { $0.id == projectID }
    }

    var body: some View {
        Group {
            if let project {
                content(for: project)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .sheet(isPresented: $showReserve) {
            if let project {
                ReserveYarnView(store: store, project: project)
            }
        }
        .sheet(isPresented: $showFinish) {
            if let project {
                FinishProjectView(store: store, project: project)
            }
        }
        .sheet(isPresented: $showEdit) {
            if let project {
                ProjectEditView(store: store, existing: project)
            }
        }
        .confirmationDialog(
            "Delete this project?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete project", role: .destructive) {
                if let project {
                    store.deleteProject(project)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reserved yarn is released back to your stash. The stash itself isn't changed.")
        }
    }

    private func content(for project: Project) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard(for: project)
                planningSection(for: project)
                stripingPlannerLink(for: project)
                gallerySection(for: project)
                reservedSection(for: project)
                if !project.isFinished {
                    YardagePlannerSection(store: store, project: project)
                    actionButtons(for: project)
                }
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle(project.name.isEmpty ? "Project" : project.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEdit = true
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    if project.isFinished {
                        Button {
                            remakeProjectID = store.knitAgain(project).id
                        } label: {
                            Label("Knit it again", systemImage: "arrow.clockwise")
                        }
                    }
                    if project.isFinished, !project.isArchived {
                        Button {
                            store.archiveProject(project)
                        } label: {
                            Label("Archive", systemImage: "archivebox")
                        }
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
        .navigationDestination(item: $remakeProjectID) { id in
            ProjectDetailView(projectID: id, store: store)
        }
    }

    // MARK: Sections

    private func headerCard(for project: Project) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if project.isFinished {
                    Label("Finished", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                }
                Text(project.craft.rawValue)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
                if project.isGift {
                    HStack(spacing: 4) {
                        Image(systemName: "gift.fill")
                        if let caption = project.giftCaption {
                            Text(caption)
                                .lineLimit(1)
                        }
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.terracottaSoft))
                    .foregroundStyle(Theme.terracotta)
                }
            }

            if let savedDeadline = project.deadline {
                if project.isFinished {
                    Label("Deadline \(Project.deadlineDateFormatter.string(from: savedDeadline))", systemImage: "calendar")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                } else if let caption = project.deadlineCaption {
                    Label(caption.text, systemImage: caption.overdue ? "calendar.badge.exclamationmark" : "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(caption.overdue ? Theme.terracotta : Theme.teal)
                }
            }

            if let bench = project.benchTimeCaption {
                Label(bench, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            } else if let castOnAgo = project.castOnAgoCaption {
                Label(castOnAgo, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }

            if !project.isFinished, let progress = project.progressPercent {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Progress")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.muted)
                        Spacer()
                        Text("\(Int(progress))%")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.teal)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.tealSoft)
                            Capsule()
                                .fill(Theme.teal)
                                .frame(width: geo.size.width * min(1, max(0, progress) / 100))
                        }
                    }
                    .frame(height: 4)
                }
            }

            if let target = project.targetAmount {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Target: ≈ \(YarnEntry.formatAmount(target)) \(project.targetUnit.rawValue)")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    progress(for: project, target: target, unit: project.targetUnit)
                    Text("Estimates depend on the data you enter and your gauge.")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
            } else if !project.isFinished {
                Text("No target set — reserve yarn as you plan.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private func planningSection(for project: Project) -> some View {
        let needle = project.needleSize?.trimmingCharacters(in: .whitespaces) ?? ""
        let notes = project.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let link = project.patternURL?.trimmingCharacters(in: .whitespaces) ?? ""
        return Group {
            if !needle.isEmpty || !notes.isEmpty || !link.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Planning")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)

                    VStack(spacing: 0) {
                        if !needle.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "ruler")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.teal)
                                Text("\(project.craft == .crochet ? "Hook" : "Needles"): \(needle)")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                        }

                        if !link.isEmpty {
                            if !needle.isEmpty { Divider().padding(.leading, 14) }
                            patternLinkRow(link)
                        }

                        if !notes.isEmpty {
                            if !needle.isEmpty || !link.isEmpty { Divider().padding(.leading, 14) }
                            VStack(alignment: .leading, spacing: 5) {
                                Label("Notes", systemImage: "text.justify.left")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.muted)
                                Text(notes)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.ink)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
                }
            }
        }
    }

    private func stripingPlannerLink(for project: Project) -> some View {
        NavigationLink {
            StripingPlannerView(projectID: project.id, store: store)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "paintpalette")
                    .font(.title3)
                    .foregroundStyle(Theme.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Striping planner")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Stack color bands for colorwork")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                if !pro.isPro {
                    ProRibbon()
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func gallerySection(for project: Project) -> some View {
        let photos = project.photoFiles ?? []
        return Group {
            if !photos.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Photos")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(photos, id: \.self) { file in
                            PhotoThumb(store: store, fileName: file)
                                .frame(height: 96)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
                }
            }
        }
    }

    private func patternLinkRow(_ link: String) -> some View {
        Group {
            if let url = Self.patternDestination(for: link) {
                Link(destination: url) {
                    HStack(spacing: 10) {
                        Image(systemName: "safari")
                            .font(.subheadline)
                            .foregroundStyle(Theme.teal)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pattern link")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.ink)
                            Text(link)
                                .font(.caption2)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "link")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    Text(link)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }
        }
    }

    private static func patternDestination(for link: String) -> URL? {
        var trimmed = link
        let lower = trimmed.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }
        guard let url = URL(string: trimmed), url.host() != nil else { return nil }
        return url
    }

    private func progress(for project: Project, target: Double, unit: AmountUnit) -> some View {
        let reservedBase = project.reservations
            .filter { $0.unit.family == unit.family }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
        let fraction = min(1, reservedBase / (target * unit.factorToBase))
        return VStack(alignment: .leading, spacing: 4) {
            ProgressView(value: fraction)
                .tint(Theme.terracotta)
            Text(String(format: "%.0f%% reserved", fraction * 100))
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private func reservedSection(for project: Project) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(project.isFinished ? "Yarn used" : "Reserved yarn")
                .font(.headline)
                .foregroundStyle(Theme.ink)

            if project.reservations.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: project.isFinished ? "scissors" : "tray")
                        .font(.title3)
                        .foregroundStyle(Theme.muted)
                    Text(project.isFinished
                         ? "This project finished without recorded yarn use."
                         : "Nothing reserved yet — pick skeins or leftovers from your stash.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(project.reservations.enumerated()), id: \.element.id) { index, reservation in
                        if index > 0 { Divider().padding(.leading, 14) }
                        reservationRow(reservation)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }
        }
    }

    private func reservationRow(_ reservation: Reservation) -> some View {
        HStack(spacing: 10) {
            if let entry = store.entry(id: reservation.entryID) {
                Circle()
                    .fill(entry.colorPreset?.color ?? Theme.muted)
                    .frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text("\(entry.displayWeight) · \(entry.fiber.isEmpty ? "fiber not set" : entry.fiber)")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Spacer()
                Text("≈ \(YarnEntry.formatAmount(reservation.amount)) \(reservation.unit.rawValue)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
                if project?.isFinished == false {
                    Button {
                        if let project {
                            store.releaseReservation(reservation.id, from: project.id)
                        }
                    } label: {
                        Image(systemName: "minus.circle")
                            .font(.body)
                            .foregroundStyle(Theme.muted)
                    }
                    .accessibilityLabel("Release this yarn back to the stash")
                }
            } else {
                Image(systemName: "questionmark.circle")
                    .foregroundStyle(Theme.muted)
                Text("Yarn removed from stash")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text("≈ \(YarnEntry.formatAmount(reservation.amount)) \(reservation.unit.rawValue)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func actionButtons(for project: Project) -> some View {
        VStack(spacing: 10) {
            Button {
                showReserve = true
            } label: {
                Label("Reserve yarn", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Theme.teal))
                    .foregroundStyle(.white)
            }

            Button {
                showFinish = true
            } label: {
                Label("Mark finished", systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().strokeBorder(Theme.teal, lineWidth: 1.5))
                    .foregroundStyle(Theme.teal)
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Reserve yarn sheet

struct ReserveYarnView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let project: Project

    @State private var selectedEntryID: UUID?
    @State private var amountText = ""
    @State private var unit: AmountUnit = .grams

    private var reservable: [YarnEntry] {
        store.entries
            .sorted { $0.dateAdded > $1.dateAdded }
            .filter { store.availableAmount(for: $0) > 0.001 }
    }

    private var selectedEntry: YarnEntry? {
        selectedEntryID.flatMap { store.entry(id: $0) }
    }

    private var chosenAmount: Double? {
        let trimmed = amountText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")) else {
            return nil
        }
        return value > 0 ? value : nil
    }

    var body: some View {
        NavigationStack {
            List {
                if reservable.isEmpty {
                    Section {
                        Text("Every skein is either reserved or out of yarn — add yarn or release a reservation to keep going.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                    }
                } else {
                    Section {
                        ForEach(reservable) { entry in
                            Button {
                                select(entry)
                            } label: {
                                reservableRow(entry)
                            }
                            .foregroundStyle(Theme.ink)
                        }
                    } header: {
                        Text("Stash with available yarn")
                    }

                    if let entry = selectedEntry {
                        Section("Reserve from \(entry.name.isEmpty ? "this yarn" : entry.name)") {
                            HStack {
                                Text("Amount")
                                Spacer()
                                TextField("0", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 90)
                                Text(unit.rawValue)
                                    .foregroundStyle(Theme.muted)
                            }
                            Picker("Unit", selection: $unit) {
                                ForEach(AmountUnit.allCases.filter { $0.family == entry.unit.family }) { unit in
                                    Text(unit.rawValue).tag(unit)
                                }
                            }
                            .pickerStyle(.segmented)

                            Text("Available: ≈ \(YarnEntry.formatAmount(store.availableAmount(for: entry))) \(entry.unit.rawValue)")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)

                            Button {
                                reserve(from: entry)
                            } label: {
                                Text("Reserve")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .disabled(chosenAmount == nil)
                        }
                    }
                }
            }
            .navigationTitle("Reserve Yarn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    private func reservableRow(_ entry: YarnEntry) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(entry.colorPreset?.color ?? Theme.muted)
                .frame(width: 14, height: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text("\(entry.displayWeight) · \(entry.fiber.isEmpty ? "fiber not set" : entry.fiber)")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer()
            if selectedEntryID == entry.id {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.teal)
            }
            Text("≈ \(YarnEntry.formatAmount(store.availableAmount(for: entry))) \(entry.unit.rawValue)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.teal)
        }
    }

    private func select(_ entry: YarnEntry) {
        selectedEntryID = entry.id
        unit = entry.unit
        amountText = YarnEntry.formatAmount(store.availableAmount(for: entry))
    }

    private func reserve(from entry: YarnEntry) {
        guard let amount = chosenAmount else { return }
        store.reserve(projectID: project.id, entryID: entry.id, amount: amount, unit: unit)
        selectedEntryID = nil
        amountText = ""
    }
}

// MARK: - Finish project sheet

struct FinishProjectView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let project: Project

    @State private var usedTexts: [UUID: String] = [:]
    @State private var loaded = false

    private var canSave: Bool {
        project.reservations.allSatisfy { reservation in
            let text = usedTexts[reservation.id] ?? ""
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return true }
            guard let value = Double(text.replacingOccurrences(of: ",", with: ".")) else { return false }
            return value >= 0 && value <= reservation.amount + 0.001
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(project.reservations) { reservation in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.entry(id: reservation.entryID)?.name ?? "Yarn removed from stash")
                                    .font(.subheadline.weight(.medium))
                                Text("Reserved ≈ \(YarnEntry.formatAmount(reservation.amount)) \(reservation.unit.rawValue)")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            TextField("Used", text: binding(for: reservation))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                            Text(reservation.unit.rawValue)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                } header: {
                    Text("How much yarn did you use?")
                } footer: {
                    Text("Used amounts are subtracted from your stash; anything not used stays as a leftover. Estimates depend on the data you enter and your gauge.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle("Finish Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Finish") { finish() }
                        .font(.body.weight(.semibold))
                        .disabled(!canSave)
                }
            }
            .onAppear { populate() }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    private func binding(for reservation: Reservation) -> Binding<String> {
        Binding(
            get: { usedTexts[reservation.id] ?? "" },
            set: { usedTexts[reservation.id] = $0 }
        )
    }

    private func populate() {
        guard !loaded else { return }
        for reservation in project.reservations {
            usedTexts[reservation.id] = YarnEntry.formatAmount(reservation.amount)
        }
        loaded = true
    }

    private func finish() {
        var used: [UUID: Double] = [:]
        for reservation in project.reservations {
            let text = (usedTexts[reservation.id] ?? "").trimmingCharacters(in: .whitespaces)
            if text.isEmpty {
                used[reservation.id] = 0
            } else {
                used[reservation.id] = Double(text.replacingOccurrences(of: ",", with: ".")) ?? reservation.amount
            }
        }
        store.finishProject(project, usedAmounts: used)
        dismiss()
    }
}

#Preview {
    NavigationStack {
        ProjectDetailView(projectID: UUID(), store: StashStore())
            .environmentObject(ProManager())
    }
}