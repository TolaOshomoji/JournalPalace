//
//  ContentView.swift
//  JournalPalacetest
//
//  Created by Tola Oshomoji on 3/13/26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @AppStorage("isLoggedIn") private var isLoggedIn: Bool = false
    // Cross-check AppStorage against actual SwiftData profile
    @Query private var profiles: [UserProfile]

    var body: some View {
        // Only treat the user as logged-in if BOTH AppStorage says so
        // AND a UserProfile actually exists in SwiftData.
        // This prevents the login screen being permanently skipped after
        // the app data is wiped or on a fresh install.
        let hasProfile = !profiles.isEmpty
        if isLoggedIn && hasProfile {
            MainTabView()
        } else {
            LoginView(isLoggedIn: $isLoggedIn)
                .onAppear {
                    // If SwiftData has no profile, reset AppStorage so login shows
                    if !hasProfile { isLoggedIn = false }
                }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [JournalEntry.self, RoomSummary.self, UserProfile.self], inMemory: true)
        .environment(ExhibitGenerationService(
            aiService: MockAIImageService()
        ))
}
