//
//  ProjectsView.swift
//  Untitled3
//

import SwiftUI
import PhotosUI

struct ProjectsView: View {
    @ObservedObject var store: StashStore
    @State private var showAdd = false

    private var activeProjects: [Project] {
        store.projects.filter { !$0.isFinished && !$0.isArchived }
    }

    private var finishedProjects: [Project] {
        store.projects.filter { $0.isFinished && !$0.isArchived }
    }

    private var archivedProjects: [Project] {
        store.archivedProjects
    }

    @State private var showArchived = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if store.projects.isEmpty {
                        emptyProjects
                    } else {
                        if !activeProjects.isEmpty {
                            projectSection(title: "In progress", projects: activeProjects)
                        }
                        if !finishedProjects.isEmpty {
                            projectSection(title: "Finished", projects: finishedProjects)
                        }
                        archivedSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(Theme.cream.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        WIPDashboardView(store: store)
                    } label: {
                        Image(systemName: "clipboard")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("WIP dashboard")
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        RowCounterView(store: store)
                    } label: {
                        Image(systemName: "number.square")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Row counter")
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        NeedlesHooksView(store: store)
                    } label: {
                        Image(systemName: "circle.dotted")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Needles and hooks")
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        PatternQueueView(store: store)
                    } label: {
                        Image(systemName: "bookmark")
                            .foregroundStyle(Theme.teal)
                    }
                    .accessibilityLabel("Pattern queue")
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        FinishedGalleryView(store: store)
                    } label: {
                        Image(systemName: "photo.on.rectangle.angled")
                            .foregroundStyle(Theme.terracotta)
                    }
                    .accessibilityLabel("Finished gallery")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Theme.terracotta)
                    }
                    .accessibilityLabel("Add project")
                }
            }
            .sheet(isPresented: $showAdd) {
                ProjectEditView(store: store, existing: nil)
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Projects")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("\(activeProjects.count) in progress · \(finishedProjects.count) finished")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func projectSection(title: String, projects: [Project]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)
            VStack(spacing: 10) {
                ForEach(projects) { project in
                    NavigationLink {
                        ProjectDetailView(projectID: project.id, store: store)
                    } label: {
                        ProjectRowView(project: project, store: store)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var archivedSection: some View {
        if !archivedProjects.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $showArchived.animation(.snappy)) {
                    HStack(spacing: 8) {
                        Image(systemName: "archivebox")
                            .foregroundStyle(Theme.teal)
                        Text("Archived (\(archivedProjects.count))")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)

                if showArchived {
                    Text("Archived projects stay out of your Projects list, WIP dashboard and finished gallery totals until you restore them.")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                    VStack(spacing: 10) {
                        ForEach(archivedProjects) { project in
                            HStack(spacing: 10) {
                                NavigationLink {
                                    ProjectDetailView(projectID: project.id, store: store)
                                } label: {
                                    ProjectRowView(project: project, store: store)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    store.restoreProject(project)
                                } label: {
                                    Image(systemName: "tray.and.arrow.up")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(width: 38, height: 38)
                                        .background(Circle().fill(Theme.tealSoft))
                                        .foregroundStyle(Theme.teal)
                                }
                                .accessibilityLabel("Restore \(project.name.isEmpty ? "project" : project.name)")
                            }
                        }
                    }
                }
            }
        }
    }

    private var emptyProjects: some View {
        VStack(spacing: 14) {
            Image(systemName: "checklist")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Plan your next project")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Create a project, reserve the yarn you'll use, and mark it finished when you're done — the yarn you used is subtracted from your stash.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button {
                showAdd = true
            } label: {
                Label("New project", systemImage: "plus")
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
}

// MARK: - Row

struct ProjectRowView: View {
    let project: Project
    @ObservedObject var store: StashStore

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 12) {
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer()
                if project.isFinished {
                    Text("Done")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                } else if !project.reservations.isEmpty {
                    Text("\(project.reservations.count) reserved")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.terracottaSoft))
                        .foregroundStyle(Theme.terracotta)
                }
                if project.isFinished, let savedDeadline = project.deadline {
                    Text(Project.deadlineDateFormatter.string(from: savedDeadline))
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                } else if let caption = project.deadlineCaption {
                    HStack(spacing: 4) {
                        if project.deadlineReminderDays != nil {
                            Image(systemName: "bell.fill")
                                .font(.caption2)
                                .accessibilityLabel("Deadline reminder armed")
                        }
                        Text(caption.text)
                    }
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(caption.overdue ? Theme.terracottaSoft : Theme.tealSoft))
                    .foregroundStyle(caption.overdue ? Theme.terracotta : Theme.teal)
                }
                if project.isGift {
                    HStack(spacing: 4) {
                        Image(systemName: "gift.fill")
                        if let caption = project.giftCaption {
                            Text(caption)
                                .lineLimit(1)
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.terracottaSoft))
                    .foregroundStyle(Theme.terracotta)
                }
                Text(project.craft.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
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
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

// MARK: - Create / edit project

struct ProjectEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let existing: Project?

    @State private var name = ""
    @State private var craft: Craft = .knit
    @State private var targetText = ""
    @State private var targetUnit: AmountUnit = .meters
    @State private var needleSize = ""
    @State private var patternLink = ""
    @State private var notes = ""
    @State private var progressTracked = false
    @State private var progressPercent: Double = 0
    @State private var deadlineOn = false
    @State private var deadline = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var reminderOn = false
    @State private var reminderDays = 3
    @State private var castOnOn = false
    @State private var castOnDate = Date()
    @State private var giftOn = false
    @State private var giftRecipient = ""
    @State private var giftOccasion = ""
    @State private var photoFiles: [String] = []
    @State private var removedPhotoFiles: [String] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var loadedExisting = false

    private var targetValue: Double? {
        let trimmed = targetText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")), value > 0 else {
            return nil
        }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Project") {
                    TextField("Project name (e.g. Stripey socks)", text: $name)
                    Picker("Craft", selection: $craft) {
                        ForEach(Craft.allCases) { craft in
                            Text(craft.rawValue).tag(craft)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    HStack {
                        Text("Target")
                        Spacer()
                        TextField("Optional", text: $targetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                    Picker("Target unit", selection: $targetUnit) {
                        ForEach(AmountUnit.allCases) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Estimates depend on the data you enter and your gauge — a target is a guide, not a guarantee.")
                }
                Section {
                    TextField("Needle or hook size (e.g. 3.5 mm)", text: $needleSize)
                    TextField("Pattern link (URL)", text: $patternLink)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Notes — swatch results, pattern tweaks, where you left off...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("Planning details")
                } footer: {
                    Text("Optional — keep needle or hook size, notes and the pattern link with the project.")
                }
                giftSection
                progressSection
                deadlineSection
                castOnSection
                photoSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.cream)
            .navigationTitle(existing == nil ? "New Project" : "Edit Project")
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
            .onChange(of: pickerItems) { _, newItems in
                handlePickedPhotos(newItems)
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Progress & photos

    private var giftSection: some View {
        Section {
            Toggle("This is a gift", isOn: $giftOn.animation(.snappy))
            if giftOn {
                TextField("Recipient (e.g. Mum)", text: $giftRecipient)
                TextField("Occasion (e.g. birthday)", text: $giftOccasion)
            }
        } header: {
            Text("Gift")
        } footer: {
            Text(giftOn
                 ? "The recipient shows as a bow badge on the project card and in the finished gallery's Gifts section, and deadline reminders mention the occasion."
                 : "Turn on to plan a gift — the recipient and occasion show on the project card, in the finished gallery, and in deadline reminders.")
        }
    }

    private var progressSection: some View {
        Section {
            Toggle("Track progress", isOn: $progressTracked.animation(.snappy))
            if progressTracked {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("How far along")
                        Spacer()
                        Text("\(Int(progressPercent))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.teal)
                    }
                    Slider(value: $progressPercent, in: 0...100, step: 1)
                }
            }
        } header: {
            Text("Progress")
        } footer: {
            Text(progressTracked
                 ? "Slide to how far along the project is — a teal bar shows on the project card."
                 : "Turn on to track how far along the project is with a slider.")
        }
    }

    private var deadlineSection: some View {
        Section {
            Toggle("Set a deadline", isOn: $deadlineOn.animation(.snappy))
            if deadlineOn {
                DatePicker("Deadline", selection: $deadline, displayedComponents: .date)
                Toggle(isOn: $reminderOn.animation(.snappy)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Remind me ahead of it")
                        Text("A local notification a few days before the deadline.")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                }
                if reminderOn {
                    Picker("Days before", selection: $reminderDays) {
                        ForEach(StashStore.deadlineReminderChoices, id: \.self) { days in
                            Text("\(days) \(days == 1 ? "day" : "days") before").tag(days)
                        }
                    }
                }
            }
        } header: {
            Text("Deadline")
        } footer: {
            Text(deadlineOn
                 ? (reminderOn
                    ? "Counts down on the project card. A reminder fires in the morning \(reminderDays) \(reminderDays == 1 ? "day" : "days") before the deadline."
                    : "The project card counts down the days left and flags the deadline when it passes.")
                 : "Turn on to set a target date and see a countdown on the project card.")
        }
    }

    private var castOnSection: some View {
        Section {
            Toggle("Cast on date", isOn: $castOnOn.animation(.snappy))
            if castOnOn {
                DatePicker("Cast on", selection: $castOnDate, displayedComponents: .date)
            }
        } header: {
            Text("Cast on")
        } footer: {
            Text(castOnOn
                 ? "Recorded when you first reserved yarn — finished projects show how long this one was on the needles."
                 : "Set automatically the first time you reserve yarn. Finished projects show how long they were on the needles.")
        }
    }

    private var photoSection: some View {
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                ForEach(photoFiles, id: \.self) { file in
                    PhotoThumb(store: store, fileName: file)
                        .frame(height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                removePhoto(file)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.body)
                                    .foregroundStyle(.white, .black.opacity(0.55))
                            }
                            .padding(4)
                        }
                }

                PhotosPicker(selection: $pickerItems, maxSelectionCount: 6, matching: .images) {
                    VStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.title3)
                        Text("Add")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(Theme.teal)
                    .frame(height: 72)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Theme.tealSoft)
                    )
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Photos")
        } footer: {
            Text("Work-in-progress shots, the finished piece, swatches — pick them from your photo library.")
        }
    }

    private func handlePickedPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        Task {
            var newFiles: [String] = []
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let file = store.savePhotoData(data) {
                    newFiles.append(file)
                }
            }
            photoFiles.append(contentsOf: newFiles)
            pickerItems = []
        }
    }

    private func removePhoto(_ file: String) {
        photoFiles.removeAll { $0 == file }
        removedPhotoFiles.append(file)
    }

    private func populate() {
        guard !loadedExisting, let project = existing else {
            loadedExisting = true
            return
        }
        name = project.name
        craft = project.craft
        if let amount = project.targetAmount {
            targetText = YarnEntry.formatAmount(amount)
            targetUnit = project.targetUnit
        }
        needleSize = project.needleSize ?? ""
        patternLink = project.patternURL ?? ""
        notes = project.notes ?? ""
        if let progress = project.progressPercent {
            progressTracked = true
            progressPercent = min(100, max(0, progress))
        } else {
            progressTracked = false
            progressPercent = 0
        }
        photoFiles = project.photoFiles ?? []
        if let savedDeadline = project.deadline {
            deadlineOn = true
            deadline = savedDeadline
        } else {
            deadlineOn = false
        }
        if let savedReminderDays = project.deadlineReminderDays {
            reminderOn = true
            reminderDays = savedReminderDays
        } else {
            reminderOn = false
        }
        if let savedCastOn = project.castOnDate {
            castOnOn = true
            castOnDate = savedCastOn
        } else {
            castOnOn = false
        }
        giftOn = project.isGift
        giftRecipient = project.giftRecipient ?? ""
        giftOccasion = project.giftOccasion ?? ""
        loadedExisting = true
    }

    private func save() {
        var project = existing ?? Project()
        project.name = name.trimmingCharacters(in: .whitespaces)
        project.craft = craft
        project.targetAmount = targetValue
        project.targetUnit = targetUnit
        project.needleSize = needleSize.trimmingCharacters(in: .whitespaces)
        project.patternURL = patternLink.trimmingCharacters(in: .whitespaces)
        project.notes = notes
        project.progressPercent = progressTracked
            ? min(100, max(0, progressPercent))
            : nil
        project.photoFiles = photoFiles
        project.deadline = deadlineOn ? deadline : nil
        project.deadlineReminderDays = deadlineOn && reminderOn ? reminderDays : nil
        project.castOnDate = castOnOn ? castOnDate : nil
        project.isGift = giftOn
        let trimmedRecipient = giftRecipient.trimmingCharacters(in: .whitespaces)
        let trimmedOccasion = giftOccasion.trimmingCharacters(in: .whitespaces)
        project.giftRecipient = giftOn && !trimmedRecipient.isEmpty ? trimmedRecipient : nil
        project.giftOccasion = giftOn && !trimmedOccasion.isEmpty ? trimmedOccasion : nil
        if deadlineOn && reminderOn {
            store.requestReminderAuthorization()
        }

        if existing == nil {
            store.addProject(project)
        } else {
            removedPhotoFiles.forEach { store.deletePhotoFile($0) }
            store.updateProject(project)
        }
        dismiss()
    }
}

#Preview {
    ProjectsView(store: StashStore())
}