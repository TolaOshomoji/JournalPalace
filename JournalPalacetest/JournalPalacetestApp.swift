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

    // set up SwiftData - only uses CloudKit if iCloud is actually available
    // on a free dev account FileManager.ubiquityIdentityToken is nil so we
    // skip the CloudKit attempt entirely and avoid the entitlement console spam
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([
            JournalEntry.self,
            RoomSummary.self,
            RoomSummaryHistory.self,
            UserProfile.self
        ])

        let cloudKitID = "iCloud.dev.oshomoji.JournalPalacetest"

        // only try CloudKit if the device actually has an iCloud account signed in
        // AND the app has the required entitlements (paid dev account)
        let iCloudAvailable = FileManager.default.ubiquityIdentityToken != nil

        if iCloudAvailable {
            if let cloudContainer = try? ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(
                    schema: schema,
                    isStoredInMemoryOnly: false,
                    cloudKitDatabase: .private(cloudKitID)
                )]
            ) {
                #if DEBUG
                print("[SwiftData] Using CloudKit-backed container")
                #endif
                return cloudContainer
            }
        }

        // local-only storage - used on free dev accounts and simulator
        #if DEBUG
        print("[SwiftData] Using local-only container")
        #endif
        return try! ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)]
        )
    }

    // in debug mode the app talks directly to HuggingFace using the key
    // from Secrets.xcconfig. In release it goes through my proxy server
    // so the API key never ends up in the app binary.
    private static func makeGenerationService() -> ExhibitGenerationService {
        let modelID  = APIKeys.huggingFaceModelID
        let provider = APIKeys.huggingFaceProvider

        let imageService: any AIImageServiceProtocol

        #if DEBUG
        imageService = HuggingFaceImageService(
            apiKey:   APIKeys.huggingFaceAPIKey,
            modelID:  modelID,
            provider: provider
        )
        #else
        imageService = ProxyImageService(
            proxyURL:    APIKeys.proxyURL,
            proxySecret: APIKeys.proxySecret,
            modelID:     modelID,
            provider:    provider
        )
        #endif

        return ExhibitGenerationService(
            aiService:  imageService,
            summarizer: SmartSummarizationService(apiKey: APIKeys.huggingFaceAPIKey)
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
