//
//  FinishedGalleryView.swift
//  Untitled3
//

import SwiftUI

// MARK: - Finished gallery

struct FinishedGalleryView: View {
    @ObservedObject var store: StashStore
    @State private var remakeProjectID: UUID?

    private var finished: [Project] { store.finishedProjects }

    private var finishedGifts: [Project] {
        finished.filter { $0.isGift }
    }

    private var finishedOthers: [Project] {
        finished.filter { !$0.isGift }
    }

    private var totalGrams: Double {
        finished
            .compactMap(\.consumed)
            .flatMap { $0 }
            .reduce(0.0) { $0 + StashStore.grams(of: $1) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if finished.isEmpty {
                    emptyState
                } else {
                    if !finishedGifts.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Gifts")
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            galleryGrid(finishedGifts)
                        }
                    }
                    if !finishedOthers.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            if !finishedGifts.isEmpty {
                                Text("Finished")
                                    .font(.headline)
                                    .foregroundStyle(Theme.ink)
                            }
                            galleryGrid(finishedOthers)
                        }
                    }
                    footnote
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .preferredColorScheme(.light)
        .tint(Theme.teal)
        .navigationDestination(item: $remakeProjectID) { id in
            ProjectDetailView(projectID: id, store: store)
        }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Finished")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(finished.isEmpty
                 ? "Every finished project, celebrated here"
                 : "\(finished.count) \(finished.count == 1 ? "project" : "projects") · \(gramText(totalGrams)) of yarn")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Nothing finished yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Mark a project finished from its detail page and it will show up here with its photos and yarn.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 56)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }

    private var footnote: some View {
        Text("Yarn weights are recorded when each project is finished and are user-entered estimates.")
            .font(.caption2)
            .foregroundStyle(Theme.muted)
    }

    private func galleryGrid(_ projects: [Project]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            ForEach(projects) { project in
                NavigationLink {
                    ProjectDetailView(projectID: project.id, store: store)
                } label: {
                    FinishedCard(project: project, store: store)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        remakeProjectID = store.knitAgain(project).id
                    } label: {
                        Label("Knit it again", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
    }

    private func gramText(_ grams: Double) -> String {
        grams >= 1000
            ? String(format: "%.2f kg", grams / 1000)
            : String(format: "%.0f g", grams)
    }
}

// MARK: - Gallery card

private struct FinishedCard: View {
    let project: Project
    @ObservedObject var store: StashStore

    private var firstPhoto: String? {
        (project.photoFiles ?? []).first
    }

    private var swatchColors: [Color] {
        var seen: Set<UUID> = []
        return (project.consumed ?? []).compactMap { item in
            guard seen.insert(item.entryID).inserted else { return nil }
            return YarnColorPreset.preset(named: item.colorName)?.color ?? Theme.muted
        }
    }

    private var gramsText: String? {
        let grams = (project.consumed ?? []).reduce(0.0) { $0 + StashStore.grams(of: $1) }
        guard grams > 0.5 else { return nil }
        return grams >= 1000
            ? String(format: "%.2f kg used", grams / 1000)
            : String(format: "%.0f g used", grams)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let photo = firstPhoto {
                PhotoThumb(store: store, fileName: photo)
                    .frame(height: 118)
                    .frame(maxWidth: .infinity)
                    .clipped()
            } else {
                swatchArea
                    .frame(height: 118)
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if project.isGift {
                    Label(project.giftCaption ?? "Gift", systemImage: "gift.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.terracotta)
                        .lineLimit(1)
                }

                if let date = project.finishedDate {
                    Text(Self.dateText(date))
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }

                if let bench = project.benchTimeCaption {
                    Text(bench)
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }

                if let grams = gramsText {
                    Text(grams)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }
            .padding(12)
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var swatchArea: some View {
        let colors = swatchColors
        return Group {
            if colors.isEmpty {
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(Theme.muted.opacity(0.6))
            } else {
                HStack(spacing: -10) {
                    ForEach(Array(colors.prefix(4).enumerated()), id: \.offset) { index, color in
                        Circle()
                            .fill(color)
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                            .zIndex(Double(colors.count - index))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.tealSoft)
    }

    private static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

#Preview {
    NavigationStack {
        FinishedGalleryView(store: StashStore())
    }
}