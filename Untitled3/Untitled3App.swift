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
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lock)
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
                }
        }
    }
}