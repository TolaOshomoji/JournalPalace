// Services/ExhibitGenerationService.swift
// Orchestrates entry exhibit + room summary generation.

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class ExhibitGenerationService {

    var isGenerating: Bool = false      // Phase 1: generating individual exhibit
    var isAccepting: Bool = false       // Phase 2: generating room summaries on accept
    var exhibitReady: Bool = false
    var pendingEntry: JournalEntry?
    var allEntriesSnapshot: [JournalEntry] = []   // stored so accept can use them
    var error: String?
    /// Bumped every time an exhibit is accepted — JournalEntryView observes this to clear its draft
    var journalResetToken: UUID = UUID()
    /// Stored (not computed) so @Observable fires SwiftUI updates reliably
    var showExhibitTab: Bool = false

    private let aiService: AIImageServiceProtocol

    init(aiService: AIImageServiceProtocol) {
        self.aiService = aiService
    }

    // MARK: - Phase 1: Generate individual exhibit image only

    func generateExhibit(
        for entry: JournalEntry,
        allEntries: [JournalEntry],
        modelContext: ModelContext
    ) {
        guard !isGenerating else { return }
        isGenerating = true
        exhibitReady = false
        error = nil
        pendingEntry = entry
        allEntriesSnapshot = allEntries
        showExhibitTab = true

        Task { @MainActor in
            do {
                // Phase 1: Individual exhibit image only
                let prompt = PromptBuilder.exhibitPrompt(entry: entry.text, emotion: entry.emotionEnum)
                print("🎨 [Phase 1] Sending prompt to model:\n\(prompt)")

                let imageURL = try await aiService.generateImage(prompt: prompt)
                print("✅ [Phase 1] Image URL received: \(imageURL)")

                let imageData = try await aiService.fetchImageData(from: imageURL)
                print("✅ [Phase 1] Image data size: \(imageData.count) bytes")

                entry.exhibitImageURL = imageURL.absoluteString
                entry.exhibitImageData = imageData  // in-memory fallback
                // Store relative path so image persists across app launches
                if let relativePath = try? ImageStorageService.shared.save(data: imageData) {
                    entry.exhibitImagePath = relativePath
                }

                try modelContext.save()
                print("✅ [Phase 1] Entry saved to SwiftData")

                isGenerating = false
                exhibitReady = true
                showExhibitTab = true
            } catch {
                print("❌ [Phase 1] generateExhibit failed: \(error)")
                print("❌ [Phase 1] Localized: \(error.localizedDescription)")
                self.error = error.localizedDescription
                isGenerating = false
                exhibitReady = false
                showExhibitTab = true
            }
        }
    }

    // MARK: - Accept exhibit + Phase 2: Generate room & overall summaries

    func acceptExhibit(modelContext: ModelContext) {
        guard let entry = pendingEntry else { return }
        isAccepting = true
        exhibitReady = false
        error = nil

        Task { @MainActor in
            do {
                // Phase 2a: Emotion room summary
                let sameEmotionEntries = allEntriesSnapshot
                    .filter { $0.emotion == entry.emotion && $0.id != entry.id }
                    .map(\.text) + [entry.text]
                let roomPrompt = PromptBuilder.roomSummaryPrompt(
                    entries: sameEmotionEntries,
                    emotion: entry.emotionEnum
                )
                print("🏛 [Phase 2a] Room summary prompt:\n\(roomPrompt)")
                let roomImageURL = try await aiService.generateImage(prompt: roomPrompt)
                let roomImageData = try await aiService.fetchImageData(from: roomImageURL)
                print("✅ [Phase 2a] Room summary image size: \(roomImageData.count) bytes")
                upsertRoomSummary(emotion: entry.emotionEnum, imageData: roomImageData, context: modelContext)

                // Phase 2b: Overall room summary
                let allTexts = allEntriesSnapshot.map(\.text) + [entry.text]
                let overallPrompt = PromptBuilder.overallSummaryPrompt(entries: allTexts)
                print("🌍 [Phase 2b] Overall summary prompt:\n\(overallPrompt)")
                let overallURL = try await aiService.generateImage(prompt: overallPrompt)
                let overallData = try await aiService.fetchImageData(from: overallURL)
                print("✅ [Phase 2b] Overall summary image size: \(overallData.count) bytes")
                upsertRoomSummary(emotion: nil, imageData: overallData, context: modelContext)

                // Now confirm the entry
                entry.isConfirmed = true
                try modelContext.save()
                print("✅ [Phase 2] Entry confirmed and saved to SwiftData")

                // Clear all state
                pendingEntry = nil
                allEntriesSnapshot = []
                isAccepting = false
                showExhibitTab = false
                journalResetToken = UUID()
            } catch {
                print("❌ [Phase 2] acceptExhibit failed: \(error)")
                print("❌ [Phase 2] Localized: \(error.localizedDescription)")
                self.error = error.localizedDescription
                isAccepting = false
                exhibitReady = true
                showExhibitTab = true
            }
        }
    }

    // MARK: - Discard / edit — returns entry back for re-editing
    func discardAndEdit() -> JournalEntry? {
        let entry = pendingEntry
        pendingEntry = nil
        allEntriesSnapshot = []
        exhibitReady = false
        error = nil
        isGenerating = false
        isAccepting = false
        showExhibitTab = false
        return entry
    }

    // MARK: - Helpers

    private func upsertRoomSummary(emotion: Emotion?, imageData: Data, context: ModelContext) {
        let emotionRaw = emotion?.rawValue
        let descriptor = FetchDescriptor<RoomSummary>()
        let all = (try? context.fetch(descriptor)) ?? []

        // Save image to Documents and get relative path
        let relativePath = try? ImageStorageService.shared.save(data: imageData)

        if let existing = all.first(where: { $0.emotion == emotionRaw }) {
            // Delete old file before replacing
            if let oldPath = existing.imagePath {
                ImageStorageService.shared.delete(relativePath: oldPath)
            }
            existing.imageData = imageData
            existing.imagePath = relativePath
            existing.updatedAt = .now
        } else {
            let summary = RoomSummary(emotion: emotion, imageData: imageData, imagePath: relativePath)
            context.insert(summary)
        }
    }
}
