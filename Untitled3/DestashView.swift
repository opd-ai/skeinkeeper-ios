//
//  DestashView.swift
//  Untitled3
//
//  The destash sheet: pick why yarn is leaving (gifted, sold or traded),
//  optionally note where it went, and optionally send only part of the skein.
//  Confirming records the destash and updates the stash.
//

import SwiftUI

struct DestashView: View {
    let entry: YarnEntry
    @ObservedObject var store: StashStore
    @Environment(\.dismiss) private var dismiss

    @State private var reason: DestashReason = .gifted
    @State private var note = ""
    @State private var partialOnly = false
    @State private var amountText = ""

    private var parsedAmount: Double? {
        guard partialOnly,
              let value = Double(amountText.replacingOccurrences(of: ",", with: ".")),
              value > 0 else { return nil }
        return value
    }

    private var canConfirm: Bool {
        guard partialOnly, let parsed = parsedAmount else { return true }
        return parsed <= entry.amount + 0.001
    }

    /// How many grams confirm would record: the whole entry, or the entered part.
    private var leavingGrams: Double {
        let amount = partialOnly ? (parsedAmount ?? 0) : entry.amount
        if entry.unit.family == .weight {
            return amount * entry.unit.factorToBase
        }
        let meters = amount * entry.unit.factorToBase
        return meters / entry.weight.metersPer100g * 100
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    reasonPicker
                    amountSection
                    noteField
                    confirmButton
                }
                .padding(16)
            }
            .background(Theme.cream.ignoresSafeArea())
            .scrollContentBackground(.hidden)
            .navigationTitle("Destash")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                if amountText.isEmpty {
                    amountText = YarnEntry.formatAmount(entry.amount)
                }
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Sections

    private var header: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(entry.colorPreset?.color ?? Theme.teal)
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name.isEmpty ? "Untitled yarn" : entry.name)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text("≈ \(entry.formattedAmount) \(entry.unit.rawValue) in the stash")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private var reasonPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Why is it leaving?")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            HStack(spacing: 8) {
                ForEach(DestashReason.allCases) { candidate in
                    Button {
                        withAnimation(.snappy) { reason = candidate }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: candidate.icon)
                            Text(candidate.rawValue)
                        }
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(reason == candidate ? Theme.teal : Theme.card))
                        .foregroundStyle(reason == candidate ? .white : Theme.ink)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var amountSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $partialOnly.animation(.snappy)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Only part of the skein")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.ink)
                    Text("Off by default — the whole skein leaves.")
                        .font(.caption2)
                        .foregroundStyle(Theme.muted)
                }
            }
            .tint(Theme.teal)

            if partialOnly {
                HStack(spacing: 10) {
                    Text("Amount")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    TextField("0", text: $amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                    Text(entry.unit.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                    Spacer(minLength: 0)
                }
                if !canConfirm {
                    Text("Enter how much is leaving — at most \(entry.formattedAmount) \(entry.unit.rawValue).")
                        .font(.caption2)
                        .foregroundStyle(Theme.terracotta)
                }
            }

            Text("≈ \(YarnEntry.formatAmount(leavingGrams)) g will leave your stash.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Where did it go?")
                .font(.caption)
                .foregroundStyle(Theme.muted)
            TextField("Optional note, e.g. to Priya", text: $note)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        }
    }

    private var confirmButton: some View {
        Button {
            store.destash(entry, reason: reason, note: note, amount: partialOnly ? parsedAmount : nil)
            dismiss()
        } label: {
            Label("Destash yarn", systemImage: "shippingbox.and.arrow.backward")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Capsule().fill(Theme.terracotta))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .disabled(!canConfirm)
    }
}

#Preview {
    DestashView(entry: YarnEntry(), store: StashStore())
}