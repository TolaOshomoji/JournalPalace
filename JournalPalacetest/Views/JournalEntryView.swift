// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// JournalEntryView.swift
// The page where users write their journal entries.
// I lock the text editor and emotion chips while an exhibit is generating
// so the user can't start a new entry until they accept the current one.

import SwiftUI
import SwiftData

struct JournalEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allEntries: [JournalEntry]
    @Environment(ExhibitGenerationService.self) private var generationService

    // When editing an existing (un-confirmed) entry, pass it in
    var editingEntry: JournalEntry? = nil

    @State private var entryText: String = ""
    @State private var selectedEmotion: Emotion = .neutral
    @State private var showValidationAlert: Bool = false
    @State private var showPendingAlert: Bool = false
    @State private var wordCount: Int = 0
    @FocusState private var editorFocused: Bool

    private var hasPendingExhibit: Bool {
        generationService.pendingEntry != nil
    }

    /// True whenever the journal page should be fully locked:
    /// generating, accepting room summaries, or exhibit is ready awaiting user decision.
    private var isLocked: Bool {
        generationService.isGenerating ||
        generationService.isAccepting ||
        generationService.exhibitReady
    }

    private var lockMessage: String {
        if generationService.isGenerating { return "Generating your exhibit…" }
        if generationService.isAccepting  { return "Updating your museum…" }
        if generationService.exhibitReady { return "Review your exhibit before writing a new entry" }
        return ""
    }

    var body: some View {
        ZStack {
            // Dark background
            Color(red: 0.07, green: 0.07, blue: 0.12)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    headerSection

                    // Emotion Selector
                    emotionSelector

                    // Text area
                    textEditorSection

                    // Save button
                    saveButton

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
        }
        .navigationTitle("New Entry")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .alert("Entry Required", isPresented: $showValidationAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please write something before saving.")
        }
        .alert("Exhibit Pending", isPresented: $showPendingAlert) {
            Button("Go to Exhibit") {
                // The tab switch is handled by MainTabView observing isGenerating/exhibitReady,
                // but we can post a notification to force-switch if needed.
                NotificationCenter.default.post(name: .goToExhibitTab, object: nil)
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("You already have a generated exhibit waiting for confirmation. Please accept or edit it before saving another entry.")
        }
        .onAppear {
            // force-kill the keyboard every time this tab appears while locked
            if isLocked { dismissKeyboard() }
            if let entry = editingEntry {
                entryText = entry.text
                selectedEmotion = entry.emotionEnum
                wordCount = entry.text.split(separator: " ").count
            }
        }
        // Clear draft when the user accepts an exhibit
        .onChange(of: generationService.journalResetToken) { _, _ in
            guard editingEntry == nil else { return }
            entryText = ""
            selectedEmotion = .neutral
            wordCount = 0
        }
        // Kill the keyboard the instant locking starts
        .onChange(of: isLocked) { _, locked in
            if locked { dismissKeyboard() }
        }
    }

    // UIKit-level keyboard dismissal - the only method that is 100%
    // reliable on all iOS versions and across tab switches
    private func dismissKeyboard() {
        editorFocused = false
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }

    // MARK: - Sub-views
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
            Text(editingEntry == nil ? "Today's Entry" : "Editing Entry")
                .font(.system(size: 26, weight: .bold, design: .serif))
                .foregroundStyle(.white)
        }
    }

    private var emotionSelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How are you feeling?")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                spacing: 10
            ) {
                ForEach(Emotion.allCases, id: \.self) { emotion in
                    EmotionChip(emotion: emotion, isSelected: selectedEmotion == emotion) {
                        withAnimation(.spring(response: 0.3)) {
                            selectedEmotion = emotion
                        }
                    }
                    .opacity(isLocked ? 0.4 : 1.0)
                }
            }
            .allowsHitTesting(!isLocked)
        }
    }

    private var textEditorSection: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(isLocked ? 0.03 : 0.07))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(
                                isLocked
                                    ? Color.white.opacity(0.1)
                                    : selectedEmotion.color.opacity(0.4),
                                lineWidth: 1.5
                            )
                    )

                if isLocked {
                    // when locked, replace the TextEditor entirely with a
                    // plain Text view - this is the only guaranteed way to
                    // prevent iOS from giving the keyboard focus to the editor
                    HStack(spacing: 8) {
                        if generationService.isGenerating || generationService.isAccepting {
                            ProgressView()
                                .tint(.white.opacity(0.4))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.white.opacity(0.3))
                        }
                        Text(lockMessage)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.3))
                            .multilineTextAlignment(.center)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 220, alignment: .center)
                } else {
                    if entryText.isEmpty {
                        Text("Write about your day, your thoughts, your feelings…")
                            .foregroundStyle(.white.opacity(0.3))
                            .font(.body)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $entryText)
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(.white)
                        .font(.body)
                        .padding(12)
                        .frame(minHeight: 220)
                        .focused($editorFocused)
                        .onChange(of: entryText) { _, newValue in
                            wordCount = newValue.split(separator: " ").count
                        }
                }
            }
            .frame(minHeight: 220)
            .allowsHitTesting(!isLocked)

            HStack {
                Text("\(wordCount) word\(wordCount == 1 ? "" : "s")")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.4))
                Spacer()
                Text("No limit — AI will summarize for you")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.25))
            }
        }
    }

    private var saveButton: some View {
        VStack(spacing: 10) {
            Button(action: {
                if hasPendingExhibit {
                    showPendingAlert = true
                    return
                }
                saveEntry()
            }) {
                HStack {
                    if generationService.isGenerating {
                        ProgressView()
                            .tint(.black)
                            .padding(.trailing, 4)
                        Text("Generating…")
                    } else if generationService.isAccepting {
                        ProgressView()
                            .tint(.black)
                            .padding(.trailing, 4)
                        Text("Updating Museum…")
                    } else {
                        Image(systemName: "sparkles")
                        Text("Save Entry")
                    }
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    Group {
                        if isLocked {
                            LinearGradient(
                                colors: [Color.gray.opacity(0.5), Color.gray.opacity(0.4)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        } else {
                            LinearGradient(
                                colors: [selectedEmotion.color, selectedEmotion.color.opacity(0.7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(
                    color: isLocked ? .clear : selectedEmotion.color.opacity(0.4),
                    radius: 10, x: 0, y: 5
                )
            }
            .disabled(isLocked)

            // Inline warning when locked
            if isLocked {
                HStack(spacing: 6) {
                    Image(systemName: generationService.exhibitReady ? "lock.fill" : "exclamationmark.triangle.fill")
                        .font(.caption)
                    Text(
                        generationService.exhibitReady
                            ? "Accept or tap \"Edit & Regenerate\" before saving a new entry."
                            : "Please wait until the current exhibit finishes generating."
                    )
                    .font(.caption)
                    .multilineTextAlignment(.center)
                }
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - Actions

    private func saveEntry() {
        let trimmed = entryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showValidationAlert = true
            return
        }

        let entry: JournalEntry
        if let existing = editingEntry {
            // Re-use existing entry (editing flow)
            existing.text = trimmed
            existing.emotion = selectedEmotion.rawValue
            existing.exhibitImageURL = nil
            existing.exhibitImageData = nil
            existing.isConfirmed = false
            entry = existing
        } else {
            entry = JournalEntry(text: trimmed, emotion: selectedEmotion)
            modelContext.insert(entry)
        }

        try? modelContext.save()
        generationService.generateExhibit(for: entry, allEntries: allEntries, modelContext: modelContext)
    }
}

// MARK: - Emotion Chip

struct EmotionChip: View {
    let emotion: Emotion
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(emotion.icon)
                    .font(.system(size: 22))
                Text(emotion.rawValue)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(isSelected ? .black : .white.opacity(0.6))
                    .lineLimit(1)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                isSelected
                ? emotion.color
                : Color.white.opacity(0.07)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? emotion.color : Color.white.opacity(0.1), lineWidth: 1)
            )
        }
    }
}

//#Preview {
//    NavigationStack {
//        JournalEntryView()
//            .environment(ExhibitGenerationService(
//                aiService: HuggingFaceImageService(apiKey: "preview")
//            ))
//            .modelContainer(for: [JournalEntry.self], inMemory: true)
//    }
//}
