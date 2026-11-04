//
//  WIPDashboardView.swift
//  Untitled3
//

import SwiftUI

/// One glance at every active project, nearest deadline first.
struct WIPDashboardView: View {
    @ObservedObject var store: StashStore

    /// Active projects sorted by the nearest deadline; projects
    /// without a deadline follow, alphabetically.
    private var sortedProjects: [Project] {
        let active = store.projects.filter { !$0.isFinished }
        return active.sorted { a, b in
            switch (a.deadline, b.deadline) {
            case (let da?, let db?):
                if da != db { return da < db }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if sortedProjects.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 10) {
                        ForEach(sortedProjects) { project in
                            NavigationLink {
                                ProjectDetailView(projectID: project.id, store: store)
                            } label: {
                                WIPCard(project: project)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Header & empty state

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Work in progress")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(sortedProjects.isEmpty
                 ? "Nothing on the needles"
                 : "Every WIP, nearest deadline first")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checklist")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Nothing on the needles")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Text("Cast on from your pattern queue and it will show up here.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            NavigationLink {
                PatternQueueView(store: store)
            } label: {
                Label("Open pattern queue", systemImage: "bookmark")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.teal))
                    .foregroundStyle(.white)
            }
        }
        .padding(.vertical, 48)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .padding(.top, 24)
    }
}

// MARK: - Card

private struct WIPCard: View {
    let project: Project

    private struct CaptionPart {
        let text: String
        let color: Color
        let bold: Bool
    }

    private var captionParts: [CaptionPart] {
        var parts: [CaptionPart] = []
        if let needle = project.needleSize, !needle.isEmpty {
            parts.append(CaptionPart(text: needle, color: Theme.muted, bold: false))
        }
        if let progress = project.progressPercent {
            parts.append(CaptionPart(text: "\(Int(min(100, max(0, progress))))% complete", color: Theme.teal, bold: true))
        }
        if let caption = project.deadlineCaption {
            parts.append(CaptionPart(text: caption.text, color: caption.overdue ? Theme.terracotta : Theme.teal, bold: true))
        }
        let photoCount = project.photoFiles?.count ?? 0
        parts.append(CaptionPart(text: photoCount == 1 ? "1 photo" : "\(photoCount) photos", color: Theme.muted, bold: false))
        return parts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(project.craft.rawValue)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
                Text(project.name.isEmpty ? "Untitled project" : project.name)
                    .font(.system(.title3, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }

            progressTrack

            HStack(spacing: 4) {
                ForEach(Array(captionParts.enumerated()), id: \.offset) { index, part in
                    if index > 0 {
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(Theme.muted)
                    }
                    Text(part.text)
                        .font(.caption2.weight(part.bold ? .semibold : .regular))
                        .foregroundStyle(part.color)
                }
            }
            .lineLimit(1)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    /// A thin teal bar; the fill shows the tracked progress, or an
    /// empty track when progress is not tracked for this project.
    private var progressTrack: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.tealSoft)
                if let progress = project.progressPercent {
                    Capsule()
                        .fill(Theme.teal)
                        .frame(width: geo.size.width * min(1, max(0, progress) / 100))
                }
            }
        }
        .frame(height: 4)
        .accessibilityLabel(progressAccessibility)
    }

    private var progressAccessibility: String {
        if let progress = project.progressPercent {
            return "Progress \(Int(min(100, max(0, progress)))) percent"
        }
        return "Progress not tracked"
    }
}

#Preview {
    NavigationStack {
        WIPDashboardView(store: StashStore())
    }
}