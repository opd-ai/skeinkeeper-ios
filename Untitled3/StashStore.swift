//
//  StashStore.swift
//  Untitled3
//

import SwiftUI
import UIKit
import WidgetKit
import UserNotifications

@MainActor
final class StashStore: ObservableObject {
    @Published var entries: [YarnEntry] = []
    @Published var projects: [Project] = []
    @Published var wishlist: [WishlistItem] = []
    @Published var tools: [ToolItem] = []
    @Published var queue: [QueueItem] = []
    @Published var destashes: [DestashRecord] = []

    /// Whether deadline reminders send notifications (the countdown always works).
    @Published var deadlineRemindersEnabled: Bool {
        didSet {
            UserDefaults.standard.set(deadlineRemindersEnabled, forKey: Self.deadlineRemindersEnabledKey)
            syncDeadlineReminders()
        }
    }
    /// Whether low-yarn notifications are sent (the bell list always works).
    @Published var lowRemindersEnabled: Bool {
        didSet { UserDefaults.standard.set(lowRemindersEnabled, forKey: Self.lowEnabledKey) }
    }
    /// The app-wide default low threshold, as a percentage of a full skein.
    @Published var defaultLowThresholdPct: Double {
        didSet { UserDefaults.standard.set(defaultLowThresholdPct, forKey: Self.lowThresholdKey) }
    }
    /// The stash-down goal, a target total stash weight in kilograms.
    /// 0 means no goal is set.
    @Published var stashDownGoalKg: Double {
        didSet {
            UserDefaults.standard.set(stashDownGoalKg, forKey: Self.stashDownGoalKey)
            // The weekly nudge only exists while a goal is set, so a goal
            // change re-evaluates the scheduled Sunday notification.
            syncWeeklyNudge()
        }
    }
    /// Whether the weekly Sunday stash-down notification is armed.
    @Published var weeklyNudgeEnabled: Bool {
        didSet {
            UserDefaults.standard.set(weeklyNudgeEnabled, forKey: Self.weeklyNudgeEnabledKey)
            syncWeeklyNudge()
        }
    }

    private static let deadlineRemindersEnabledKey = "deadlineRemindersEnabled"
    private static let scheduledDeadlineIDsKey = "scheduledDeadlineReminderIDs"
    private static let lowEnabledKey = "lowRemindersEnabled"
    private static let lowThresholdKey = "lowReminderDefaultPct"
    private static let stashDownGoalKey = "stashDownGoalKg"
    private static let weeklyNudgeEnabledKey = "weeklyStashNudgeEnabled"

    /// Choices offered for the low-yarn threshold, in percent of a full skein.
    static let lowThresholdChoices: [Double] = [10, 15, 20, 25, 30, 40, 50]

    /// Choices offered for how many days before a deadline the reminder fires.
    static let deadlineReminderChoices: [Int] = [1, 2, 3, 5, 7, 14]

    private let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

    private var stashURL: URL {
        documents.appendingPathComponent("stash.json")
    }

    private var projectsURL: URL {
        documents.appendingPathComponent("projects.json")
    }

    private var wishlistURL: URL {
        documents.appendingPathComponent("wishlist.json")
    }

    private var toolsURL: URL {
        documents.appendingPathComponent("tools.json")
    }

    private var queueURL: URL {
        documents.appendingPathComponent("queue.json")
    }

    private var destashesURL: URL {
        documents.appendingPathComponent("destashes.json")
    }

    private var photoDirectory: URL {
        documents.appendingPathComponent("Photos", isDirectory: true)
    }

    init() {
        let deadlineEnabled = UserDefaults.standard.object(forKey: Self.deadlineRemindersEnabledKey) as? Bool ?? true
        let enabled = UserDefaults.standard.object(forKey: Self.lowEnabledKey) as? Bool ?? true
        let threshold = UserDefaults.standard.object(forKey: Self.lowThresholdKey) as? Double ?? 25
        let goal = UserDefaults.standard.object(forKey: Self.stashDownGoalKey) as? Double ?? 0
        let nudge = UserDefaults.standard.object(forKey: Self.weeklyNudgeEnabledKey) as? Bool ?? false
        _deadlineRemindersEnabled = Published(initialValue: deadlineEnabled)
        _lowRemindersEnabled = Published(initialValue: enabled)
        _defaultLowThresholdPct = Published(initialValue: threshold)
        _stashDownGoalKg = Published(initialValue: goal)
        _weeklyNudgeEnabled = Published(initialValue: nudge)
        load()
        loadProjects()
        loadWishlist()
        loadTools()
        loadQueue()
        loadDestashes()
        loadSyncMetadata()
        initializeSyncStamps()
        writeWidgetMirror()
        evaluateLowReminders()
        syncDeadlineReminders()
        syncWeeklyNudge()
    }

    // MARK: Persistence

