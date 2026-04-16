// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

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
    // double-check SwiftData too because AppStorage can get out of sync
    // if the user clears all data or reinstalls the app
    @Query private var profiles: [UserProfile]

    var body: some View {
        // both conditions have to be true - if SwiftData has no profile
        // then we reset isLoggedIn and show the login screen again
        let hasProfile = !profiles.isEmpty
        if isLoggedIn && hasProfile {
            MainTabView()
        } else {
            LoginView(isLoggedIn: $isLoggedIn)
                .onAppear {
                    if !hasProfile { isLoggedIn = false }
                }
        }
    }
}

//#Preview {
//    ContentView()
//        .modelContainer(for: [JournalEntry.self, RoomSummary.self, UserProfile.self], inMemory: true)
//        .environment(ExhibitGenerationService(
//            aiService: MockAIImageService()
//        ))
//}
