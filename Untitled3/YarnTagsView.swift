//
//  YarnTagsView.swift
//  Untitled3
//
//  Printable yarn tags: a card per stash entry, exportable as a PDF
//  or as individual images. Generated on-device.
//

import SwiftUI
import UIKit

struct YarnTagsView: View {
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @State private var shareURL: URL?
    @State private var showPaywall = false

    private var entries: [YarnEntry] { store.entries }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("A printable card for every skein — share them all as one PDF, or share any tag as an image.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 4)

                if entries.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible())
                        ],
                        spacing: 12
                    ) {
                        ForEach(entries) { entry in
                            YarnTagCard(entry: entry, photo: firstPhoto(of: entry))
                                .contextMenu {
                                    Button {
                                        shareTagImage(entry)
                                    } label: {
                                        Label("Share tag image", systemImage: "square.and.arrow.up")
                                    }
                                }
                        }
                    }

                    Text("Tip: choose PDF in the share sheet to send tags straight to the printer.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .navigationTitle("Yarn tags")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    // Printing tags as a PDF is a Pro tool; the tags
                    // themselves stay free to view and share as images.
                    if !pro.isPro {
                        showPaywall = true
                        return
                    }
                    shareURL = Self.makeTagsPDF(entries: entries, photos: photosByEntry)
                } label: {
                    Label("Share as PDF", systemImage: "printer")
                        .overlay(alignment: .topTrailing) {
                            if !pro.isPro {
                                ProRibbon()
                                    .scaleEffect(0.8)
                                    .offset(x: 14, y: -5)
                            }
                        }
                }
                .disabled(entries.isEmpty && pro.isPro)
            }
        }
        .background(shareSheet)
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
        }
    }

    // MARK: Pieces

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tag")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(Theme.muted)
            Text("No tags yet")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Tags appear here for every skein in your stash.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 70)
    }

    private var photosByEntry: [UUID: UIImage] {
        var photos: [UUID: UIImage] = [:]
        for entry in entries {
            if let photo = firstPhoto(of: entry) {
                photos[entry.id] = photo
            }
        }
        return photos
    }

    private func firstPhoto(of entry: YarnEntry) -> UIImage? {
        entry.photoFiles.first.flatMap { store.loadImage($0) }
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

    /// Renders one tag card to a PNG file and hands it to the share sheet.
    private func shareTagImage(_ entry: YarnEntry) {
        let photo = firstPhoto(of: entry)
        let renderer = ImageRenderer(
            content: YarnTagCard(entry: entry, photo: photo)
                .frame(width: 340, height: 448)
        )
        renderer.scale = 3
        guard let image = renderer.uiImage,
              let data = image.pngData() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Skeinkeeper-Tag.png")
        do {
            try data.write(to: url, options: .atomic)
            shareURL = url
        } catch { /* sharing is best-effort */ }
    }

    // MARK: PDF export

    /// Letter-size page, four tags per page (2 × 2), rendered on-device.
    @MainActor
    static func makeTagsPDF(entries: [YarnEntry], photos: [UUID: UIImage]) -> URL? {
        let pageSize = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 40
        let cardSize = CGSize(width: 258, height: 340)
        let hGap: CGFloat = 16
        let vGap: CGFloat = 20

        var cardImages: [UIImage] = []
        for entry in entries {
            let renderer = ImageRenderer(
                content: YarnTagCard(entry: entry, photo: photos[entry.id])
                    .frame(width: cardSize.width, height: cardSize.height)
            )
            renderer.scale = 2
            if let image = renderer.uiImage {
                cardImages.append(image)
            }
        }
        guard !cardImages.isEmpty else { return nil }

        let pdfRenderer = UIGraphicsPDFRenderer(bounds: pageSize)
        let data = pdfRenderer.pdfData { context in
            var index = 0
            while index < cardImages.count {
                context.beginPage()
                for row in 0..<2 {
                    for col in 0..<2 {
                        guard index < cardImages.count else { break }
                        let x = margin + CGFloat(col) * (cardSize.width + hGap)
                        let y = margin + CGFloat(row) * (cardSize.height + vGap)
                        cardImages[index].draw(in: CGRect(origin: CGPoint(x: x, y: y), size: cardSize))
                        index += 1
                    }
                }
            }
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let stamp = formatter.string(from: Date())
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Skeinkeeper-Tags-\(stamp).pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

// MARK: - Tag card

/// One printable tag: large swatch or photo, then name, weight, fiber,
/// dye lot and remaining amount in the app's palette.
struct YarnTagCard: View {
    let entry: YarnEntry
    var photo: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle()
                        .fill(entry.colorPreset?.color ?? Theme.muted)
                        .overlay(
                            Image(systemName: "tortoise")
                                .font(.system(size: 38, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                        )
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1.55, contentMode: .fit)
            .clipped()

            VStack(alignment: .leading, spacing: 7) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    Text(entry.displayWeight)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                        .lineLimit(1)

                    if let lot = entry.dyeLot, !lot.isEmpty {
                        Text("Lot \(lot)")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.terracottaSoft))
                            .foregroundStyle(Theme.terracotta)
                            .lineLimit(1)
                    }
                }

                if !entry.fiber.isEmpty {
                    Text(entry.fiber)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                if let care = entry.careInstructions, !care.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "drop")
                            .font(.caption2.weight(.semibold))
                        Text(care)
                            .font(.caption)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Theme.terracotta)
                }

                Text("\(entry.formattedAmount) \(entry.unit.rawValue) remaining")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.teal)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }
}