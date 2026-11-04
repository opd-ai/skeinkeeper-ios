//
//  YarnPhotoWallView.swift
//  Untitled3
//

import SwiftUI

struct YarnPhotoWallView: View {
    @ObservedObject var store: StashStore

    @State private var filterWeight: YarnWeight?
    @State private var filterFamily: String?

    /// One tile per photo (or per photo-less skein) on the wall.
    private struct WallTile: Identifiable {
        let id: String
        let entryID: UUID?
        let projectID: UUID?
        let name: String
        let weightLabel: String
        let fileName: String?
        let swatchColor: Color
        let date: Date
        let height: CGFloat
    }

    private var unfilteredTiles: [WallTile] {
        let photoHeights: [CGFloat] = [168, 208, 152, 190]
        var tiles: [WallTile] = []
        var photoIndex = 0

        // Skein photos newest first; skeins without photos become swatch tiles.
        for entry in store.entries.sorted(by: { $0.dateAdded > $1.dateAdded }) {
            let files = entry.photoFiles.filter { !$0.isEmpty }
            if files.isEmpty {
                tiles.append(
                    WallTile(
                        id: "entry-\(entry.id.uuidString)-swatch",
                        entryID: entry.id,
                        projectID: nil,
                        name: entry.name.isEmpty ? "Untitled yarn" : entry.name,
                        weightLabel: entry.displayWeight,
                        fileName: nil,
                        swatchColor: entry.colorPreset?.color ?? Theme.teal,
                        date: entry.dateAdded,
                        height: 150
                    )
                )
            } else {
                for file in files {
                    tiles.append(
                        WallTile(
                            id: "entry-\(entry.id.uuidString)-\(file)",
                            entryID: entry.id,
                            projectID: nil,
                            name: entry.name.isEmpty ? "Untitled yarn" : entry.name,
                            weightLabel: entry.displayWeight,
                            fileName: file,
                            swatchColor: entry.colorPreset?.color ?? Theme.teal,
                            date: entry.dateAdded,
                            height: photoHeights[photoIndex % photoHeights.count]
                        )
                    )
                    photoIndex += 1
                }
            }
        }

        // Project photos join the same wall, newest first.
        for project in store.projects.sorted(by: { $0.dateCreated > $1.dateCreated }) {
            for file in (project.photoFiles ?? []).filter({ !$0.isEmpty }) {
                tiles.append(
                    WallTile(
                        id: "project-\(project.id.uuidString)-\(file)",
                        entryID: nil,
                        projectID: project.id,
                        name: project.name,
                        weightLabel: project.craft.rawValue,
                        fileName: file,
                        swatchColor: Theme.tealSoft,
                        date: project.dateCreated,
                        height: photoHeights[photoIndex % photoHeights.count]
                    )
                )
                photoIndex += 1
            }
        }

        return tiles.sorted { $0.date > $1.date }
    }

    private var tiles: [WallTile] {
        unfilteredTiles.filter { tile in
            if let weight = filterWeight, let entryID = tile.entryID,
               let entry = store.entries.first(where: { $0.id == entryID }) {
                if entry.weight != weight { return false }
            }
            if let family = filterFamily, let entryID = tile.entryID,
               let entry = store.entries.first(where: { $0.id == entryID }) {
                if entry.colorFamily != family { return false }
            }
            return true
        }
    }

    private var hasActiveFilters: Bool {
        filterWeight != nil || filterFamily != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                filterBar
                if tiles.isEmpty {
                    emptyWall
                } else {
                    wall
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Photo wall")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Your yarn, in pictures")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("\(tiles.count) \(tiles.count == 1 ? "photo" : "photos")")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterMenu(
                        title: filterWeight?.rawValue ?? "Weight",
                        icon: "scale.3d",
                        isActive: filterWeight != nil
                    ) {
                        Picker("Weight", selection: $filterWeight) {
                            Text("Any weight").tag(YarnWeight?.none)
                            ForEach(YarnWeight.allCases) { weight in
                                Text(weight.rawValue).tag(YarnWeight?.some(weight))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    filterMenu(
                        title: filterFamily ?? "Color",
                        icon: "paintpalette",
                        isActive: filterFamily != nil
                    ) {
                        Picker("Color", selection: $filterFamily) {
                            Text("Any color").tag(String?.none)
                            ForEach(YarnColorPreset.families, id: \.self) { family in
                                Text(family).tag(String?.some(family))
                            }
                        }
                        .pickerStyle(.inline)
                    }

                    if hasActiveFilters {
                        Button {
                            withAnimation(.snappy) {
                                filterWeight = nil
                                filterFamily = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(Theme.muted)
                        }
                        .accessibilityLabel("Clear filters")
                    }
                }
                .padding(.vertical, 2)
            }

            Text("Yardage and amounts are estimates you enter yourself — Skeinkeeper doesn't measure your yarn.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
    }

    private func filterMenu<Content: View>(
        title: String,
        icon: String,
        isActive: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Menu {
            content()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title)
                Image(systemName: "chevron.down")
                    .font(.caption2)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isActive ? Theme.teal : Theme.card))
            .foregroundStyle(isActive ? .white : Theme.ink)
        }
    }

    /// A two-column masonry wall: tiles flow into the shorter-feeling
    /// column using their planned heights.
    private var wall: some View {
        var left: [WallTile] = []
        var right: [WallTile] = []
        var leftHeight: CGFloat = 0
        var rightHeight: CGFloat = 0
        for tile in tiles {
            if leftHeight <= rightHeight {
                left.append(tile)
                leftHeight += tile.height + 12
            } else {
                right.append(tile)
                rightHeight += tile.height + 12
            }
        }

        return HStack(alignment: .top, spacing: 12) {
            LazyVStack(spacing: 12) {
                ForEach(left) { tile in
                    wallTile(tile)
                }
            }
            LazyVStack(spacing: 12) {
                ForEach(right) { tile in
                    wallTile(tile)
                }
            }
        }
    }

    @ViewBuilder
    private func wallTile(_ tile: WallTile) -> some View {
        Group {
            if let entryID = tile.entryID {
                NavigationLink {
                    YarnDetailView(entryID: entryID, store: store)
                } label: {
                    tileContent(tile)
                }
                .buttonStyle(.plain)
            } else if let projectID = tile.projectID {
                NavigationLink {
                    ProjectDetailView(projectID: projectID, store: store)
                } label: {
                    tileContent(tile)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func tileContent(_ tile: WallTile) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if let fileName = tile.fileName {
                    PhotoThumb(store: store, fileName: fileName)
                        .frame(height: tile.height)
                        .frame(maxWidth: .infinity)
                        .clipped()
                } else {
                    tile.swatchColor
                        .frame(height: tile.height)
                        .frame(maxWidth: .infinity)
                        .overlay(
                            Image(systemName: "scissors")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.55))
                        )
                }

                HStack(spacing: 6) {
                    Text(tile.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .shadow(color: .black.opacity(0.55), radius: 3, y: 1)
                    Text(tile.weightLabel)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.white.opacity(0.92)))
                        .foregroundStyle(Theme.teal)
                }
                .padding(8)
            }
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    private var emptyWall: some View {
        VStack(spacing: 8) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 36))
                .foregroundStyle(Theme.muted)
            Text("No photos on the wall yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Photos you add to skeins and projects appear here — the wall fills itself.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 8)
    }
}

#Preview {
    NavigationStack {
        YarnPhotoWallView(store: StashStore())
            .environmentObject(ProManager())
    }
}