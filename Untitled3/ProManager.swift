//
//  ProManager.swift
//  Untitled3
//
//  Skeinkeeper Pro: a one-time unlock for the power tools — Compare yarns,
//  Held double, the Striping planner, printable tag PDFs and the Face ID
//  privacy lock. StoreKit 2, no account in the app; ownership is read from
//  the transaction entitlements on every launch, so Pro works offline too.
//

import SwiftUI
import StoreKit

// MARK: - Manager

@MainActor
final class ProManager: ObservableObject {
    /// The one-time non-consumable product. Configure this in App Store Connect
    /// (as a non-consumable on the app's bundle ID) for sandbox and live testing.
    static let productID = "com.organizationName.Untitled3.pro"

    @Published private(set) var isPro = false
    @Published private(set) var priceText: String?
    @Published private(set) var statusMessage: String?
    @Published private(set) var isWorking = false

    private var updatesTask: Task<Void, Never>?

    init() {
        // Listen for transaction updates (approvals, refunds, family sharing
        // changes) while the app runs.
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { await refreshEntitlements() }
        Task { await loadProduct() }
    }

    deinit {
        updatesTask?.cancel()
    }

    /// Fetches the Pro product so the paywall can show the real price.
    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.productID])
            if let product = products.first {
                priceText = product.displayPrice
                statusMessage = nil
            } else {
                statusMessage = "The Pro upgrade isn't set up for this build yet."
            }
        } catch {
            statusMessage = "Couldn't reach the App Store — every free feature still works."
        }
    }

    /// Reads ownership from the current entitlements — this is what keeps Pro
    /// active across launches and offline, without any app-side flag.
    func refreshEntitlements() async {
        var owned = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        isPro = owned
    }

    /// Starts the one-time purchase. Returns true when Pro became active.
    @discardableResult
    func purchase() async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            let products = try await Product.products(for: [Self.productID])
            guard let product = products.first else {
                statusMessage = "The Pro upgrade isn't available in this build yet."
                return false
            }
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                    statusMessage = isPro ? nil : "The purchase was received but couldn't be confirmed yet."
                    return isPro
                } else {
                    statusMessage = "The purchase couldn't be verified."
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                statusMessage = "Your purchase is pending approval — Pro unlocks automatically once it clears."
                return false
            @unknown default:
                return false
            }
        } catch {
            statusMessage = "The purchase didn't go through — try again in a moment."
            return false
        }
    }

    /// Restores a previous purchase from the same Apple ID.
    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessage = isPro
                ? "Pro unlocked — welcome back!"
                : "No previous Pro purchase was found on this Apple ID."
        } catch {
            statusMessage = "Restore didn't finish — check your connection and try again."
        }
    }
}

// MARK: - Pro ribbon

/// The small "PRO" badge shown subtly on locked features.
struct ProRibbon: View {
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "sparkle")
                .font(.caption2)
            Text("PRO")
                .font(.caption2.weight(.bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(Theme.terracotta))
        .accessibilityLabel("Skeinkeeper Pro feature")
    }
}

/// Puts a subtle Pro ribbon in the navigation bar while the feature is locked.
struct ProRibbonModifier: ViewModifier {
    @EnvironmentObject private var pro: ProManager

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !pro.isPro {
                    ProRibbon()
                }
            }
        }
    }
}

extension View {
    /// A subtle Pro ribbon in the navigation bar while the feature is locked.
    func proRibbon() -> some View {
        modifier(ProRibbonModifier())
    }
}

// MARK: - Paywall

/// Reached from any locked feature: the price, what's included, and restore.
struct ProPaywallView: View {
    @EnvironmentObject private var pro: ProManager
    @Environment(\.dismiss) private var dismiss

    private let features: [(icon: String, title: String, caption: String)] = [
        ("rectangle.split.2x1", "Compare yarns side by side", "Weights, fibers, dye lots and meters in one glance"),
        ("arrow.triangle.merge", "Held double math", "See what two marled yarns work up as"),
        ("paintpalette", "Striping planner", "Stack color bands for colorwork with yardage checks"),
        ("printer", "Printable tag PDFs", "Print skein tags straight from the Tags tab"),
        ("faceid", "Face ID privacy lock", "Keep your stash private behind Face ID")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if pro.isPro {
                        unlockedCard
                    } else {
                        offer
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(Theme.cream.ignoresSafeArea())
            .scrollContentBackground(.hidden)
            .navigationTitle("Skeinkeeper Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
        .tint(Theme.teal)
    }

    private var offer: some View {
        VStack(spacing: 16) {
            YarnBallMark()
                .padding(.top, 12)

            VStack(spacing: 5) {
                Text("Skeinkeeper Pro")
                    .font(.system(.title, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("Everything you love about your stash — plus the power tools.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                ForEach(features, id: \.title) { feature in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.teal)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(feature.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.ink)
                            Text(feature.caption)
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)

            Text(priceLine)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            Button {
                Task { await pro.purchase() }
            } label: {
                HStack(spacing: 8) {
                    if pro.isWorking {
                        ProgressView()
                            .tint(.white)
                    }
                    Text("Unlock Pro")
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Capsule().fill(pro.isWorking ? Theme.teal.opacity(0.6) : Theme.teal))
                .foregroundStyle(.white)
            }
            .disabled(pro.isWorking)

            Button {
                Task { await pro.restore() }
            } label: {
                Text("Restore purchases")
                    .font(.footnote)
                    .foregroundStyle(Theme.teal)
            }

            if let message = pro.statusMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.terracotta)
                    .multilineTextAlignment(.center)
            }

            Text("No subscription. No account. Purchases stay with your Apple ID.")
                .font(.caption2)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
    }

    private var priceLine: String {
        if let priceText = pro.priceText {
            return "\(priceText) — one-time, yours forever"
        }
        return "One-time purchase — yours forever"
    }

    private var unlockedCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal)
            Text("Pro is unlocked")
                .font(.system(.title2, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Every power tool is yours, on this Apple ID, on every device.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

#Preview {
    ProPaywallView()
        .environmentObject(ProManager())
}