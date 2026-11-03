//
//  StashStore.swift
//  Untitled3
//

import SwiftUI
import UIKit

@MainActor
final class StashStore: ObservableObject {
    @Published var entries: [YarnEntry] = []
    @Published var projects: [Project] = []

    private let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

    private var stashURL: URL {
        documents.appendingPathComponent("stash.json")
    }

    private var projectsURL: URL {
        documents.appendingPathComponent("projects.json")
    }

    private var photoDirectory: URL {
        documents.appendingPathComponent("Photos", isDirectory: true)
    }

    init() {
        load()
        loadProjects()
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
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: stashURL, options: .atomic)
        }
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
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(projects) {
            try? data.write(to: projectsURL, options: .atomic)
        }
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
        updateProject(project)
    }

    func releaseReservation(_ reservationID: UUID, from projectID: UUID) {
        guard var project = project(id: projectID) else { return }
        project.reservations.removeAll { $0.id == reservationID }
        updateProject(project)
    }

    /// Marks a project finished: the used amount of every reservation is
    /// subtracted from the stash, and any unused remainder stays as a leftover.
    func finishProject(_ project: Project, usedAmounts: [UUID: Double]) {
        var updated = project
        var updatedEntries = entries

        for reservation in project.reservations {
            let used = min(max(usedAmounts[reservation.id] ?? reservation.amount, 0), reservation.amount)
            if let index = updatedEntries.firstIndex(where: { $0.id == reservation.entryID }) {
                let usedInEntryUnit = reservation.unit.convert(used, to: updatedEntries[index].unit)
                if usedInEntryUnit > 0.001 {
                    if updatedEntries[index].amount - usedInEntryUnit > 0.001 {
                        updatedEntries[index].isLeftover = true
                    }
                    updatedEntries[index].amount = max(0, updatedEntries[index].amount - usedInEntryUnit)
                }
            }
        }

        updated.isFinished = true
        updated.finishedDate = Date()
        updated.reservations = []
        entries = updatedEntries
        save()
        updateProject(updated)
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
}