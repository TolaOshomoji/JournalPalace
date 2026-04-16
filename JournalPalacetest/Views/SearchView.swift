// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// SearchView.swift
// The history/search page. I wanted it to look like the save slots in
// Persona 5 so each entry shows up as a numbered card you can tap to read.
// You can filter by emotion or search by keyword.

import SwiftUI
import SwiftData

struct SearchView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \JournalEntry.date, order: .reverse) private var entries: [JournalEntry]

    @State private var searchText: String = ""
    @State private var selectedEntry: JournalEntry? = nil
    @State private var entryToEdit:   JournalEntry? = nil
    @State private var filterEmotion: Emotion? = nil
    @State private var entryToDelete: JournalEntry? = nil
    @State private var showDeleteConfirm = false

    private var filteredEntries: [JournalEntry] {
        var result = entries.filter { $0.isConfirmed }
        if let emotion = filterEmotion {
            result = result.filter { $0.emotion == emotion.rawValue }
        }
        if !searchText.isEmpty {
            result = result.filter {
                $0.text.localizedCaseInsensitiveContains(searchText) ||
                $0.emotionEnum.rawValue.localizedCaseInsensitiveContains(searchText) ||
                $0.date.formatted().localizedCaseInsensitiveContains(searchText)
            }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Persona 5-inspired dark red-black background
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.02, blue: 0.02),
                        Color(red: 0.05, green: 0.03, blue: 0.08)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                // Diagonal speed lines (P5 aesthetic)
                GeometryReader { geo in
                    Canvas { ctx, size in
                        for i in stride(from: -size.height, through: size.width + size.height, by: 40) {
                            var path = Path()
                            path.move(to: CGPoint(x: i, y: 0))
                            path.addLine(to: CGPoint(x: i + size.height * 0.4, y: size.height))
                            ctx.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 1)
                        }
                    }
                }
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Search header
                    searchHeader

                    // Emotion filter chips
                    emotionFilterRow

                    // Entry count
                    HStack {
                        Text("\(filteredEntries.count) ENTRIES FOUND")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color(red: 0.9, green: 0.1, blue: 0.1))
                            .tracking(2)
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)

                    // Save slot list
                    if filteredEntries.isEmpty {
                        emptyState
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(filteredEntries.enumerated()), id: \.element.id) { index, entry in
                                    P5SaveSlot(entry: entry, slotNumber: index + 1)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 4)
                                        .onTapGesture { selectedEntry = entry }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                            Button(role: .destructive) {
                                                entryToDelete = entry
                                                showDeleteConfirm = true
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }

                                            Button {
                                                entryToEdit = entry
                                            } label: {
                                                Label("Edit", systemImage: "pencil")
                                            }
                                            .tint(Color(red: 0.2, green: 0.4, blue: 0.9))
                                        }
                                }
                            }
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(item: $selectedEntry) { entry in
                EntryInspectView(entry: entry, onEdit: { entryToEdit = entry })
            }
            .sheet(item: $entryToEdit) { entry in
                EditEntryView(entry: entry)
            }
            .confirmationDialog("Delete this entry?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let entry = entryToDelete {
                        deleteEntry(entry)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently remove the journal entry and its exhibit image.")
            }
        }
    }

    // MARK: - Sub-views

    private var searchHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Rectangle()
                    .fill(Color(red: 0.9, green: 0.1, blue: 0.1))
                    .frame(width: 4, height: 22)
                Text("MEMORY ARCHIVE")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .tracking(2)
            }

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color(red: 0.9, green: 0.1, blue: 0.1))
                    .font(.system(size: 14, weight: .bold))

                TextField("Search entries…", text: $searchText)
                    .foregroundStyle(.white)
                    .font(.system(size: 14, weight: .medium))
                    .tint(Color(red: 0.9, green: 0.1, blue: 0.1))

                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color(red: 0.9, green: 0.1, blue: 0.1).opacity(0.5), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var emotionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // All filter
                Button {
                    withAnimation { filterEmotion = nil }
                } label: {
                    Text("ALL")
                        .font(.system(size: 10, weight: .black))
                        .tracking(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(filterEmotion == nil ? Color(red: 0.9, green: 0.1, blue: 0.1) : Color.white.opacity(0.08))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }

                ForEach(Emotion.allCases, id: \.self) { emotion in
                    Button {
                        withAnimation {
                            filterEmotion = filterEmotion == emotion ? nil : emotion
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(emotion.icon)
                                .font(.system(size: 11))
                            Text(emotion.rawValue.uppercased())
                                .font(.system(size: 10, weight: .black))
                                .tracking(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(filterEmotion == emotion ? emotion.color : Color.white.opacity(0.08))
                        .foregroundStyle(filterEmotion == emotion ? .black : .white)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48, weight: .thin))
                .foregroundStyle(.white.opacity(0.2))
            Text("NO MEMORIES FOUND")
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.white.opacity(0.3))
                .tracking(3)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Delete

    private func deleteEntry(_ entry: JournalEntry) {
        // Delete associated image files from disk
        if let path = entry.exhibitImagePath {
            ImageStorageService.shared.delete(relativePath: path)
        }
        modelContext.delete(entry)
        try? modelContext.save()
    }
}

// MARK: - Image loading helper

private func loadEntryExhibitImage(_ entry: JournalEntry) -> UIImage? {
    if let path = entry.exhibitImagePath {
        let url = ImageStorageService.shared.fullURL(for: path)
        if let data = try? Data(contentsOf: url) { return UIImage(data: data) }
    }
    if let data = entry.exhibitImageData { return UIImage(data: data) }
    return nil
}

// MARK: - Persona 5 Save Slot

struct P5SaveSlot: View {
    let entry: JournalEntry
    let slotNumber: Int

    var body: some View {
        HStack(spacing: 0) {
            // Slot number panel
            ZStack {
                Rectangle()
                    .fill(entry.emotionEnum.color)
                    .frame(width: 48)

                VStack(spacing: 0) {
                    Text("No.")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.black.opacity(0.6))
                    Text(String(format: "%02d", slotNumber))
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(.black)
                }
            }
            .frame(width: 48, height: 86)

            // Middle: image + content
            HStack(spacing: 10) {
                // Exhibit thumbnail
                if let img = loadEntryExhibitImage(entry) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 70, height: 70)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 2))
                } else {
                    ZStack {
                        Rectangle()
                            .fill(entry.emotionEnum.color.opacity(0.15))
                            .frame(width: 70, height: 70)
                        Text(entry.emotionEnum.icon)
                            .font(.system(size: 30))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                }

                // Text content
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(entry.emotionEnum.rawValue.uppercased())
                            .font(.system(size: 9, weight: .black))
                            .foregroundStyle(entry.emotionEnum.color)
                            .tracking(1.5)
                        Spacer()
                        Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.4))
                    }

                    Text(entry.text.prefix(80) + (entry.text.count > 80 ? "…" : ""))
                        .font(.system(size: 12, design: .serif))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(2)
                        .lineSpacing(3)

                    Spacer()

                    HStack {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 40, height: 3)
                        Spacer()
                        Text("TAP TO INSPECT")
                            .font(.system(size: 8, weight: .black))
                            .foregroundStyle(.white.opacity(0.3))
                            .tracking(1.5)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(red: 0.1, green: 0.08, blue: 0.08))
            .frame(height: 86)

            // Right accent bar
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [entry.emotionEnum.color.opacity(0.8), entry.emotionEnum.color.opacity(0.2)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 4, height: 86)
        }
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(
            RoundedRectangle(cornerRadius: 3)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.4), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Entry Inspect View (sheet)

