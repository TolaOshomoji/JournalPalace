// Views/SearchView.swift
// Persona 5-inspired save-slot layout for journal entry history

import SwiftUI
import SwiftData

struct SearchView: View {
    @Query(sort: \JournalEntry.date, order: .reverse) private var entries: [JournalEntry]

    @State private var searchText: String = ""
    @State private var selectedEntry: JournalEntry? = nil
    @State private var filterEmotion: Emotion? = nil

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
                            .foregroundColor(Color(red: 0.9, green: 0.1, blue: 0.1))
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
                                }
                            }
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(item: $selectedEntry) { entry in
                EntryInspectView(entry: entry)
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
                    .foregroundColor(.white)
                    .tracking(2)
            }

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Color(red: 0.9, green: 0.1, blue: 0.1))
                    .font(.system(size: 14, weight: .bold))

                TextField("Search entries…", text: $searchText)
                    .foregroundColor(.white)
                    .font(.system(size: 14, weight: .medium))
                    .tint(Color(red: 0.9, green: 0.1, blue: 0.1))

                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.white.opacity(0.4))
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
                        .foregroundColor(.white)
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
                        .foregroundColor(filterEmotion == emotion ? .black : .white)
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
                .foregroundColor(.white.opacity(0.2))
            Text("NO MEMORIES FOUND")
                .font(.system(size: 14, weight: .black))
                .foregroundColor(.white.opacity(0.3))
                .tracking(3)
            Spacer()
        }
        .frame(maxWidth: .infinity)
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
                        .foregroundColor(.black.opacity(0.6))
                    Text(String(format: "%02d", slotNumber))
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundColor(.black)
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
                            .foregroundColor(entry.emotionEnum.color)
                            .tracking(1.5)
                        Spacer()
                        Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.4))
                    }

                    Text(entry.text.prefix(80) + (entry.text.count > 80 ? "…" : ""))
                        .font(.system(size: 12, design: .serif))
                        .foregroundColor(.white.opacity(0.8))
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
                            .foregroundColor(.white.opacity(0.3))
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
    @Environment(\.dismiss) private var dismiss
    @State private var showPanorama = false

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
                                .foregroundColor(entry.emotionEnum.color)
                                .tracking(2)
                            Text(entry.date.formatted(date: .complete, time: .omitted))
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white.opacity(0.6))
                                .padding(8)
                                .background(Color.white.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    // Exhibit image — clean, no overlay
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

                    // Emotion badge + View in 3D side by side
                    HStack(spacing: 10) {
                        Label(entry.emotionEnum.rawValue, systemImage: "tag.fill")
                            .font(.system(size: 12, weight: .black))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(entry.emotionEnum.color)
                            .foregroundColor(.black)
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

                    // Text
                    Text(entry.text)
                        .font(.system(size: 15, design: .serif))
                        .foregroundColor(.white.opacity(0.85))
                        .lineSpacing(7)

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
    }
}

#Preview {
    SearchView()
        .modelContainer(for: [JournalEntry.self], inMemory: true)
}
