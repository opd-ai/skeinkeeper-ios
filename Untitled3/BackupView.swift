//
//  BackupView.swift
//  Untitled3
//
//  User-controlled export and import — no account, no cloud service.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Backup screen

struct BackupView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore

    @State private var shareURL: URL?
    @State private var showImporter = false
    @State private var pending: PendingImport?
    @State private var importMessage: String?
    @State private var showCSVImport = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        shareURL = store.exportBackupURL()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Export complete backup")
                                    .font(.body.weight(.semibold))
                                Text("One JSON archive with your stash, projects and all photos. Share it to Files or iCloud Drive.")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        } icon: {
                            Image(systemName: "archivebox")
                                .foregroundStyle(Theme.teal)
                        }
                    }
                    .foregroundStyle(Theme.ink)

                    Button {
                        shareURL = store.exportCSVURL()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Export stash as CSV")
                                    .font(.body.weight(.semibold))
                                Text("A spreadsheet-friendly list of every entry (photos not included).")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        } icon: {
                            Image(systemName: "tablecells")
                                .foregroundStyle(Theme.teal)
                        }
                    }
                    .foregroundStyle(Theme.ink)
                } header: {
                    Text("Export")
                } footer: {
                    Text("Exports are created on your device — nothing leaves it until you choose where to share.")
                }

                Section("Import") {
                    Button {
                        showImporter = true
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Restore from backup file")
                                    .font(.body.weight(.semibold))
                                Text("Pick a Skeinkeeper backup JSON file, then choose to merge or replace.")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        } icon: {
                            Image(systemName: "square.and.arrow.down")
                                .foregroundStyle(Theme.terracotta)
                        }
                    }
                    .foregroundStyle(Theme.ink)

                    Button {
                        showCSVImport = true
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Import stash from spreadsheet")
                                    .font(.body.weight(.semibold))
                                Text("Pick a CSV (such as a Ravelry stash export), map the columns, and the rows become entries.")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        } icon: {
                            Image(systemName: "tablecells")
                                .foregroundStyle(Theme.teal)
                        }
                    }
                    .foregroundStyle(Theme.ink)
                }

                if let importMessage {
                    Section {
                        Label(importMessage, systemImage: "checkmark.circle")
                            .font(.subheadline)
                            .foregroundStyle(Theme.teal)
                    }
                }
            }
            .navigationTitle("Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $pending) { pending in
                ImportConfirmView(store: store, backup: pending.backup) { message in
                    importMessage = message
                    self.pending = nil
                }
            }
            .sheet(isPresented: $showCSVImport) {
                CSVImportFlowView(store: store) { message in
                    importMessage = message
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
        .background(shareSheet)
    }

    private var shareSheet: some View {
        Group {
            if let shareURL {
                ActivityView(items: [shareURL]) {
                    self.shareURL = nil
                }
            }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        guard let url = try? result.get().first else { return }
        let gainedAccess = url.startAccessingSecurityScopedResource()
        defer {
            if gainedAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard let data = try? Data(contentsOf: url),
              let backup = store.decodeBackup(data) else {
            importMessage = "That file doesn't look like a Skeinkeeper backup."
            return
        }
        pending = PendingImport(backup: backup)
    }
}

// MARK: - Pending import wrapper

struct PendingImport: Identifiable {
    let id = UUID()
    let backup: StashStore.BackupFile
}

// MARK: - Import confirmation

struct ImportConfirmView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: StashStore
    let backup: StashStore.BackupFile
    let onRestore: (String) -> Void

    private var exportedText: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: backup.exportedAt)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Backup contents") {
                    LabeledContent("Yarn entries", value: "\(backup.entries.count)")
                    LabeledContent("Projects", value: "\(backup.projects.count)")
                    LabeledContent("Photos", value: "\(backup.photos.count)")
                    LabeledContent("Exported", value: exportedText)
                }

                Section {
                    Button("Merge into current stash") {
                        let result = store.restore(backup, mode: .merge)
                        onRestore("Merged \(result.entries) entries and \(result.projects) projects.")
                    }
                    Button("Replace everything", role: .destructive) {
                        let result = store.restore(backup, mode: .replace)
                        onRestore("Restored \(result.entries) entries, \(result.projects) projects and \(result.photos) photos.")
                    }
                } header: {
                    Text("How should it be applied?")
                } footer: {
                    Text("Merge keeps your current yarn and updates matching entries. Replace clears the current stash and projects first, then restores the backup.")
                }
            }
            .navigationTitle("Restore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Share sheet

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let onComplete: (() -> Void)?

    init(items: [Any], onComplete: (() -> Void)? = nil) {
        self.items = items
        self.onComplete = onComplete
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onComplete: onComplete)
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in
            context.coordinator.onComplete?()
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}

    final class Coordinator {
        let onComplete: (() -> Void)?
        init(onComplete: (() -> Void)?) {
            self.onComplete = onComplete
        }
    }
}