struct EntryInspectView: View {
    let entry: JournalEntry
    var onEdit: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showPanorama     = false
    @State private var showDeleteAlert  = false

    private var exhibitImage: UIImage? { loadEntryExhibitImage(entry) }

    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.04, blue: 0.04)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // P5-style header bar
                    HStack {
                        Rectangle()
                            .fill(entry.emotionEnum.color)
                            .frame(width: 6)
                            .frame(height: 40)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("JOURNAL ENTRY")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(entry.emotionEnum.color)
                                .tracking(2)
                            Text(entry.date.formatted(date: .complete, time: .omitted))
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white.opacity(0.6))
                                .padding(8)
                                .background(Color.white.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    // Exhibit image
                    if let img = exhibitImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(entry.emotionEnum.color.opacity(0.4), lineWidth: 2)
                            )
                    }

                    // Emotion badge + View in 3D
                    HStack(spacing: 10) {
                        Label(entry.emotionEnum.rawValue, systemImage: "tag.fill")
                            .font(.system(size: 12, weight: .black))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(entry.emotionEnum.color)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 4))

                        if exhibitImage != nil {
                            Button { showPanorama = true } label: {
                                Label("View in 3D", systemImage: "view.3d")
                                    .font(.system(size: 12, weight: .black))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(entry.emotionEnum.color.opacity(0.85), in: Capsule())
                            }
                        }
                    }

                    // Divider
                    Rectangle()
                        .fill(entry.emotionEnum.color.opacity(0.3))
                        .frame(height: 1)

                    // Journal text
                    Text(entry.text)
                        .font(.system(size: 15, design: .serif))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineSpacing(7)

                    // ── Edit / Delete action row ─────────────────────────────
                    HStack(spacing: 12) {
                        // Edit button
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                onEdit?()
                            }
                        } label: {
                            Label("Edit Entry", systemImage: "pencil")
                                .font(.system(size: 13, weight: .black))
                                .tracking(1)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    LinearGradient(
                                        colors: [Color(red: 0.9, green: 0.8, blue: 0.1),
                                                 Color(red: 1.0, green: 0.55, blue: 0.0)],
                                        startPoint: .leading, endPoint: .trailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }

                        // Delete button
                        Button {
                            showDeleteAlert = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .font(.system(size: 13, weight: .black))
                                .tracking(1)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color(red: 0.8, green: 0.1, blue: 0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }

                    Spacer(minLength: 40)
                }
                .padding(20)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .fullScreenCover(isPresented: $showPanorama) {
            if let img = exhibitImage {
                PanoramaRoomView(
                    roomTitle: entry.emotionEnum.roomName,
                    roomColor: entry.emotionEnum.color,
                    image: img
                )
            }
        }
        .confirmationDialog("Delete this entry?", isPresented: $showDeleteAlert, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                deleteEntry()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently remove the journal entry and its exhibit image.")
        }
    }

    private func deleteEntry() {
        if let path = entry.exhibitImagePath {
            ImageStorageService.shared.delete(relativePath: path)
        }
        modelContext.delete(entry)
        try? modelContext.save()
    }
}

