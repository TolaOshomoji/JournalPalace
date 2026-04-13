// Views/JournalEntryView.swift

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
    @State private var characterCount: Int = 0

    private var hasPendingExhibit: Bool {
        generationService.pendingEntry != nil
    }

    private let maxCharacters = 2000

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
            if let entry = editingEntry {
                entryText = entry.text
                selectedEmotion = entry.emotionEnum
                characterCount = entry.text.count
            }
        }
        // Clear draft when the user accepts an exhibit
        .onChange(of: generationService.journalResetToken) { _, _ in
            guard editingEntry == nil else { return }
            entryText = ""
            selectedEmotion = .neutral
            characterCount = 0
        }
    }

    // MARK: - Sub-views

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
            Text(editingEntry == nil ? "Today's Entry" : "Editing Entry")
                .font(.system(size: 26, weight: .bold, design: .serif))
                .foregroundColor(.white)
        }
    }

    private var emotionSelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How are you feeling?")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))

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
                }
            }
        }
    }

    private var textEditorSection: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.07))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(selectedEmotion.color.opacity(0.4), lineWidth: 1.5)
                    )

                if entryText.isEmpty {
                    Text("Write about your day, your thoughts, your feelings…")
                        .foregroundColor(.white.opacity(0.3))
                        .font(.body)
                        .padding(16)
                }

                TextEditor(text: $entryText)
                    .scrollContentBackground(.hidden)
                    .foregroundColor(.white)
                    .font(.body)
                    .padding(12)
                    .frame(minHeight: 220)
                    .onChange(of: entryText) { _, newValue in
                        characterCount = newValue.count
                        if newValue.count > maxCharacters {
                            entryText = String(newValue.prefix(maxCharacters))
                        }
                    }
            }
            .frame(minHeight: 220)

            Text("\(characterCount)/\(maxCharacters)")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.4))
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
                    } else {
                        Image(systemName: "sparkles")
                        Text("Save Entry")
                    }
                }
                .font(.headline)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    Group {
                        if hasPendingExhibit || generationService.isGenerating {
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
                    color: hasPendingExhibit ? .clear : selectedEmotion.color.opacity(0.4),
                    radius: 10, x: 0, y: 5
                )
            }
            .disabled(generationService.isGenerating)

            // Inline warning when a pending exhibit blocks saving
            if hasPendingExhibit && !generationService.isGenerating {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                    Text("Accept or edit your current exhibit before saving a new entry.")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.orange)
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
                    .foregroundColor(isSelected ? .black : .white.opacity(0.6))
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

#Preview {
    NavigationStack {
        JournalEntryView()
            .environment(ExhibitGenerationService(
                aiService: HuggingFaceImageService(apiKey: "preview")
            ))
            .modelContainer(for: [JournalEntry.self], inMemory: true)
    }
}
