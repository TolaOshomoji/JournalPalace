//
//  JournalPalacetestApp.swift
//  JournalPalacetest
//
//  Created by Tola Oshomoji on 3/13/26.
//

import SwiftUI
import SwiftData

@main
struct JournalPalacetestApp: App {

    // ── AI Service ──────────────────────────────────────────────────────────────
    // API key and model ID are read from Info.plist, injected at build time
    // from Secrets.xcconfig (which is in .gitignore — never committed).
    // To switch to mock for UI testing, comment out HuggingFaceImageService
    // and uncomment MockAIImageService below.
    @State private var generationService = ExhibitGenerationService(
        // aiService: MockAIImageService(delaySeconds: 1.5)
        aiService: HuggingFaceImageService(
            apiKey: APIKeys.huggingFaceAPIKey,
            modelID: APIKeys.huggingFaceModelID
        )
    )

    var body: some Scene {
        WindowGroup {
            LaunchScreenView()
                .environment(generationService)
        }
        .modelContainer(for: [JournalEntry.self, RoomSummary.self, UserProfile.self])
    }
}
