//
//  YarnListShareView.swift
//  Untitled3
//

import SwiftUI

// MARK: - Shareable yarn list document

/// The yarn list laid out as a static shareable document in the app's
/// cream, teal and terracotta style: every entry with its swatch, name,
/// weight, fiber, amount and location, plus the estimate footnote.
struct YarnListShareCard: View {
    let title: String
    let subtitle: String
    let entries: [YarnEntry]
    let pageCount: Int
    let pageIndex: Int
    let store: StashStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("YARN LIST")
                    .font(.caption.weight(.bold))
                    .kerning(1.5)
                    .foregroundStyle(Theme.teal)
                Text(title)
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(subtitle + (pageCount > 1 ? " · Page \(pageIndex) of \(pageCount)" : ""))
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }

            Divider()

            ForEach(entries) { entry in
                entryRow(entry)
                if entry.id != entries.last?.id {
                    Divider()
                }
            }

            Divider()

            Text("Skeinkeeper · Yardage figures are user-entered estimates.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(20)
        .background(Theme.cream)
    }

    private func entryRow(_ entry: YarnEntry) -> some View {
        HStack(spacing: 12) {
            swatch(for: entry)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(entry.fiber.isEmpty ? "Fiber not set" : entry.fiber)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                if let location = entry.location, !location.isEmpty {
                    Label(location, systemImage: "shippingbox")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(entry.displayWeight)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Theme.tealSoft))
                    .foregroundStyle(Theme.teal)
                Text("≈ \(entry.formattedAmount) \(entry.unit.rawValue)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.teal)
            }
        }
    }

    private func swatch(for entry: YarnEntry) -> some View {
        Group {
            if let fileName = entry.photoFiles.first, let image = store.loadImage(fileName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Rectangle().fill(entry.colorPreset?.color ?? Theme.teal)
                    if entry.isLeftover {
                        Image(systemName: "scissors")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: 1.5))
    }
}