// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// ExhibitGenerationService.swift
// This is basically the brain of the app - it coordinates everything that
// happens after the user taps Save Entry.
// Phase 1 generates the individual exhibit image for the entry.
// Phase 2 only runs after the user taps Accept, and updates the room
// summary and Overall Room so confirmed entries are the only ones that count.

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class ExhibitGenerationService {

    var isGenerating: Bool = false      // true during Phase 1
    var isAccepting: Bool = false       // true during Phase 2 (after user taps Accept)
    var exhibitReady: Bool = false
    var summaryReady: Bool = false      // briefly true after Phase 2 - used to fire the museum notification
    var pendingEntry: JournalEntry?
    var allEntriesSnapshot: [JournalEntry] = []   // snapshot taken at save time, used in Phase 2
    var error: String?
    // I bump this UUID every time the user accepts an exhibit so JournalEntryView
    // knows to clear the text field
    var journalResetToken: UUID = UUID()
    // stored property (not computed) so @Observable actually fires SwiftUI updates
    var showExhibitTab: Bool = false

    private let aiService: any AIImageServiceProtocol
    private let summarizer: any AISummarizationServiceProtocol

    init(aiService: any AIImageServiceProtocol, summarizer: any AISummarizationServiceProtocol) {
        self.aiService = aiService
        self.summarizer = summarizer
    }

    // MARK: - Phase 1: just the exhibit image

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
                #if DEBUG
                print("📝 [Phase 1a] Summarizing entry (\(entry.text.split(separator: " ").count) words)…")
                #endif
                let summary = try await summarizer.summarize(text: entry.text, emotion: entry.emotionEnum)
                #if DEBUG
                print("✅ [Phase 1a] Summary: \(summary)")
                #endif
                // save the summary on the entry so Phase 2 can reuse it
                entry.summary = summary

                let prompt = PromptBuilder.exhibitPrompt(summary: summary, emotion: entry.emotionEnum)
                #if DEBUG
                print("🎨 [Phase 1b] Sending prompt to model:\n\(prompt)")
                #endif

                let imageURL = try await aiService.generateImage(prompt: prompt)
                #if DEBUG
                print("✅ [Phase 1b] Image URL received: \(imageURL)")
                #endif

                let imageData = try await aiService.fetchImageData(from: imageURL)
                #if DEBUG
                print("✅ [Phase 1b] Image data size: \(imageData.count) bytes")
                #endif

                entry.exhibitImageURL = imageURL.absoluteString
                if let relativePath = try? ImageStorageService.shared.save(data: imageData) {
                    entry.exhibitImagePath = relativePath
                    entry.exhibitImageData = nil  // no need to keep the blob in SwiftData
                } else {
                    entry.exhibitImageData = imageData  // file save failed, keep it in memory
                }

                try modelContext.save()
                #if DEBUG
                print("✅ [Phase 1] Entry saved to SwiftData")
                #endif

                isGenerating = false
                exhibitReady = true
                showExhibitTab = true
            } catch {
                #if DEBUG
                print("❌ [Phase 1] generateExhibit failed: \(error)")
                print("❌ [Phase 1] Localized: \(error.localizedDescription)")
                #endif
                self.error = error.localizedDescription
                isGenerating = false
                exhibitReady = false
                showExhibitTab = true
            }
        }
    }

    // MARK: - Phase 2: runs when user taps Accept

    func acceptExhibit(modelContext: ModelContext) {
        guard let entry = pendingEntry else { return }
        isAccepting = true
        exhibitReady = false
        error = nil

        Task { @MainActor in
            do {
                // grab summaries from entries with the same emotion + the new one
                let sameEmotionSummaries = allEntriesSnapshot
                    .filter { $0.emotion == entry.emotion && $0.id != entry.id }
                    .map { $0.summary ?? $0.text } + [entry.summary ?? entry.text]
                let roomPrompt = PromptBuilder.roomSummaryPrompt(
                    summaries: sameEmotionSummaries,
                    emotion: entry.emotionEnum
                )
                #if DEBUG
                print("🏛 [Phase 2a] Room summary prompt:\n\(roomPrompt)")
                #endif
                let roomImageURL = try await aiService.generateImage(prompt: roomPrompt)
                let roomImageData = try await aiService.fetchImageData(from: roomImageURL)
                #if DEBUG
                print("✅ [Phase 2a] Room summary image size: \(roomImageData.count) bytes")
                #endif
                upsertRoomSummary(emotion: entry.emotionEnum, imageData: roomImageData, entryCount: sameEmotionSummaries.count, context: modelContext)

                // now do the Overall Room with everything
                let allSummaries = allEntriesSnapshot.map { $0.summary ?? $0.text } + [entry.summary ?? entry.text]
                let overallPrompt = PromptBuilder.overallSummaryPrompt(summaries: allSummaries)
                #if DEBUG
                print("🌍 [Phase 2b] Overall summary prompt:\n\(overallPrompt)")
                #endif
                let overallURL = try await aiService.generateImage(prompt: overallPrompt)
                let overallData = try await aiService.fetchImageData(from: overallURL)
                #if DEBUG
                print("✅ [Phase 2b] Overall summary image size: \(overallData.count) bytes")
                #endif
                upsertRoomSummary(emotion: nil, imageData: overallData, entryCount: allSummaries.count, context: modelContext)

                entry.isConfirmed = true
                try modelContext.save()
                #if DEBUG
                print("✅ [Phase 2] Entry confirmed and saved to SwiftData")
                #endif

                pendingEntry = nil
                allEntriesSnapshot = []
                isAccepting = false
                showExhibitTab = false
                journalResetToken = UUID()
                summaryReady = true
            } catch {
                #if DEBUG
                print("❌ [Phase 2] acceptExhibit failed: \(error)")
                print("❌ [Phase 2] Localized: \(error.localizedDescription)")
                #endif
                self.error = error.localizedDescription
                isAccepting = false
                exhibitReady = true
                showExhibitTab = true
            }
        }
    }

    // MARK: - Edit & Regenerate - sends the entry back to the journal page

    func discardAndEdit() -> JournalEntry? {
        let entry = pendingEntry
        pendingEntry = nil
        allEntriesSnapshot = []
        exhibitReady = false
        summaryReady = false
        error = nil
        isGenerating = false
        isAccepting = false
        showExhibitTab = false
        return entry
    }

    // MARK: - Private helpers

    private func upsertRoomSummary(emotion: Emotion?, imageData: Data, entryCount: Int = 0, context: ModelContext) {
        let emotionRaw = emotion?.rawValue
        let descriptor = FetchDescriptor<RoomSummary>()
        let all = (try? context.fetch(descriptor)) ?? []

        let relativePath = try? ImageStorageService.shared.save(data: imageData)

        if let existing = all.first(where: { $0.emotion == emotionRaw }) {
            // archive the old image before overwriting it
            if existing.imagePath != nil || existing.imageData != nil {
                let historyEntry = RoomSummaryHistory(
                    emotion: existing.emotionEnum,
                    imagePath: existing.imagePath,
                    imageData: existing.imageData,
                    entryCount: entryCount
                )
                context.insert(historyEntry)
                #if DEBUG
                print("📚 [History] Archived previous \(emotion?.rawValue ?? "overall") room summary")
                #endif
            }
            existing.imagePath = relativePath
            existing.imageData = relativePath != nil ? nil : imageData
            existing.updatedAt = .now
        } else {
            // first time this room has ever been generated
            let imgData: Data? = relativePath != nil ? nil : imageData
            let summary = RoomSummary(emotion: emotion, imageData: imgData, imagePath: relativePath)
            context.insert(summary)
        }
    }
}
