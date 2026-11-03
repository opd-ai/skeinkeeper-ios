//
//  ContentView.swift
//  Untitled3
//
//  Created by Neel Makhecha on 9/5/25.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var store = StashStore()

    var body: some View {
        TabView {
            StashHomeView(store: store)
                .tabItem {
                    Label("Stash", systemImage: "tortoise.fill")
                }
            ProjectsView(store: store)
                .tabItem {
                    Label("Projects", systemImage: "checklist")
                }
            WishlistView(store: store)
                .tabItem {
                    Label("Wishlist", systemImage: "bag")
                }
        }
        .tint(Theme.teal)
    }
}

#Preview {
    ContentView()
}