//
//  Untitled3App.swift
//  Untitled3
//
//  Created by Neel Makhecha on 9/5/25.
//

import SwiftUI

@main
struct Untitled3App: App {
    @StateObject private var lock = AppLockController()
    @StateObject private var store = StashStore()
    @StateObject private var pro = ProManager()
    @StateObject private var sync = CloudSyncManager()
    @Environment(\.scenePhase) private var scenePhase

    /// The onboarding runs only once: the sample-or-empty choice is applied
    /// the first time the app opens and never offered again.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var showOnboarding = false

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .environmentObject(lock)
                .environmentObject(pro)
                .environmentObject(sync)
                .overlay {
                    if lock.isLocked {
                        AppLockScreen(lock: lock)
                            .transition(.opacity)
                    }
                }
                .animation(.snappy, value: lock.isLocked)
                .onChange(of: scenePhase) { _, phase in
                    // Lock whenever the app leaves the foreground.
                    if phase == .background {
                        lock.lockIfEnabled()
                    }
                    // Pull changes made on other devices when returning.
                    if phase == .active {
                        sync.refreshNow()
                    }
                }
                .fullScreenCover(isPresented: $showOnboarding) {
                    OnboardingFlowView(store: store) {
                        hasCompletedOnboarding = true
                    }
                }
                .onAppear {
                    sync.store = store
                    // Every synced data change schedules a debounced push.
                    store.onDataChange = { [weak sync] in sync?.pushSoon() }
                    sync.refreshNow()
                    if !hasCompletedOnboarding {
                        showOnboarding = true
                    }
                }
        }
    }
}