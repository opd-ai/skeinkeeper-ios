//
//  AppLock.swift
//  Untitled3
//
//  The optional privacy lock: when enabled, the app sits behind Face ID
//  (with the device passcode as fallback) on launch and on every return
//  from the background. Toggled from Settings; persisted on-device.
//

import SwiftUI
import LocalAuthentication

// MARK: - Lock controller

@MainActor
final class AppLockController: ObservableObject {
    /// Whether the privacy lock is on, persisted on-device.
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }
    /// Whether the lock screen currently covers the app.
    @Published var isLocked: Bool
    /// Feedback shown under the lock toggle in Settings.
    @Published var settingsMessage: String?
    /// Feedback shown on the lock screen when unlocking fails.
    @Published var lockMessage: String?

    private static let enabledKey = "appLockEnabled"

    init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        _isEnabled = Published(initialValue: enabled)
        // When the lock is on, the app always starts locked.
        _isLocked = Published(initialValue: enabled)
    }

    /// Locks the app when the lock is enabled — used on return from the background.
    func lockIfEnabled() {
        guard isEnabled else { return }
        isLocked = true
    }

    /// Enables the lock only after a successful authentication, so the owner
    /// proves their identity at the moment they turn it on.
    func requestEnable() {
        authenticate(reason: "Enable the Skeinkeeper privacy lock") { success, message in
            if success {
                self.isEnabled = true
                self.isLocked = false
                self.settingsMessage = nil
            } else if let message {
                self.settingsMessage = message
            } else {
                self.settingsMessage = "The lock was not enabled."
            }
        }
    }

    /// Turns the lock off. The owner is already present in the app at this point.
    func disable() {
        isEnabled = false
        isLocked = false
        settingsMessage = nil
    }

    /// Unlocks the app with Face ID, falling back to the device passcode.
    func authenticateToUnlock() {
        authenticate(reason: "Unlock your stash") { success, message in
            if success {
                self.isLocked = false
                self.lockMessage = nil
            } else if let message {
                self.lockMessage = message
            }
        }
    }

    private func authenticate(reason: String, completion: @escaping (Bool, String?) -> Void) {
        let context = LAContext()
        context.localizedFallbackTitle = "Use passcode"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            completion(false, "Set up Face ID or a device passcode in Settings first.")
            return
        }
        // .deviceOwnerAuthentication tries Face ID (or Touch ID) first and
        // automatically offers the device passcode as the fallback.
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, evaluateError in
            DispatchQueue.main.async {
                if success {
                    completion(true, nil)
                } else {
                    completion(false, Self.message(for: evaluateError))
                }
            }
        }
    }

    /// User-facing failure text; nil when the user simply cancelled.
    private static func message(for error: Error?) -> String? {
        guard let error = error as? LAError else { return nil }
        switch error.code {
        case .userCancel, .systemCancel, .appCancel, .invalidContext:
            return nil
        case .biometryLockout:
            return "Biometrics are locked out — unlock with your passcode and try again."
        default:
            return nil
        }
    }
}

// MARK: - Lock screen

/// The full-screen lock shown while the app is locked: the app's cream
/// background with the yarn mark, the name, and a discreet unlock prompt.
/// Nothing about the stash is visible.
struct AppLockScreen: View {
    @ObservedObject var lock: AppLockController

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 10) {
                YarnBallMark()
                Text("Skeinkeeper")
                    .font(.system(.title, design: .serif).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("Your stash is locked")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(spacing: 10) {
                Button {
                    lock.authenticateToUnlock()
                } label: {
                    Label("Unlock", systemImage: "faceid")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 26)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Theme.teal))
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Unlock with Face ID")
                Text("or use your passcode")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                if let message = lock.lockMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Theme.terracotta)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.cream.ignoresSafeArea())
        .onAppear { lock.authenticateToUnlock() }
    }
}

// MARK: - Yarn ball mark

/// A simple line drawing of a ball of yarn in the app's teal.
struct YarnBallMark: View {
    var body: some View {
        ZStack {
            Circle().strokeBorder(lineWidth: 3)
            YarnBallStrands()
                .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .foregroundStyle(Theme.teal)
        .frame(width: 68, height: 68)
        .padding(24)
        .background(Circle().fill(Theme.tealSoft))
    }
}

/// The winding strands and loose tail inside the yarn mark.
struct YarnBallStrands: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        // A winding strand across the upper half.
        path.move(to: CGPoint(x: w * 0.16, y: h * 0.40))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.84, y: h * 0.40),
            control: CGPoint(x: w * 0.50, y: h * 0.72)
        )
        // A second strand across the middle.
        path.move(to: CGPoint(x: w * 0.16, y: h * 0.58))
        path.addQuadCurve(
            to: CGPoint(x: w * 0.84, y: h * 0.58),
            control: CGPoint(x: w * 0.50, y: h * 0.28)
        )
        // A loose tail trailing off the ball.
        path.move(to: CGPoint(x: w * 0.84, y: h * 0.58))
        path.addQuadCurve(
            to: CGPoint(x: w * 1.02, y: h * 0.72),
            control: CGPoint(x: w * 0.95, y: h * 0.60)
        )
        return path
    }
}