// MARK: - Edit Entry View

struct EditEntryView: View {
    let entry: JournalEntry

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss

    @State private var editedText:    String
    @State private var editedEmotion: Emotion
    @State private var showSaved = false

    init(entry: JournalEntry) {
        self.entry = entry
        _editedText    = State(initialValue: entry.text)
        _editedEmotion = State(initialValue: entry.emotionEnum)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                LinearGradient(
                    colors: [
                        Color(red: 0.06, green: 0.04, blue: 0.04),
                        Color(red: 0.05, green: 0.03, blue: 0.08)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {

                        // Date header
                        HStack {
                            Rectangle()
                                .fill(editedEmotion.color)
                                .frame(width: 4, height: 20)
                            Text(entry.date.formatted(date: .complete, time: .omitted).uppercased())
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(.white.opacity(0.5))
                                .tracking(1.5)
                        }

                        // Emotion picker
                        VStack(alignment: .leading, spacing: 10) {
                            Text("EMOTION")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(.white.opacity(0.4))
                                .tracking(2)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Emotion.allCases, id: \.self) { emotion in
                                        Button {
                                            withAnimation(.spring(response: 0.25)) {
                                                editedEmotion = emotion
                                            }
                                        } label: {
                                            HStack(spacing: 5) {
                                                Text(emotion.icon)
                                                    .font(.system(size: 14))
                                                Text(emotion.rawValue)
                                                    .font(.system(size: 12, weight: .bold))
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                editedEmotion == emotion
                                                    ? emotion.color
                                                    : Color.white.opacity(0.08)
                                            )
                                            .foregroundStyle(editedEmotion == emotion ? .black : .white)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(
                                                        editedEmotion == emotion
                                                            ? emotion.color
                                                            : Color.white.opacity(0.12),
                                                        lineWidth: 1
                                                    )
                                            )
                                        }
                                    }
                                }
                            }
                        }

                        // Text editor
                        VStack(alignment: .leading, spacing: 10) {
                            Text("JOURNAL ENTRY")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(.white.opacity(0.4))
                                .tracking(2)

                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.white.opacity(0.06))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(editedEmotion.color.opacity(0.4), lineWidth: 1)
                                    )

                                TextEditor(text: $editedText)
                                    .foregroundStyle(.white)
                                    .font(.system(size: 15, design: .serif))
                                    .scrollContentBackground(.hidden)
                                    .padding(12)
                                    .frame(minHeight: 260)
                                    .tint(editedEmotion.color)
                            }
                            .frame(minHeight: 260)

                            // Character count
                            HStack {
                                Spacer()
                                Text("\(editedText.count) characters")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.3))
                            }
                        }

                        // Note — no regeneration
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle")
                                .foregroundStyle(.white.opacity(0.35))
                            Text("Editing will not regenerate the exhibit image.")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                        Spacer(minLength: 40)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color(red: 0.06, green: 0.04, blue: 0.04), for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.white.opacity(0.6))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveChanges() }
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(editedEmotion.color)
                        .disabled(editedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .overlay(alignment: .top) {
                if showSaved {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Changes saved")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.35), value: showSaved)
        }
    }

    // MARK: - Save (no image regeneration)

    private func saveChanges() {
        let trimmed = editedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        entry.text    = trimmed
        entry.emotion = editedEmotion.rawValue
        // Deliberately NOT touching exhibitImagePath / exhibitImageData — image stays as-is
        try? modelContext.save()

        withAnimation { showSaved = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            dismiss()
        }
    }
}

#Preview {
    SearchView()
        .modelContainer(for: [JournalEntry.self], inMemory: true)
}

