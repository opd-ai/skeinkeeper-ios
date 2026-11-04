//
//  OnboardingView.swift
//  Untitled3
//
//  First-launch onboarding: a welcome page, a sample-or-empty choice and a
//  three-step hint. The choice is applied once when the flow completes, so
//  the demo is only ever offered the first time the app opens.
//

import SwiftUI

struct OnboardingFlowView: View {
    @ObservedObject var store: StashStore
    var onComplete: () -> Void

    @State private var page = 0
    /// Whether the demo stash should be loaded when the flow completes.
    @State private var wantsSample = true

    var body: some View {
        VStack(spacing: 0) {
            if page > 0 {
                HStack {
                    Button {
                        withAnimation(.snappy) { page -= 1 }
                    } label: {
                        Label("Back", systemImage: "chevron.left")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.teal)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
            }
            Group {
                switch page {
                case 0: welcomePage
                case 1: choicePage
                default: hintsPage
                }
            }
            .transition(.opacity)
        }
        .animation(.snappy, value: page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream.ignoresSafeArea())
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    // MARK: Page 1 — welcome

    private var welcomePage: some View {
        VStack(spacing: 16) {
            Spacer()
            YarnBallMark()
            Text("Skeinkeeper")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("A calm home for your yarn stash. Everything stays on your device — no account, no cloud, no ads.")
                .font(.body)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Spacer()
            continueButton("Continue") {
                withAnimation(.snappy) { page = 1 }
            }
            pageDots
        }
    }

    // MARK: Page 2 — sample or empty

    private var choicePage: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 6)
            YarnBallMark()
                .scaleEffect(0.7)
            Text("How would you like to begin?")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("You can change this later — everything stays on your device.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Button {
                withAnimation(.snappy) { wantsSample = true }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(["Teal", "Mustard", "Terracotta", "Sage", "Navy"], id: \.self) { name in
                            Circle()
                                .fill(YarnColorPreset.preset(named: name)?.color ?? Theme.muted)
                                .frame(width: 18, height: 18)
                        }
                    }
                    Text("Start with a sample stash")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Ten skeins and two projects to explore — swap them for your own anytime.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    Text("Sample data — replace it anytime")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.tealSoft))
                        .foregroundStyle(Theme.teal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(wantsSample ? Theme.teal : .clear, lineWidth: 2))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy) { wantsSample = false }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Start with an empty stash")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Add your first skein in under a minute.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(!wantsSample ? Theme.teal : .clear, lineWidth: 2))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }
            .buttonStyle(.plain)

            Spacer()
            continueButton("Continue") {
                withAnimation(.snappy) { page = 2 }
            }
            pageDots
        }
        .padding(.horizontal, 24)
    }

    // MARK: Page 3 — three-step hint

    private var hintsPage: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("Three little habits")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            hintRow(icon: "plus.circle", title: "Add a skein", caption: "Name, weight, fiber, color and roughly how much is left.")
            hintRow(icon: "checklist", title: "Reserve it for a project", caption: "Yarn held for a WIP is marked and kept out of your free amounts.")
            hintRow(icon: "chart.pie", title: "Check Insights", caption: "See what you own, what it's worth and your stash-down momentum.")
            Text("Amounts are estimates you enter yourself — Skeinkeeper never measures your yarn.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Spacer()
            continueButton("Get started") { finish() }
            pageDots
        }
        .padding(.horizontal, 24)
    }

    // MARK: Pieces

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(index == page ? Theme.teal : Theme.teal.opacity(0.25))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.bottom, 10)
    }

    private func hintRow(icon: String, title: String, caption: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Theme.teal)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }

    private func continueButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Capsule().fill(Theme.teal))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 24)
    }

    private func finish() {
        if wantsSample {
            store.loadSampleData()
        }
        onComplete()
    }
}

#Preview {
    OnboardingFlowView(store: StashStore(), onComplete: {})
}