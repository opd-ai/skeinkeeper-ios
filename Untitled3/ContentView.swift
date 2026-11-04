//
//  ContentView.swift
//  Untitled3
//
//  Created by Neel Makhecha on 9/5/25.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var store: StashStore
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            StashHomeView(store: store)
                .tabItem {
                    Label("Stash", systemImage: "tortoise.fill")
                }
                .tag(0)
            ProjectsView(store: store)
                .tabItem {
                    Label("Projects", systemImage: "checklist")
                }
                .tag(1)
            WishlistView(store: store)
                .tabItem {
                    Label("Wishlist", systemImage: "bag")
                }
                .tag(2)
            YarnTagsView(store: store)
                .tabItem {
                    Label("Tags", systemImage: "tag")
                }
                .tag(3)
        }
        .tint(Theme.teal)
        .onOpenURL { url in
            // The Home Screen widgets deep-link to the Stash or Projects tab.
            if url.scheme == "skeinkeeper" {
                if url.host == "stash" {
                    selectedTab = 0
                }
                if url.host == "projects" {
                    selectedTab = 1
                }
            }
        }
    }
}

#Preview {
    ContentView(store: StashStore())
}