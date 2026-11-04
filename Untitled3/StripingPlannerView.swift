//
//  StripingPlannerView.swift
//  Untitled3
//

import SwiftUI

struct StripingPlannerView: View {
    let projectID: UUID
    @ObservedObject var store: StashStore
    @EnvironmentObject private var pro: ProManager

    @Environment(\.dismiss) private var dismiss
    @State private var shareImage: UIImage?
    @State private var showShare = false
    @State private var showPaywall = false

    private var project: Project? {
        store.projects.first { $0.id == projectID }
    }

    private struct PlanRow: Identifiable {
        let stop: StripeStop
        let entry: YarnEntry
        var id: UUID { stop.id }
    }

    private var meterFormat: FloatingPointFormatStyle<Double> {
        .number.precision(.fractionLength(0...1))
    }

    var body: some View {
        Group {
            if let project {
                content(for: project)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .sheet(isPresented: $showShare) {
            if let shareImage {
                StripingShareSheet(items: [shareImage])
            }
        }
    }

    private func content(for project: Project) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                previewCard(for: project)
                stopsSection(for: project)
                addColorSection(for: project)
                Text("Yardage figures are estimates computed from what you enter — not guarantees.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Striping planner")
        .navigationBarTitleDisplayMode(.inline)
        .proRibbon()
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if !pro.isPro {
                        showPaywall = true
                        return
                    }
                    shareImage = makeShareImage(for: project)
                    if shareImage != nil { showShare = true }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(planRows(for: project).isEmpty && pro.isPro)
                .accessibilityLabel("Share plan as image")
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Preview

    private func previewCard(for project: Project) -> some View {
        let rows = planRows(for: project)
        let totalStripes = rows.reduce(0) { $0 + $1.stop.stripeCount }
        let totalMeters = rows.reduce(0.0) { $0 + metersPerStripe($1) * Double($1.stop.stripeCount) }
        let shortRows = rows.filter { isShort($0) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Preview")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Spacer()
                if !rows.isEmpty {
                    Text("\(totalStripes) stripes · ≈ \(YarnEntry.formatAmount(totalMeters)) m")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }

            if rows.isEmpty {
                Text("No stripes planned yet — add a color below to see the bands stack up.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            } else {
                VStack(spacing: 3) {
                    ForEach(rows) { row in
                        ForEach(Array(0..<row.stop.stripeCount), id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(row.entry.colorPreset?.color ?? Theme.muted)
                                .frame(height: 12)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            if !shortRows.isEmpty {
                Label(
                    shortRows.count == 1 ? "1 color runs short of yarn" : "\(shortRows.count) colors run short of yarn",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.terracotta)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    // MARK: Stops

    private func stopsSection(for project: Project) -> some View {
        let rows = planRows(for: project)
        return Group {
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Colors in order")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    VStack(spacing: 10) {
                        ForEach(rows) { row in
                            stopRow(row, project: project)
                        }
                    }
                }
            }
        }
    }

    private func stopRow(_ row: PlanRow, project: Project) -> some View {
        let perStripe = metersPerStripe(row)
        let total = perStripe * Double(row.stop.stripeCount)
        let available = store.availableMeters(for: row.entry)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(row.entry.colorPreset?.color ?? Theme.muted)
                    .frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.entry.name.isEmpty ? "Untitled yarn" : row.entry.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text(row.entry.displayWeight)
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Button {
                    store.deleteStripe(row.stop, for: project.id)
                } label: {
                    Image(systemName: "minus.circle")
                        .font(.body)
                        .foregroundStyle(Theme.muted)
                }
                .accessibilityLabel("Remove this color")
            }

            Stepper(value: stopBinding(row.stop, project: project).stripeCount, in: 1...40) {
                Text("\(row.stop.stripeCount) \(row.stop.stripeCount == 1 ? "stripe" : "stripes")")
                    .font(.caption.weight(.semibold))
            }

            HStack {
                Text("Yarn per stripe")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Spacer()
                TextField("", value: stopBinding(row.stop, project: project).amountPerStripe, format: meterFormat)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.decimalPad)
                    .frame(width: 76)
                    .textFieldStyle(.roundedBorder)
                Text(row.entry.unit.rawValue)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }

            if row.stop.amountPerStripe <= 0 {
                Text("Enter how much yarn one stripe uses — the planner turns it into meters.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            } else {
                Text("≈ \(YarnEntry.formatAmount(perStripe)) m per stripe · ≈ \(YarnEntry.formatAmount(total)) m total · ≈ \(YarnEntry.formatAmount(available)) m free")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)

                if total > available + 0.01 {
                    Label(
                        "Runs short — needs ≈ \(YarnEntry.formatAmount(total)) m, only ≈ \(YarnEntry.formatAmount(available)) m free",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.terracotta)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.terracottaSoft))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private func stopBinding(_ stop: StripeStop, project: Project) -> Binding<StripeStop> {
        Binding(
            get: {
                store.project(id: project.id)?.stripes?.first { $0.id == stop.id } ?? stop
            },
            set: { store.updateStripe($0, for: project.id) }
        )
    }

    // MARK: Add color

    private func addColorSection(for project: Project) -> some View {
        let candidates = store.entries
            .filter { store.availableMeters(for: $0) > 0.001 }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
        return Group {
            if candidates.isEmpty {
                Text("No yarn with available amounts — add yarn or release a reservation to plan stripes.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            } else {
                let addColorLabel = Label("Add a color", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Theme.teal))
                    .foregroundStyle(.white)

                Group {
                    if pro.isPro {
                        Menu {
                            ForEach(candidates) { entry in
                                Button {
                                    store.addStripe(entryID: entry.id, for: project.id)
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(entry.colorPreset?.color ?? Theme.muted)
                                            .frame(width: 10, height: 10)
                                        Text("\(entry.name.isEmpty ? "Untitled yarn" : entry.name) · ≈ \(YarnEntry.formatAmount(store.availableMeters(for: entry))) m")
                                    }
                                }
                            }
                        } label: {
                            addColorLabel
                        }
                    } else {
                        // The planner is a Pro tool: the screen stays browsable,
                        // but adding colors opens the paywall until Pro is unlocked.
                        Button {
                            showPaywall = true
                        } label: {
                            addColorLabel
                        }
                    }
                }
            }
        }
    }

    // MARK: Computation

    private func planRows(for project: Project) -> [PlanRow] {
        (project.stripes ?? []).compactMap { stop in
            guard let entry = store.entry(id: stop.entryID) else { return nil }
            return PlanRow(stop: stop, entry: entry)
        }
    }

    private func metersPerStripe(_ row: PlanRow) -> Double {
        guard row.stop.amountPerStripe > 0 else { return 0 }
        return row.entry.meters(of: row.stop.amountPerStripe, in: row.entry.unit)
    }

    private func isShort(_ row: PlanRow) -> Bool {
        let total = metersPerStripe(row) * Double(row.stop.stripeCount)
        guard total > 0.01 else { return false }
        return total > store.availableMeters(for: row.entry) + 0.01
    }

    // MARK: Share as image

    struct ShareRow: Identifiable {
        let id = UUID()
        let name: String
        let color: Color
        let bands: Int
        let caption: String
    }

    private func makeShareImage(for project: Project) -> UIImage? {
        let rows = planRows(for: project)
        guard !rows.isEmpty else { return nil }
        let shareRows: [ShareRow] = rows.map { row in
            let perStripe = metersPerStripe(row)
            let total = perStripe * Double(row.stop.stripeCount)
            var caption: String
            if row.stop.amountPerStripe <= 0 {
                caption = "\(row.stop.stripeCount) stripes · amount not set"
            } else {
                caption = "\(row.stop.stripeCount) stripes · ≈ \(YarnEntry.formatAmount(perStripe)) m each · ≈ \(YarnEntry.formatAmount(total)) m total"
                if isShort(row) {
                    caption += " · short: ≈ \(YarnEntry.formatAmount(store.availableMeters(for: row.entry))) m free"
                }
            }
            return ShareRow(
                name: row.entry.name.isEmpty ? "Untitled yarn" : row.entry.name,
                color: row.entry.colorPreset?.color ?? Theme.muted,
                bands: row.stop.stripeCount,
                caption: caption
            )
        }
        let renderer = ImageRenderer(content: StripePlanShareView(projectName: project.name, rows: shareRows))
        renderer.scale = 2
        return renderer.uiImage
    }
}

// MARK: - Shareable plan image

private struct StripePlanShareView: View {
    let projectName: String
    let rows: [StripingPlannerView.ShareRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("STRIPING PLAN")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.teal)
                Text(projectName.isEmpty ? "Untitled project" : projectName)
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
            }
            VStack(spacing: 3) {
                ForEach(rows) { row in
                    ForEach(Array(0..<row.bands), id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(row.color)
                            .frame(height: 12)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(rows) { row in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(row.color)
                            .frame(width: 10, height: 10)
                        Text("\(row.name) — \(row.caption)")
                            .font(.caption)
                            .foregroundStyle(Theme.ink)
                    }
                }
            }
            Text("Estimates depend on the data you enter — not guarantees.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(24)
        .frame(width: 340, alignment: .leading)
        .background(Theme.cream)
    }
}

private struct StripingShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}