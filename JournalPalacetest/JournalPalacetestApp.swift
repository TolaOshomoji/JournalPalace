// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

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

    @State private var generationService = Self.makeGenerationService()
    private let container: ModelContainer = Self.makeContainer()

    // Always use local-only SwiftData for now.
    // CloudKit requires a paid Apple Developer account + iCloud capability
    // in the entitlements file. Until that's set up, forcing CloudKit causes
    // a fatal entitlement error on device even if iCloud is signed in.
    // Switching to CloudKit later is a one-line change here.
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([
            JournalEntry.self,
            RoomSummary.self,
            RoomSummaryHistory.self,
            UserProfile.self
        ])

        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        guard let container = try? ModelContainer(for: schema, configurations: [config]) else {
            fatalError("[SwiftData] Failed to create local ModelContainer.")
        }
        #if DEBUG
        print("[SwiftData] Using local-only container")
        #endif
        return container
    }

    // in debug mode the app talks directly to HuggingFace using the key
    // from Secrets.xcconfig. In release it goes through my proxy server
    // so the API key never ends up in the app binary.
    private static func makeGenerationService() -> ExhibitGenerationService {
        let modelID  = APIKeys.huggingFaceModelID
        let provider = APIKeys.huggingFaceProvider

        let imageService: any AIImageServiceProtocol
        let summarizer: any AISummarizationServiceProtocol

        #if DEBUG
        imageService = HuggingFaceImageService(
            apiKey:   APIKeys.huggingFaceAPIKey,
            modelID:  modelID,
            provider: provider
        )
        // debug builds call HuggingFace directly for summarization too
        summarizer = SmartSummarizationService(apiKey: APIKeys.huggingFaceAPIKey)
        #else
        imageService = ProxyImageService(
            proxyURL:    APIKeys.proxyURL,
            proxySecret: APIKeys.proxySecret,
            modelID:     modelID,
            provider:    provider
        )
        // release builds route summarization through the proxy too — key stays on the server
        summarizer = SmartProxySummarizationService(
            proxyURL:    APIKeys.proxyURL,
            proxySecret: APIKeys.proxySecret
        )
        #endif

        return ExhibitGenerationService(
            aiService:  imageService,
            summarizer: summarizer
        )
    }

    var body: some Scene {
        WindowGroup {
            LaunchScreenView()
                .environment(generationService)
        }
        .modelContainer(container)
    }
}