    func load() {
        guard let data = try? Data(contentsOf: stashURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([YarnEntry].self, from: data) {
            entries = decoded
        }
    }

    func save() {
        stampEntryChanges()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: stashURL, options: .atomic)
        }
        writeWidgetMirror()
        WidgetCenter.shared.reloadAllTimelines()
        evaluateLowReminders()
        onDataChange?()
    }

    // MARK: Projects persistence

    func loadProjects() {
        guard let data = try? Data(contentsOf: projectsURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([Project].self, from: data) {
            projects = decoded
        }
    }

    func saveProjects() {
        stampProjectChanges()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(projects) {
            try? data.write(to: projectsURL, options: .atomic)
        }
        // Every project change (add, edit, finish, delete, restore) rebuilds
        // the scheduled deadline notifications from scratch.
        syncDeadlineReminders()
        // A finished project changes last week's usage, so the weekly
        // Sunday summary is rebuilt with fresh numbers too.
        syncWeeklyNudge()
        // Keep the Home Screen widgets current with project changes too,
        // since the next-deadline widget mirrors this data.
        writeWidgetMirror()
        WidgetCenter.shared.reloadAllTimelines()
        onDataChange?()
    }

    // MARK: Wishlist persistence

    func loadWishlist() {
        guard let data = try? Data(contentsOf: wishlistURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([WishlistItem].self, from: data) {
            wishlist = decoded
        }
    }

    func saveWishlist() {
        stampWishlistChanges()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(wishlist) {
            try? data.write(to: wishlistURL, options: .atomic)
        }
        onDataChange?()
    }

    func addWishlistItem(_ item: WishlistItem) {
        wishlist.insert(item, at: 0)
        saveWishlist()
    }

    func updateWishlistItem(_ item: WishlistItem) {
        if let index = wishlist.firstIndex(where: { $0.id == item.id }) {
            wishlist[index] = item
            saveWishlist()
        }
    }

    // MARK: Tools (needles & hooks)

    func loadTools() {
        guard let data = try? Data(contentsOf: toolsURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([ToolItem].self, from: data) {
            tools = decoded
        }
    }

    func saveTools() {
        stampToolChanges()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(tools) {
            try? data.write(to: toolsURL, options: .atomic)
        }
        onDataChange?()
    }

    func addTool(_ tool: ToolItem) {
        tools.insert(tool, at: 0)
        saveTools()
    }

    func updateTool(_ tool: ToolItem) {
        if let index = tools.firstIndex(where: { $0.id == tool.id }) {
            tools[index] = tool
            saveTools()
        }
    }

    func deleteTool(_ tool: ToolItem) {
        tools.removeAll { $0.id == tool.id }
        saveTools()
    }

    func setToolInUse(_ tool: ToolItem, isInUse: Bool) {
        if let index = tools.firstIndex(where: { $0.id == tool.id }) {
            tools[index].isInUse = isInUse
            saveTools()
        }
    }

    // MARK: Pattern queue

    func loadQueue() {
        guard let data = try? Data(contentsOf: queueURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([QueueItem].self, from: data) {
            queue = decoded
        }
    }

    func saveQueue() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(queue) {
            try? data.write(to: queueURL, options: .atomic)
        }
    }

    func addQueueItem(_ item: QueueItem) {
        queue.append(item)
        saveQueue()
    }

    func updateQueueItem(_ item: QueueItem) {
        if let index = queue.firstIndex(where: { $0.id == item.id }) {
            queue[index] = item
            saveQueue()
        }
    }

    func deleteQueueItem(_ item: QueueItem) {
        queue.removeAll { $0.id == item.id }
        saveQueue()
    }

    /// Reorders queue items after a drag, keeping the new order on disk.
    func moveQueueItems(from source: IndexSet, to destination: Int) {
        queue.move(fromOffsets: source, toOffset: destination)
        saveQueue()
    }

    /// Casts a queued pattern on: creates a new project pre-filled with its
    /// name and pattern link and removes it from the queue.
    @discardableResult
    func castOnQueueItem(_ item: QueueItem) -> Project {
        var project = Project()
        project.name = item.name
        project.patternURL = item.patternURL
        addProject(project)
        queue.removeAll { $0.id == item.id }
        saveQueue()
        return project
    }

    /// Normalises a size string for comparison: lowercase, no spaces, and
    /// without a leading "US" or trailing "mm", so "3.5 mm" and "3.5mm" match.
    static func normalizedSize(_ text: String) -> String {
        var size = text.lowercased().replacingOccurrences(of: " ", with: "")
        if size.hasSuffix("mm") { size = String(size.dropLast(2)) }
        if size.hasPrefix("us") { size = String(size.dropFirst(2)) }
        return size
    }

    /// Active projects that record a needle or hook size.
    var activeProjectToolSizes: [(project: Project, size: String)] {
        projects
            .filter { !$0.isFinished }
            .compactMap { project in
                guard let size = project.needleSize, !size.isEmpty else { return nil }
                return (project, size)
            }
    }

    /// Sizes asked for by active projects that have no matching tool in the
    /// case, one entry per distinct size.
    var missingToolSizes: [(size: String, project: Project)] {
        let owned = Set(tools.map { Self.normalizedSize($0.sizeLabel) })
        var seen = Set<String>()
        var result: [(size: String, project: Project)] = []
        for item in activeProjectToolSizes where !owned.contains(Self.normalizedSize(item.size)) {
            let key = Self.normalizedSize(item.size)
            if seen.insert(key).inserted {
                result.append((item.size, item.project))
            }
        }
        return result
    }

    func deleteWishlistItem(_ item: WishlistItem) {
        wishlist.removeAll { $0.id == item.id }
        saveWishlist()
    }

    /// Builds a draft stash entry from a wishlist item: name, weight, fiber and
    /// color carry over, the unit comes from the item's target quantity (grams
    /// when no target was set), and the amount starts as a fresh full skein.
    func makeStashEntry(from item: WishlistItem) -> YarnEntry {
        var entry = YarnEntry()
        entry.id = item.id
        entry.name = item.name
        entry.weight = item.weight
        entry.customWeight = item.customWeight
        entry.fiber = item.fiber
        entry.colorName = item.colorName
        entry.unit = item.targetUnit
        entry.amount = entry.freshSkeinAmount
        // The expected price carries over so the stash editor starts
        // prefilled with what the user expects to pay.
        entry.pricePaid = item.expectedPrice
        entry.currencySymbol = item.currencySymbol
        return entry
    }

    // MARK: Mutations

    func add(_ entry: YarnEntry) {
        entries.insert(entry, at: 0)
        save()
    }

    func update(_ entry: YarnEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
            save()
        }
    }

    func delete(_ entry: YarnEntry) {
        entries.removeAll { $0.id == entry.id }
        entry.photoFiles.forEach { deletePhotoFile($0) }
        save()
    }

    /// Promotes a leftover to a full stash entry (or back to a leftover).
    func setIsLeftover(_ entryID: UUID, isLeftover: Bool) {
        if let index = entries.firstIndex(where: { $0.id == entryID }) {
            entries[index].isLeftover = isLeftover
            save()
        }
    }

    /// Marks a stash entry as a favorite (or clears the mark).
    func setFavorite(_ entryID: UUID, isFavorite: Bool) {
        if let index = entries.firstIndex(where: { $0.id == entryID }) {
            entries[index].isFavorite = isFavorite
            save()
        }
    }

    /// Quick-add: duplicates an entry as a fresh skein. Weight, custom weight,
    /// fiber, color, unit, name, notes and the low threshold are carried over;
    /// the amount resets to a fresh full-skein quantity, the leftover flag and
    /// reminder bookkeeping clear, and photos are duplicated on disk so each
    /// entry owns its own copies.
    func duplicateEntry(_ entry: YarnEntry) {
        var copy = entry
        copy.id = UUID()
        copy.dateAdded = Date()
        copy.amount = entry.freshSkeinAmount
        copy.isLeftover = false
        copy.lowReminderFired = nil
        copy.lowReminderDismissed = nil
        copy.photoFiles = entry.photoFiles.compactMap { duplicatePhotoFile($0) }
        entries.insert(copy, at: 0)
        save()
    }

    private func duplicatePhotoFile(_ name: String) -> String? {
        let ext = (name as NSString).pathExtension
        let newName = UUID().uuidString + (ext.isEmpty ? "" : "." + ext)
        do {
            try FileManager.default.copyItem(
                at: photoDirectory.appendingPathComponent(name),
                to: photoDirectory.appendingPathComponent(newName)
            )
            return newName
        } catch {
            return nil
        }
    }

    // MARK: Destash

    func loadDestashes() {
        guard let data = try? Data(contentsOf: destashesURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([DestashRecord].self, from: data) {
            destashes = decoded
        }
    }

    func saveDestashes() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(destashes) {
            try? data.write(to: destashesURL, options: .atomic)
        }
        onDataChange?()
    }

    /// Records yarn leaving the stash without being knit. With no amount —
    /// or one covering the whole entry — the entry is removed entirely
    /// (photos included); with a smaller amount the entry stays, reduced.
    /// The destash is stored with its date for the Insights "Stash outs" card.
    func destash(_ entry: YarnEntry, reason: DestashReason, note: String?, amount: Double?) {
        let full = amount.map { $0 >= entry.amount - 0.001 } ?? true
        let leaving = full ? entry.amount : max(0, amount ?? 0)
        guard leaving > 0.001 else { return }

        let trimmedNote = (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let record = DestashRecord(
            entryID: entry.id,
            entryName: entry.name,
            colorName: entry.colorName,
            weight: entry.weight,
            reason: reason,
            note: trimmedNote.isEmpty ? nil : trimmedNote,
            amount: leaving,
            unit: entry.unit,
            date: Date()
        )

        destashes.insert(record, at: 0)
        saveDestashes()

        if full {
            entries.removeAll { $0.id == entry.id }
            entry.photoFiles.forEach { deletePhotoFile($0) }
            save()
        } else if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index].amount = max(0, entries[index].amount - leaving)
            save()
        }
    }

    // MARK: Collections

    /// Total stash weight in grams. Weight-unit entries convert directly;
    /// length-unit entries use the yarn weight's typical meters per 100 g.
    var totalStashGrams: Double {
        entries.reduce(0.0) { $0 + Self.stashGrams(of: $1) }
    }

    static func stashGrams(of entry: YarnEntry) -> Double {
        if entry.unit.family == .weight {
            return entry.amount * entry.unit.factorToBase
        }
        let meters = entry.amount * entry.unit.factorToBase
        return meters / entry.weight.metersPer100g * 100
    }

    /// The collection names currently in use, alphabetically.
    var collectionNames: [String] {
        var seen: Set<String> = []
        return entries
            .compactMap { entry -> String? in
                guard let name = entry.collectionName, !name.isEmpty else { return nil }
                return seen.insert(name).inserted ? name : nil
            }
            .sorted()
    }

    // MARK: Projects & reservations

    func entry(id: UUID) -> YarnEntry? {
        entries.first { $0.id == id }
    }

    func project(id: UUID) -> Project? {
        projects.first { $0.id == id }
    }

    func addProject(_ project: Project) {
        projects.insert(project, at: 0)
        saveProjects()
    }

    func updateProject(_ project: Project) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
            saveProjects()
        }
    }

    func deleteProject(_ project: Project) {
        project.photoFiles?.forEach { deletePhotoFile($0) }
        projects.removeAll { $0.id == project.id }
        saveProjects()
    }

    /// Total amount of an entry currently reserved across active projects,
    /// expressed in the entry's own unit.
    func reservedAmount(for entry: YarnEntry) -> Double {
        reservations(for: entry.id).reduce(0.0) {
            $0 + $1.unit.convert($1.amount, to: entry.unit)
        }
    }

    /// How much of an entry is still free to use (total minus reserved).
    func availableAmount(for entry: YarnEntry) -> Double {
        max(0, entry.amount - reservedAmount(for: entry))
    }

    private func reservations(for entryID: UUID) -> [Reservation] {
        projects.flatMap(\.reservations).filter { $0.entryID == entryID }
    }

    func reserve(projectID: UUID, entryID: UUID, amount: Double, unit: AmountUnit) {
        guard var project = project(id: projectID),
              let entry = entry(id: entryID) else { return }
        // Clamp to what's actually available.
        let availableInEntryUnit = availableAmount(for: entry)
        let clamped = min(amount, entry.unit.convert(availableInEntryUnit, to: unit))
        guard clamped > 0.001 else { return }
        project.reservations.append(
            Reservation(entryID: entryID, amount: clamped, unit: unit)
        )
        // The first reservation marks when the project was cast on,
        // used for bench-time tracking.
        if project.castOnDate == nil {
            project.castOnDate = Date()
        }
        updateProject(project)
    }

    func releaseReservation(_ reservationID: UUID, from projectID: UUID) {
        guard var project = project(id: projectID) else { return }
        project.reservations.removeAll { $0.id == reservationID }
        updateProject(project)
    }

    /// Marks a project finished: the used amount of every reservation is
    /// subtracted from the stash, any unused remainder stays as a leftover,
    /// and what was used is recorded for the usage history.
    func finishProject(_ project: Project, usedAmounts: [UUID: Double]) {
        var updated = project
        var updatedEntries = entries
        var consumed: [ConsumedYarn] = []
        var leftoversCreated = 0

        for reservation in project.reservations {
            let used = min(max(usedAmounts[reservation.id] ?? reservation.amount, 0), reservation.amount)
            if let index = updatedEntries.firstIndex(where: { $0.id == reservation.entryID }) {
                let usedInEntryUnit = reservation.unit.convert(used, to: updatedEntries[index].unit)
                if usedInEntryUnit > 0.001 {
                    if updatedEntries[index].amount - usedInEntryUnit > 0.001 {
                        updatedEntries[index].isLeftover = true
                        leftoversCreated += 1
                    }
                    updatedEntries[index].amount = max(0, updatedEntries[index].amount - usedInEntryUnit)
                    if let source = entries.first(where: { $0.id == reservation.entryID }) {
                        consumed.append(
                            ConsumedYarn(
                                entryID: reservation.entryID,
                                name: source.name.isEmpty ? "Untitled yarn" : source.name,
                                weight: source.weight,
                                colorName: source.colorName,
                                amount: used,
                                unit: reservation.unit,
                                date: Date()
                            )
                        )
                    }
                }
            }
        }

        updated.isFinished = true
        updated.finishedDate = Date()
        updated.reservations = []
        updated.consumed = consumed.isEmpty ? nil : consumed
        updated.leftoversCreated = leftoversCreated
        entries = updatedEntries
        save()
        updateProject(updated)
    }

    /// "Knit it again": duplicates a finished project as a fresh, unfinished
    /// one. Craft, target amount and unit, needle size, pattern link, notes,
    /// the striping plan and the gift details carry over; the finished flag,
    /// finish date, deadline, cast-on date, progress, reservations and
    /// consumed records reset, the name gains a "take two" suffix, and
    /// photos are duplicated on disk so each project owns its own copies.
    /// Returns the new project.
    @discardableResult
    func knitAgain(_ project: Project) -> Project {
        var copy = project
        copy.id = UUID()
        copy.name = Self.name(forRemakeOf: project.name)
        copy.dateCreated = Date()
        copy.isFinished = false
        copy.finishedDate = nil
        copy.deadline = nil
        copy.deadlineReminderDays = nil
        copy.castOnDate = nil
        copy.progressPercent = nil
        copy.reservations = []
        copy.consumed = nil
        copy.leftoversCreated = nil
        copy.photoFiles = project.photoFiles.map { files in
            files.compactMap { duplicatePhotoFile($0) }
        }
        addProject(copy)
        return copy
    }

    /// The name for a remade project: the original with a "take two" suffix.
    static func name(forRemakeOf name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return trimmed + " — take two"
    }

    // MARK: Striping plan

    /// Approximate meters still free in an entry, converting weight
    /// amounts through the yarn weight class's typical meters per 100 g.
    func availableMeters(for entry: YarnEntry) -> Double {
        let available = availableAmount(for: entry)
        if entry.unit.family == .length {
            return available * entry.unit.factorToBase
        }
        let grams = available * entry.unit.factorToBase
        return grams / entry.weight.metersPer100g * 100
    }

    /// Adds a stripe color (a stash entry) to the end of a project's plan.
    func addStripe(entryID: UUID, for projectID: UUID) {
        guard var project = project(id: projectID), entry(id: entryID) != nil else { return }
        let stop = StripeStop(entryID: entryID)
        project.stripes = (project.stripes ?? []) + [stop]
        updateProject(project)
    }

    /// Updates one stripe stop (stripe count or per-stripe amount).
    func updateStripe(_ stop: StripeStop, for projectID: UUID) {
        guard var project = project(id: projectID), var stripes = project.stripes,
              let index = stripes.firstIndex(where: { $0.id == stop.id }) else { return }
        stripes[index] = stop
        project.stripes = stripes
        updateProject(project)
    }

    /// Removes a stripe stop from a project's plan.
    func deleteStripe(_ stop: StripeStop, for projectID: UUID) {
        guard var project = project(id: projectID) else { return }
        project.stripes = (project.stripes ?? []).filter { $0.id != stop.id }
        updateProject(project)
    }

    // MARK: Usage history

    /// Finished projects that aren't archived, newest first.
    var finishedProjects: [Project] {
        projects
            .filter { $0.isFinished && !$0.isArchived }
            .sorted {
                ($0.finishedDate ?? $0.dateCreated) > ($1.finishedDate ?? $1.dateCreated)
            }
    }

    /// Archived finished projects, newest first. Hidden from the Projects
    /// list, WIP dashboard and finished gallery totals until restored.
    var archivedProjects: [Project] {
        projects
            .filter { $0.isFinished && $0.isArchived }
            .sorted {
                ($0.finishedDate ?? $0.dateCreated) > ($1.finishedDate ?? $1.dateCreated)
            }
    }

    /// Archives a finished project: it disappears from the Projects list,
    /// WIP dashboard and finished gallery totals until restored.
    func archiveProject(_ project: Project) {
        guard var updated = self.project(id: project.id) else { return }
        updated.isArchived = true
        updateProject(updated)
    }

    /// Restores an archived project back to the finished list.
    func restoreProject(_ project: Project) {
        guard var updated = self.project(id: project.id) else { return }
        updated.isArchived = false
        updateProject(updated)
    }

    /// Lifetime yarn used by finished projects, in grams. Amounts recorded in
    /// length units are converted with the yarn weight's typical meters per 100 g.
    var lifetimeUsedGrams: Double {
        finishedProjects
            .compactMap(\.consumed)
            .flatMap { $0 }
            .reduce(0.0) { $0 + Self.grams(of: $1) }
    }

    static func grams(of consumed: ConsumedYarn) -> Double {
        if consumed.unit.family == .weight {
            return consumed.amount * consumed.unit.factorToBase
        }
        let meters = consumed.amount * consumed.unit.factorToBase
        return meters / consumed.weight.metersPer100g * 100
    }

    // MARK: Low-yarn reminders

    /// The threshold that applies to an entry: its own setting, or the
    /// app-wide default, as a percentage of a full skein.
    func lowThresholdPct(for entry: YarnEntry) -> Double {
        entry.lowThresholdPct ?? defaultLowThresholdPct
    }

    /// The amount (in the entry's own unit) below which the entry counts as
    /// running low: the chosen percentage of one full skein.
    func lowThresholdAmount(for entry: YarnEntry) -> Double {
        entry.freshSkeinAmount * lowThresholdPct(for: entry) / 100
    }

    func isLow(_ entry: YarnEntry) -> Bool {
        entry.amount <= lowThresholdAmount(for: entry)
    }

    /// The bell list on the Stash home: entries running low that haven't
    /// been dismissed by the user.
    var lowEntries: [YarnEntry] {
        entries.filter { isLow($0) && $0.lowReminderDismissed != true }
    }

    /// Sends the notification when enabling reminders, so the permission
    /// prompt appears at a moment the user chose.
    func requestReminderAuthorization() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Evaluates every entry against its low threshold. A reminder fires at
    /// most once per low episode: the flag resets when the yarn is refilled
    /// above the threshold, so a later dip can remind again. Dismissed entries
    /// stay quiet until they are refilled.
    func evaluateLowReminders() {
        var changed = false
        for index in entries.indices {
            let entry = entries[index]
            if isLow(entry) {
                guard entry.lowReminderDismissed != true,
                      entry.lowReminderFired != true else { continue }
                entries[index].lowReminderFired = true
                changed = true
                if lowRemindersEnabled {
                    scheduleLowNotification(for: entry, pct: lowThresholdPct(for: entry))
                }
            } else if entry.lowReminderFired == true || entry.lowReminderDismissed == true {
                // Refilled above the threshold: re-arm for the next episode.
                entries[index].lowReminderFired = nil
                entries[index].lowReminderDismissed = nil
                changed = true
            }
        }
        if changed { save() }
    }

    /// Hides an entry from the bell list until it is refilled.
    func dismissLowReminder(entryID: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries[index].lowReminderDismissed = true
        save()
    }

    private func scheduleLowNotification(for entry: YarnEntry, pct: Double) {
        let content = UNMutableNotificationContent()
        content.title = "Running low: \(entry.name.isEmpty ? "untitled yarn" : entry.name)"
        content.body = "≈ \(entry.formattedAmount) \(entry.unit.rawValue) left — below your \(Int(pct))%-of-a-skein threshold."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "low-\(entry.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: Deadline reminders

    private struct DeadlineReminderSpec {
        let request: UNNotificationRequest
    }

    /// Rebuilds every scheduled deadline notification from the current
    /// projects: previously scheduled deadline notifications are cancelled,
    /// then reminders are scheduled for unfinished projects that armed one
    /// and whose fire date (9 in the morning, N days before the deadline)
    /// is still in the future. Called on every project change, so finishing
    /// or deleting a project cancels its reminder automatically.
    func syncDeadlineReminders() {
        let specs = pendingDeadlineReminderSpecs
        let center = UNUserNotificationCenter.current()
        let previous = UserDefaults.standard.stringArray(forKey: Self.scheduledDeadlineIDsKey) ?? []
        center.removePendingNotificationRequests(withIdentifiers: previous)
        var scheduled: [String] = []
        for spec in specs {
            center.add(spec.request)
            scheduled.append(spec.request.identifier)
        }
        UserDefaults.standard.set(scheduled, forKey: Self.scheduledDeadlineIDsKey)
    }

    private var pendingDeadlineReminderSpecs: [DeadlineReminderSpec] {
        guard deadlineRemindersEnabled else { return [] }
        return projects.compactMap { project in
            guard !project.isFinished,
                  let days = project.deadlineReminderDays,
                  let deadline = project.deadline else { return nil }
            let calendar = Calendar.current
            guard let fireDay = calendar.date(byAdding: .day, value: -days, to: deadline) else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: fireDay)
            components.hour = 9
            components.minute = 0
            guard let fireDate = calendar.date(from: components), fireDate > Date() else { return nil }
            let name = project.name.isEmpty ? "Untitled project" : project.name
            let content = UNMutableNotificationContent()
            content.title = "\(project.craft.rawValue) deadline: \(name)"
            let dueText = "Due \(Project.deadlineDateFormatter.string(from: deadline)) — \(days) \(days == 1 ? "day" : "days") to go."
            let occasion = project.giftOccasion?.trimmingCharacters(in: .whitespaces) ?? ""
            let recipient = project.giftRecipient?.trimmingCharacters(in: .whitespaces) ?? ""
            if project.isGift, !occasion.isEmpty {
                content.body = dueText + " Ready in time for \(occasion)?"
            } else if project.isGift, !recipient.isEmpty {
                content.body = "A gift for \(recipient) — \(dueText)"
            } else {
                content.body = dueText
            }
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "deadline-\(project.id.uuidString)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            return DeadlineReminderSpec(request: request)
        }
    }

    // MARK: Weekly stash-down nudge

    private static let weeklyNudgeID = "weekly-stash-nudge"

    /// Grams of yarn consumed in the `days`-day window ending `daysAgo`
    /// days before now, from the finished projects' consumed records.
    /// Amounts recorded in length units convert through the yarn weight's
    /// typical meters per 100 g.
    func gramsUsed(days: Int, endingDaysAgo: Int) -> Double {
        let calendar = Calendar.current
        let now = Date()
        guard let end = calendar.date(byAdding: .day, value: -endingDaysAgo, to: now),
              let start = calendar.date(byAdding: .day, value: -days, to: end) else { return 0 }
        var total = 0.0
        for project in finishedProjects {
            for item in project.consumed ?? [] where item.date > start && item.date <= end {
                total += Self.grams(of: item)
            }
        }
        return total
    }

    /// Whether any finished project recorded the yarn it consumed.
    var hasUsageHistory: Bool {
        finishedProjects.contains { !($0.consumed ?? []).isEmpty }
    }

    /// One-line summaries of last week's use against the 30-day pace —
    /// shared by the Sunday notification and the Insights streak card.
    struct WeeklyNudgeSummary {
        let lastWeekGrams: Double
        let weeklyPaceGrams: Double
        var headline: String {
            let used = Self.gramsText(lastWeekGrams)
            let pace = Self.gramsText(weeklyPaceGrams)
            if lastWeekGrams < 1 && weeklyPaceGrams < 1 {
                return "No yarn recorded last week or in the last month."
            }
            if weeklyPaceGrams < 1 {
                return "You used \(used) last week — the start of a habit."
            }
            if lastWeekGrams < 1 {
                return "No yarn recorded last week — your pace averages \(pace) a week."
            }
            if lastWeekGrams >= weeklyPaceGrams {
                return "You used \(used) last week — ahead of your \(pace)-a-week pace."
            }
            return "You used \(used) last week — just under your \(pace)-a-week pace."
        }
        var detail: String {
            lastWeekGrams < 1
                ? "Pick a skein off the shelf and cast something on."
                : "Every finished project nudges the stash toward your goal."
        }
        private static func gramsText(_ grams: Double) -> String {
            grams >= 1000
                ? String(format: "%.1f kg", grams / 1000)
                : String(format: "%.0f g", grams)
        }
    }

    /// Last week's use against the 30-day weekly pace, for the current data.
    var weeklyNudgeSummary: WeeklyNudgeSummary {
        WeeklyNudgeSummary(
            lastWeekGrams: gramsUsed(days: 7, endingDaysAgo: 0),
            weeklyPaceGrams: gramsUsed(days: 30, endingDaysAgo: 0) / 30 * 7
        )
    }

    /// Rebuilds the weekly Sunday notification. It only exists when the user
    /// has set a stash-down goal and has recorded history; otherwise any
    /// previously scheduled nudge is cancelled. The body summarises last
    /// week's yarn use against the 30-day momentum and is refreshed whenever
    /// projects or the goal change.
    func syncWeeklyNudge() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.weeklyNudgeID])

        guard weeklyNudgeEnabled, stashDownGoalKg > 0, hasUsageHistory else { return }

        let summary = weeklyNudgeSummary
        let content = UNMutableNotificationContent()
        content.title = "Stash-down check-in"
        content.body = "\(summary.headline) \(summary.detail)"
        content.sound = .default

        // Every Sunday at 10 in the morning, repeating.
        var components = DateComponents()
        components.weekday = 1 // Sunday
        components.hour = 10
        components.minute = 0

        let request = UNNotificationRequest(
            identifier: Self.weeklyNudgeID,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        )
        center.add(request)
    }

    // MARK: Photos

    /// Downscales and saves image data into the app's Documents/Photos folder.
    /// Returns the generated file name, or nil on failure.
    func savePhotoData(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let scaled = Self.scaledImage(image, maxDimension: 1200)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.75) else { return nil }
        do {
            try FileManager.default.createDirectory(at: photoDirectory, withIntermediateDirectories: true)
            let name = UUID().uuidString + ".jpg"
            try jpeg.write(to: photoDirectory.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func deletePhotoFile(_ name: String) {
        try? FileManager.default.removeItem(at: photoDirectory.appendingPathComponent(name))
    }

    func loadImage(_ name: String) -> UIImage? {
        UIImage(contentsOfFile: photoDirectory.appendingPathComponent(name).path)
    }

    // MARK: Export & import

    struct BackupPhoto: Codable {
        var name: String
        var data: String
    }

    /// The single-file archive format: stash, projects and photos in one JSON.
    struct BackupFile: Codable {
        var format = "skeinkeeper-backup"
        var version = 1
        var exportedAt = Date()
        var entries: [YarnEntry] = []
        var projects: [Project] = []
        var photos: [BackupPhoto] = []
    }

    enum RestoreMode {
        case merge
        case replace
    }

    struct RestoreResult {
        let entries: Int
        let projects: Int
        let photos: Int
    }

    private static var exportStampFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    /// Builds the backup document from the current stash, projects and photo files.
    func makeBackup() -> BackupFile {
        var photos: [BackupPhoto] = []
        var seen = Set<String>()
        for entry in entries {
            for name in entry.photoFiles where !seen.contains(name) {
                seen.insert(name)
                if let data = FileManager.default.contents(atPath: photoDirectory.appendingPathComponent(name).path) {
                    photos.append(BackupPhoto(name: name, data: data.base64EncodedString()))
                }
            }
        }
        return BackupFile(entries: entries, projects: projects, photos: photos)
    }

    /// Writes the complete backup (stash + projects + photos) as one JSON file.
    func exportBackupURL() -> URL? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(makeBackup()) else { return nil }
        let stamp = Self.exportStampFormatter.string(from: Date())
        let url = documents.appendingPathComponent("Skeinkeeper-Backup-\(stamp).json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Writes the stash as a plain CSV file (no photos).
    func exportCSVURL() -> URL? {
        func escape(_ field: String) -> String {
            if field.contains(where: { ",\n\r\"".contains($0) }) {
                return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return field
        }

        let addedFormatter = DateFormatter()
        addedFormatter.dateFormat = "yyyy-MM-dd"

        var rows: [String] = ["Name,Brand,Weight,Custom weight,Fiber,Color,Amount,Unit,Leftover,Price,Currency,Notes,Added"]
        for entry in entries {
            let fields = [
                entry.name,
                entry.brand ?? "",
                entry.weight.rawValue,
                entry.customWeight,
                entry.fiber,
                entry.colorName,
                YarnEntry.formatAmount(entry.amount),
                entry.unit.rawValue,
                entry.isLeftover ? "yes" : "no",
                entry.pricePaid.map { String(format: "%.2f", $0) } ?? "",
                entry.currencySymbol ?? "",
                entry.notes,
                addedFormatter.string(from: entry.dateAdded)
            ]
            rows.append(fields.map(escape).joined(separator: ","))
        }

        guard let csvData = rows.joined(separator: "\n").data(using: .utf8) else { return nil }
        let stamp = Self.exportStampFormatter.string(from: Date())
        let url = documents.appendingPathComponent("Skeinkeeper-Stash-\(stamp).csv")
        do {
            try csvData.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Decodes a backup file without touching current data.
    func decodeBackup(_ data: Data) -> BackupFile? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let backup = try? decoder.decode(BackupFile.self, from: data),
              backup.format == "skeinkeeper-backup" else { return nil }
        return backup
    }

    /// Restores a backup: writes its photos into the photo folder and applies
    /// the entries and projects either merged into, or replacing, current data.
    func restore(_ backup: BackupFile, mode: RestoreMode) -> RestoreResult {
        do {
            try FileManager.default.createDirectory(at: photoDirectory, withIntermediateDirectories: true)
        } catch { /* photo writing below reports its own failures */ }

        var restoredPhotos = 0
        for photo in backup.photos {
            if let data = Data(base64Encoded: photo.data) {
                do {
                    try data.write(to: photoDirectory.appendingPathComponent(photo.name), options: .atomic)
                    restoredPhotos += 1
                } catch { /* skip broken photo */ }
            }
        }

        switch mode {
        case .merge:
            var mergedEntries = entries
            for entry in backup.entries {
                if let index = mergedEntries.firstIndex(where: { $0.id == entry.id }) {
                    mergedEntries[index] = entry
                } else {
                    mergedEntries.append(entry)
                }
            }
            var mergedProjects = projects
            for project in backup.projects {
                if let index = mergedProjects.firstIndex(where: { $0.id == project.id }) {
                    mergedProjects[index] = project
                } else {
                    mergedProjects.append(project)
                }
            }
            entries = mergedEntries
            projects = mergedProjects

        case .replace:
            if let contents = try? FileManager.default.contentsOfDirectory(atPath: photoDirectory.path) {
                for file in contents {
                    try? FileManager.default.removeItem(at: photoDirectory.appendingPathComponent(file))
                }
            }
            entries = backup.entries
            projects = backup.projects
        }

        save()
        saveProjects()
        return RestoreResult(entries: backup.entries.count, projects: backup.projects.count, photos: restoredPhotos)
    }

    // MARK: CSV import

    struct CSVImportSummary {
        let imported: Int
        let merged: Int
        let skipped: [(row: Int, reason: String)]
    }

    /// Imports spreadsheet rows as stash entries. Rows are skipped with a
    /// reason (e.g. no yarn name); rows whose yarn name, weight and color
    /// match an entry already in the stash — or an earlier row of the same
    /// file — merge their amount into that entry instead. Amounts merge only
    /// within the same unit family; anything else becomes its own entry.
    @discardableResult
    func importCSV(_ drafts: [CSVRowDraft]) -> CSVImportSummary {
        var imported = 0
        var merged = 0
        var skipped: [(row: Int, reason: String)] = []

        for draft in drafts {
            if let reason = draft.skipReason {
                skipped.append((draft.rowNumber, reason))
                continue
            }
            guard let entry = draft.entry else { continue }
            let name = entry.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let index = entries.firstIndex(where: {
                $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == name
                    && $0.weight == entry.weight
                    && $0.colorName == entry.colorName
                    && $0.unit.family == entry.unit.family
            }) {
                entries[index].amount += entry.unit.convert(entry.amount, to: entries[index].unit)
                merged += 1
            } else {
                entries.insert(entry, at: 0)
                imported += 1
            }
        }

        if imported > 0 || merged > 0 {
            save()
        }
        return CSVImportSummary(imported: imported, merged: merged, skipped: skipped)
    }

    // MARK: Sample data (onboarding demo)

    /// Whether sample entries or projects from the onboarding demo are present.
    var hasSampleData: Bool {
        entries.contains { $0.isSample } || projects.contains { $0.isSample }
    }

    /// Loads the onboarding demo: ten realistic skeins and two projects —
    /// one active WIP with yarn reserved, one finished with recorded yarn
    /// use. Every item is marked as sample data so it can be removed in
    /// one go from Settings at any time.
    func loadSampleData() {
        guard !hasSampleData else { return }

        var meadow = YarnEntry(name: "Meadow Sock", weight: .fingering, fiber: "75% merino, 25% nylon", colorName: "Teal", amount: 100)
        meadow.dyeLot = "A7"
        meadow.pricePaid = 12.50
        meadow.currencySymbol = "$"

        var harvest = YarnEntry(name: "Harvest DK", weight: .dk, fiber: "100% superwash merino", colorName: "Mustard", amount: 150)
        harvest.pricePaid = 13
        harvest.currencySymbol = "$"

        var alpaca = YarnEntry(name: "Alpaca Cloud", weight: .worsted, fiber: "100% baby alpaca", colorName: "Cream", amount: 100)
        alpaca.location = "Box 2 — closet shelf"

        var seaside = YarnEntry(name: "Seaside Cotton", weight: .dk, fiber: "100% organic cotton", colorName: "Sky", amount: 88)
        seaside.pricePaid = 9
        seaside.currencySymbol = "$"

        var rustic = YarnEntry(name: "Rustic Aran", weight: .aran, fiber: "100% undyed Corriedale", colorName: "Sand", amount: 100)

        var ember = YarnEntry(name: "Ember", weight: .bulky, fiber: "100% wool", colorName: "Rust", amount: 42)
        ember.isLeftover = true

        var nordic = YarnEntry(name: "Nordic Lace", weight: .lace, fiber: "70% alpaca, 30% silk", colorName: "Lilac", amount: 50)

        var midnight = YarnEntry(name: "Midnight Tweed", weight: .worsted, fiber: "85% wool, 15% nylon", colorName: "Navy", amount: 100)
        midnight.dyeLot = "B2"

        var sage = YarnEntry(name: "Sage Fingering", weight: .fingering, fiber: "100% merino", colorName: "Sage", amount: 100)
        sage.pricePaid = 11
        sage.currencySymbol = "$"

        var plum = YarnEntry(name: "Plum DK", weight: .dk, fiber: "80% merino, 20% cashmere", colorName: "Plum", amount: 65)
        plum.location = "Basket by the sofa"
        plum.pricePaid = 14.50
        plum.currencySymbol = "$"

        let samples = [meadow, harvest, alpaca, seaside, rustic, ember, nordic, midnight, sage, plum]
            .map { entry -> YarnEntry in
                var e = entry
                e.isSample = true
                return e
            }
        entries = samples + entries

        // An active WIP holding two of the sample skeins, due soon —
        // exercises reservations, progress, needle size and deadlines.
        var socks = Project()
        socks.name = "Fjord socks"
        socks.craft = .knit
        socks.targetAmount = 350
        socks.targetUnit = .meters
        socks.needleSize = "2.5 mm"
        socks.progressPercent = 25
        socks.castOnDate = Calendar.current.date(byAdding: .day, value: -12, to: Date())
        socks.deadline = Calendar.current.date(byAdding: .day, value: 18, to: Date())
        socks.reservations = [
            Reservation(entryID: meadow.id, amount: 60, unit: .grams),
            Reservation(entryID: sage.id, amount: 40, unit: .grams)
        ]
        socks.isSample = true

        // A finished project worked through the normal finishing pipeline,
        // so the demo has real usage history: Midnight Tweed drops to a
        // leftover and the used yarn is recorded.
        var mittens = Project()
        mittens.name = "Hearthside mittens"
        mittens.craft = .knit
        mittens.targetAmount = 200
        mittens.targetUnit = .meters
        mittens.needleSize = "4 mm"
        mittens.notes = "Finished with the Midnight Tweed — about one skein."
        mittens.castOnDate = Calendar.current.date(byAdding: .day, value: -40, to: Date())
        mittens.reservations = [Reservation(entryID: midnight.id, amount: 70, unit: .grams)]
        mittens.isSample = true

        projects = [socks, mittens] + projects
        finishProject(mittens, usedAmounts: [:])
    }

    /// Removes every sample entry and project added by the onboarding demo.
    func removeSampleData() {
        guard hasSampleData else { return }
        entries.removeAll { $0.isSample }
        projects.removeAll { $0.isSample }
        save()
        saveProjects()
    }

    // MARK: iCloud sync

    /// The sync payload: a JSON snapshot of everything that follows the user
    /// across devices — stash, projects, wishlist, tools and deletion
    /// tombstones. Photos travel alongside it as CloudKit assets.
    struct SyncPayload: Codable {
        var format = "skeinkeeper-sync"
        var version = 1
        var deviceID = ""
        var exportedAt = Date()
        var entries: [YarnEntry] = []
        var projects: [Project] = []
        var wishlist: [WishlistItem] = []
        var tools: [ToolItem] = []
        var tombstones: [String: Date] = [:]
    }

    /// Called after any synced data change so the sync engine can push.
    var onDataChange: (() -> Void)?

    private var lastStampedEntries: [UUID: YarnEntry] = [:]
    private var lastStampedProjects: [UUID: Project] = [:]
    private var lastStampedWishlist: [UUID: WishlistItem] = [:]
    private var lastStampedTools: [UUID: ToolItem] = [:]

    /// Deletion records, keyed "entry:<uuid>", "project:<uuid>", "wishlist:<uuid>"
    /// or "tool:<uuid>", so a delete on one device propagates to the others.
    private(set) var syncTombstones: [String: Date] = [:]

    private var tombstonesURL: URL {
        documents.appendingPathComponent("sync-tombstones.json")
    }

    /// Where the older side of a conflict is preserved when a remote edit
    /// overwrites a locally edited item.
    private var syncBackupsDirectory: URL {
        documents.appendingPathComponent("LocalSyncBackups", isDirectory: true)
    }

    /// A stable identifier for this device, part of the sync payload.
    var deviceID: String {
        if let existing = UserDefaults.standard.string(forKey: "syncDeviceID") {
            return existing
        }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "syncDeviceID")
        return id
    }

    private func loadSyncMetadata() {
        if let data = try? Data(contentsOf: tombstonesURL),
           let decoded = try? JSONDecoder().decode([String: Date].self, from: data) {
            syncTombstones = decoded
        }
    }

    private func persistTombstones() {
        if let data = try? JSONEncoder().encode(syncTombstones) {
            try? data.write(to: tombstonesURL, options: .atomic)
        }
    }

    private func appendTombstones(_ keys: [String]) {
        guard !keys.isEmpty else { return }
        let now = Date()
        for key in keys { syncTombstones[key] = now }
        persistTombstones()
    }

    /// Snapshots the items loaded from disk as the comparison baseline,
    /// without stamping anything, so on-launch housekeeping doesn't look
    /// like a user edit.
    private func initializeSyncStamps() {
        lastStampedEntries = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        lastStampedProjects = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        lastStampedWishlist = Dictionary(uniqueKeysWithValues: wishlist.map { ($0.id, $0) })
        lastStampedTools = Dictionary(uniqueKeysWithValues: tools.map { ($0.id, $0) })
    }

    private func stampEntryChanges() {
        let now = Date()
        var currentIDs = Set<UUID>()
        var removed: [String] = []
        for index in entries.indices {
            let entry = entries[index]
            currentIDs.insert(entry.id)
            if let previous = lastStampedEntries[entry.id] {
                if previous != entry {
                    entries[index].editedAt = now
                    lastStampedEntries[entry.id] = entries[index]
                }
            } else {
                lastStampedEntries[entry.id] = entry
            }
        }
        for id in lastStampedEntries.keys where !currentIDs.contains(id) {
            removed.append("entry:\(id.uuidString)")
            lastStampedEntries.removeValue(forKey: id)
        }
        appendTombstones(removed)
    }

    private func stampProjectChanges() {
        let now = Date()
        var currentIDs = Set<UUID>()
        var removed: [String] = []
        for index in projects.indices {
            let project = projects[index]
            currentIDs.insert(project.id)
            if let previous = lastStampedProjects[project.id] {
                if previous != project {
                    projects[index].editedAt = now
                    lastStampedProjects[project.id] = projects[index]
                }
            } else {
                lastStampedProjects[project.id] = project
            }
        }
        for id in lastStampedProjects.keys where !currentIDs.contains(id) {
            removed.append("project:\(id.uuidString)")
            lastStampedProjects.removeValue(forKey: id)
        }
        appendTombstones(removed)
    }

    private func stampWishlistChanges() {
        let now = Date()
        var currentIDs = Set<UUID>()
        var removed: [String] = []
        for index in wishlist.indices {
            let item = wishlist[index]
            currentIDs.insert(item.id)
            if let previous = lastStampedWishlist[item.id] {
                if previous != item {
                    wishlist[index].editedAt = now
                    lastStampedWishlist[item.id] = wishlist[index]
                }
            } else {
                lastStampedWishlist[item.id] = item
            }
        }
        for id in lastStampedWishlist.keys where !currentIDs.contains(id) {
            removed.append("wishlist:\(id.uuidString)")
            lastStampedWishlist.removeValue(forKey: id)
        }
        appendTombstones(removed)
    }

    private func stampToolChanges() {
        let now = Date()
        var currentIDs = Set<UUID>()
        var removed: [String] = []
        for index in tools.indices {
            let tool = tools[index]
            currentIDs.insert(tool.id)
            if let previous = lastStampedTools[tool.id] {
                if previous != tool {
                    tools[index].editedAt = now
                    lastStampedTools[tool.id] = tools[index]
                }
            } else {
                lastStampedTools[tool.id] = tool
            }
        }
        for id in lastStampedTools.keys where !currentIDs.contains(id) {
            removed.append("tool:\(id.uuidString)")
            lastStampedTools.removeValue(forKey: id)
        }
        appendTombstones(removed)
    }

    /// The last-edit time used for last-writer-wins merging: the explicit
    /// edit stamp when there is one, otherwise the item's creation date.
    private static func stamp(of entry: YarnEntry) -> Date {
        entry.editedAt ?? entry.dateAdded
    }
    private static func stamp(of project: Project) -> Date {
        project.editedAt ?? project.dateCreated
    }
    private static func stamp(of item: WishlistItem) -> Date {
        item.editedAt ?? item.dateAdded
    }
    private static func stamp(of tool: ToolItem) -> Date {
        tool.editedAt ?? tool.dateAdded
    }

    /// Builds the sync payload from the current data.
    func currentSyncPayload() -> SyncPayload {
        SyncPayload(
            deviceID: deviceID,
            entries: entries,
            projects: projects,
            wishlist: wishlist,
            tools: tools,
            tombstones: syncTombstones
        )
    }

    /// Decodes a sync payload received from iCloud without touching current data.
    func decodeSyncPayload(_ data: Data?) -> SyncPayload? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let payload = try? decoder.decode(SyncPayload.self, from: data),
              payload.format == "skeinkeeper-sync" else { return nil }
        return payload
    }

    /// Merges a remote payload into local data, last-writer-wins per item.
    /// When a remote value overwrites a locally edited item, the pre-merge
    /// local snapshot is archived into Documents/LocalSyncBackups so the
    /// older version is never lost silently. Returns the archive URL, if any.
    @discardableResult
    func mergeSyncPayload(_ remote: SyncPayload) -> URL? {
        let localSnapshot = currentSyncPayload()
        var overwritten = 0

        // Stash entries.
        for remoteEntry in remote.entries {
            if let index = entries.firstIndex(where: { $0.id == remoteEntry.id }) {
                if Self.stamp(of: remoteEntry) > Self.stamp(of: entries[index]) {
                    entries[index] = remoteEntry
                    overwritten += 1
                }
            } else {
                let key = "entry:\(remoteEntry.id.uuidString)"
                if let deleted = syncTombstones[key], deleted > Self.stamp(of: remoteEntry) {
                    continue // deleted here after its remote last edit — stays deleted
                }
                entries.insert(remoteEntry, at: 0)
            }
        }
        for entry in entries where !remote.entries.contains(where: { $0.id == entry.id }) {
            let key = "entry:\(entry.id.uuidString)"
            if let deleted = remote.tombstones[key], deleted > Self.stamp(of: entry) {
                entries.removeAll { $0.id == entry.id }
            }
        }

        // Projects.
        for remoteProject in remote.projects {
            if let index = projects.firstIndex(where: { $0.id == remoteProject.id }) {
                if Self.stamp(of: remoteProject) > Self.stamp(of: projects[index]) {
                    projects[index] = remoteProject
                    overwritten += 1
                }
            } else {
                let key = "project:\(remoteProject.id.uuidString)"
                if let deleted = syncTombstones[key], deleted > Self.stamp(of: remoteProject) {
                    continue
                }
                projects.insert(remoteProject, at: 0)
            }
        }
        for project in projects where !remote.projects.contains(where: { $0.id == project.id }) {
            let key = "project:\(project.id.uuidString)"
            if let deleted = remote.tombstones[key], deleted > Self.stamp(of: project) {
                projects.removeAll { $0.id == project.id }
            }
        }

        // Wishlist.
        for remoteItem in remote.wishlist {
            if let index = wishlist.firstIndex(where: { $0.id == remoteItem.id }) {
                if Self.stamp(of: remoteItem) > Self.stamp(of: wishlist[index]) {
                    wishlist[index] = remoteItem
                    overwritten += 1
                }
            } else {
                let key = "wishlist:\(remoteItem.id.uuidString)"
                if let deleted = syncTombstones[key], deleted > Self.stamp(of: remoteItem) {
                    continue
                }
                wishlist.insert(remoteItem, at: 0)
            }
        }
        for item in wishlist where !remote.wishlist.contains(where: { $0.id == item.id }) {
            let key = "wishlist:\(item.id.uuidString)"
            if let deleted = remote.tombstones[key], deleted > Self.stamp(of: item) {
                wishlist.removeAll { $0.id == item.id }
            }
        }

        // Tools.
        for remoteTool in remote.tools {
            if let index = tools.firstIndex(where: { $0.id == remoteTool.id }) {
                if Self.stamp(of: remoteTool) > Self.stamp(of: tools[index]) {
                    tools[index] = remoteTool
                    overwritten += 1
                }
            } else {
                let key = "tool:\(remoteTool.id.uuidString)"
                if let deleted = syncTombstones[key], deleted > Self.stamp(of: remoteTool) {
                    continue
                }
                tools.insert(remoteTool, at: 0)
            }
        }
        for tool in tools where !remote.tools.contains(where: { $0.id == tool.id }) {
            let key = "tool:\(tool.id.uuidString)"
            if let deleted = remote.tombstones[key], deleted > Self.stamp(of: tool) {
                tools.removeAll { $0.id == tool.id }
            }
        }

        // Tombstone maps merge, keeping the newest date per key.
        for (key, date) in remote.tombstones {
            if let existing = syncTombstones[key] {
                if date > existing { syncTombstones[key] = date }
            } else {
                syncTombstones[key] = date
            }
        }
        persistTombstones()

        save()
        saveProjects()
        saveWishlist()
        saveTools()

        guard overwritten > 0 else { return nil }
        return archiveSyncSnapshot(localSnapshot)
    }

    /// Writes a pre-merge local snapshot into Documents/LocalSyncBackups.
    private func archiveSyncSnapshot(_ payload: SyncPayload) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let name = "LocalSyncBackup-\(formatter.string(from: Date())).json"
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(payload) else { return nil }
        do {
            try FileManager.default.createDirectory(at: syncBackupsDirectory, withIntermediateDirectories: true)
            let url = syncBackupsDirectory.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: Sync photos

    func photoFileURL(_ name: String) -> URL {
        photoDirectory.appendingPathComponent(name)
    }

    func photoExists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: photoFileURL(name).path)
    }

    func writePhoto(_ data: Data, name: String) throws {
        try FileManager.default.createDirectory(at: photoDirectory, withIntermediateDirectories: true)
        try data.write(to: photoFileURL(name), options: .atomic)
    }

    /// Every photo file referenced by the stash or by projects, sorted for
    /// stable record fields.
    func referencedPhotoNames() -> [String] {
        var seen = Set<String>()
        for entry in entries {
            for name in entry.photoFiles where !name.isEmpty {
                seen.insert(name)
            }
        }
        for project in projects {
            for name in project.photoFiles ?? [] where !name.isEmpty {
                seen.insert(name)
            }
        }
        return Array(seen).sorted()
    }

    // MARK: Helpers

    private static func scaledImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let largest = max(image.size.width, image.size.height)
        guard largest > maxDimension, largest > 0 else { return image }
        let scale = maxDimension / largest
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    // MARK: Widget mirror

    /// The next-deadline snapshot the second Home Screen widget shows: the
    /// active project nearest its deadline. Days remaining are derived by the
    /// widget from the deadline date so they stay honest between app launches.
    struct WidgetNextDeadline: Codable {
        var name: String = ""
        var craft: String = ""
        var deadline: Date?
        var castOnDate: Date?
        /// Progress as a 0...1 fraction; 0 when none recorded.
        var progress: Double = 0
    }

    /// The snapshot the Home Screen widget shows. Grams and meters follow the
    /// same summary maths as the Stash home header line.
    struct WidgetStashSummary: Codable {
        var entryCount: Int = 0
        var grams: Double = 0
        var meters: Double = 0
        /// Hex colors of the three most recently added entries.
        var swatches: [String] = []
        /// The active project nearest its deadline, nil when none has one.
        var nextDeadline: WidgetNextDeadline?
        var updatedAt: Date = Date()
    }

    var widgetSummary: WidgetStashSummary {
        let grams = entries
            .filter { $0.unit.family == .weight }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
        let meters = entries
            .filter { $0.unit.family == .length }
            .reduce(0.0) { $0 + $1.amount * $1.unit.factorToBase }
        let swatches = entries
            .sorted { $0.dateAdded > $1.dateAdded }
            .prefix(3)
            .compactMap { YarnColorPreset.preset(named: $0.colorName)?.hex }
        // The active project nearest its deadline: unfinished projects with a
        // deadline, earliest deadline first (overdue ones first, being the
        // most urgent). Progress maps 0-100 percent onto a 0...1 fraction.
        let nextDeadline = projects
            .filter { !$0.isFinished }
            .compactMap { project -> WidgetNextDeadline? in
                guard let deadline = project.deadline else { return nil }
                return WidgetNextDeadline(
                    name: project.name.isEmpty ? "Untitled project" : project.name,
                    craft: project.craft.rawValue,
                    deadline: deadline,
                    castOnDate: project.castOnDate,
                    progress: min(1, max(0, (project.progressPercent ?? 0) / 100))
                )
            }
            .min { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
        return WidgetStashSummary(
            entryCount: entries.count,
            grams: grams,
            meters: meters,
            swatches: swatches,
            nextDeadline: nextDeadline,
            updatedAt: Date()
        )
    }

    private var sharedContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.organizationName.Untitled3.shared")
    }

    /// Writes the current summary into the App Group container so the widget
    /// extension (a separate process) can read it.
    private func writeWidgetMirror() {
        guard let container = sharedContainerURL else { return }
        let url = container.appendingPathComponent("stash-summary.json")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(widgetSummary) {
            try? data.write(to: url, options: .atomic)
        }
    }
}