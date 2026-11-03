//
//  RowCounterView.swift
//  Untitled3
//
//  A session-only row counter for knitters and crocheters.
//

import SwiftUI

struct RowCounterView: View {
    @ObservedObject var store: StashStore

    @State private var selectedProjectID: UUID?
    @State private var rows = 0
    @State private var repeatCurrent = 1
    @State private var repeatTotal = 8

    private var activeProjects: [Project] {
        store.projects.filter { !$0.isFinished }
    }

    private var contextName: String {
        if let id = selectedProjectID,
           let project = store.projects.first(where: { $0.id == id }) {
            return project.name.isEmpty ? "Untitled project" : project.name
        }
        return "Standalone"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                contextChips

                countCard
                countButton
                repeatCard

                Text("Counts live for this session and are not saved to project data.")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.cream.ignoresSafeArea())
        .navigationTitle("Row counter")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.snappy) { reset() }
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .foregroundStyle(Theme.terracotta)
                }
                .accessibilityLabel("Reset counter")
            }
        }
        .onChange(of: selectedProjectID) { _, _ in
            reset()
        }
        .onChange(of: repeatTotal) { _, newTotal in
            if repeatCurrent > newTotal { repeatCurrent = 1 }
        }
    }

    // MARK: Sections

    private var contextChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Counting for")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.muted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("Standalone", isSelected: selectedProjectID == nil)
                        .onTapGesture {
                            withAnimation(.snappy) { selectedProjectID = nil }
                        }
                    ForEach(activeProjects) { project in
                        let name = project.name.isEmpty ? "Untitled project" : project.name
                        chip(name, isSelected: selectedProjectID == project.id)
                            .onTapGesture {
                                withAnimation(.snappy) { selectedProjectID = project.id }
                            }
                    }
                }
                .padding(.vertical, 2)
            }
            Text(contextName)
                .font(.caption2)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(_ title: String, isSelected: Bool) -> some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(isSelected ? Theme.teal : Theme.card))
            .foregroundStyle(isSelected ? Color.white : Theme.ink)
            .shadow(color: .black.opacity(isSelected ? 0.0 : 0.05), radius: 4, y: 2)
    }

    private var countCard: some View {
        VStack(spacing: 6) {
            Text("\(rows)")
                .font(.system(size: 88, weight: .bold, design: .serif))
                .foregroundStyle(Theme.teal)
                .contentTransition(.numericText())
                .animation(.spring(duration: 0.3), value: rows)
            Text("Rows completed")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private var countButton: some View {
        VStack(spacing: 8) {
            Button {
                rows += 1
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 92, height: 92)
                    .background(Circle().fill(Theme.terracotta))
                    .shadow(color: Theme.terracotta.opacity(0.35), radius: 10, y: 4)
            }
            Text("Tap to count a row")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var repeatCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 22) {
                roundButton("minus") {
                    if repeatCurrent > 1 { repeatCurrent -= 1 }
                }
                VStack(spacing: 2) {
                    Text("Repeat \(repeatCurrent)")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("of \(repeatTotal)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                .frame(minWidth: 110)
                roundButton("plus") {
                    repeatCurrent = repeatCurrent >= repeatTotal ? 1 : repeatCurrent + 1
                }
            }
            .frame(maxWidth: .infinity)
            Divider()
            Stepper(value: $repeatTotal, in: 1...99) {
                HStack {
                    Text("Repeats per round")
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(repeatTotal)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.teal)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private func roundButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline.weight(.bold))
                .foregroundStyle(Theme.teal)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.tealSoft))
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func reset() {
        rows = 0
        repeatCurrent = 1
    }
}

#Preview {
    NavigationStack {
        RowCounterView(store: StashStore())
    }
    .tint(Theme.teal)
}