// Views/MuseumView.swift

import SwiftUI
import SwiftData
import SceneKit

// MARK: - Museum main view

struct MuseumView: View {
    @Query private var entries: [JournalEntry]
    @Query private var summaries: [RoomSummary]

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.05, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 4) {
                            Text("Journal Palace")
                                .font(.system(size: 30, weight: .bold, design: .serif))
                                .foregroundColor(.white)
                            Text("Your Museum of Memories")
                                .font(.subheadline.italic())
                                .foregroundColor(.white.opacity(0.5))
                        }
                        .padding(.top, 16)

                        // Overall Room (featured)
                        NavigationLink(destination: RoomDetailView(room: .overall, entries: entries, summaries: summaries)) {
                            OverallRoomCard(summary: overallSummary)
                        }
                        .buttonStyle(.plain)

                        // Emotion rooms grid
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                            spacing: 16
                        ) {
                            ForEach(Emotion.allCases, id: \.self) { emotion in
                                NavigationLink(destination: RoomDetailView(room: .emotion(emotion), entries: entries, summaries: summaries)) {
                                    EmotionRoomCard(
                                        emotion: emotion,
                                        entryCount: entries.filter { $0.emotion == emotion.rawValue && $0.isConfirmed }.count,
                                        summary: summaries.first(where: { $0.emotion == emotion.rawValue })
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .navigationBarHidden(true)
        }
    }

    private var overallSummary: RoomSummary? {
        summaries.first(where: { $0.emotion == nil })
    }
}

// MARK: - Museum Room enum

enum MuseumRoom {
    case overall
    case emotion(Emotion)

    var title: String {
        switch self {
        case .overall: return "Overall Room"
        case .emotion(let e): return e.roomName
        }
    }

    var color: Color {
        switch self {
        case .overall: return Color(red: 0.8, green: 0.7, blue: 1.0)
        case .emotion(let e): return e.color
        }
    }
}

// MARK: - Helper: load image from Documents or imageData

private func loadImage(from summary: RoomSummary?) -> UIImage? {
    guard let summary else { return nil }
    if let path = summary.imagePath {
        let url = ImageStorageService.shared.fullURL(for: path)
        if let data = try? Data(contentsOf: url) {
            return UIImage(data: data)
        }
    }
    if let data = summary.imageData { return UIImage(data: data) }
    return nil
}

private func loadExhibitImage(from entry: JournalEntry) -> UIImage? {
    if let path = entry.exhibitImagePath {
        let url = ImageStorageService.shared.fullURL(for: path)
        if let data = try? Data(contentsOf: url) { return UIImage(data: data) }
    }
    if let data = entry.exhibitImageData { return UIImage(data: data) }
    return nil
}

// MARK: - Overall Room Card

struct OverallRoomCard: View {
    let summary: RoomSummary?
    @State private var showPanorama = false

    private var summaryImage: UIImage? { loadImage(from: summary) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let img = summaryImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 180)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            } else {
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.2, green: 0.1, blue: 0.4), Color(red: 0.5, green: 0.3, blue: 0.8)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 180)
                    .overlay(
                        Image(systemName: "building.columns.fill")
                            .font(.system(size: 52))
                            .foregroundColor(.white.opacity(0.15))
                    )
            }

            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .frame(height: 180)

            VStack(alignment: .leading, spacing: 2) {
                Text("✦ FEATURED")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(2)
                Text("Overall Room")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundColor(.white)
                Text("Your complete journey")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(16)

            // 360° Enter button — top-right corner (only when image exists)
            if summaryImage != nil {
                VStack {
                    HStack {
                        Spacer()
                        Button { showPanorama = true } label: {
                            Label("Enter 360°", systemImage: "view.3d")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .padding(12)
                    }
                    Spacer()
                }
                .frame(height: 180)
            }
        }
        .frame(height: 180)
        .fullScreenCover(isPresented: $showPanorama) {
            if let img = summaryImage {
                PanoramaRoomView(roomTitle: "Overall Room",
                                 roomColor: Color(red: 0.8, green: 0.7, blue: 1.0),
                                 image: img)
            }
        }
    }
}

// MARK: - Emotion Room Card

struct EmotionRoomCard: View {
    let emotion: Emotion
    let entryCount: Int
    let summary: RoomSummary?
    @State private var showPanorama = false

    private var summaryImage: UIImage? { loadImage(from: summary) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let img = summaryImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 160)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                RoundedRectangle(cornerRadius: 16)
                    .fill(emotion.color.opacity(0.15))
                    .frame(height: 160)
                    .overlay(Text(emotion.icon).font(.system(size: 46)).opacity(0.4))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(emotion.color.opacity(0.3), lineWidth: 1))
            }

            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .frame(height: 160)

            VStack(alignment: .leading, spacing: 2) {
                Text(emotion.rawValue)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundColor(.white)
                Text("\(entryCount) \(entryCount == 1 ? "exhibit" : "exhibits")")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(12)

            // 360° Enter button — top-right corner
            if summaryImage != nil {
                VStack {
                    HStack {
                        Spacer()
                        Button { showPanorama = true } label: {
                            Image(systemName: "view.3d")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .padding(8)
                    }
                    Spacer()
                }
                .frame(height: 160)
            }
        }
        .frame(height: 160)
        .fullScreenCover(isPresented: $showPanorama) {
            if let img = summaryImage {
                PanoramaRoomView(roomTitle: emotion.roomName, roomColor: emotion.color, image: img)
            }
        }
    }
}

// MARK: - Room Detail View

struct RoomDetailView: View {
    let room: MuseumRoom
    let entries: [JournalEntry]
    let summaries: [RoomSummary]

    @State private var selectedEntry: JournalEntry? = nil
    @State private var showPanorama = false

    private var roomEntries: [JournalEntry] {
        switch room {
        case .overall:
            return entries.filter { $0.isConfirmed }.sorted { $0.date > $1.date }
        case .emotion(let e):
            return entries.filter { $0.emotion == e.rawValue && $0.isConfirmed }.sorted { $0.date > $1.date }
        }
    }

    private var roomSummary: RoomSummary? {
        switch room {
        case .overall: return summaries.first(where: { $0.emotion == nil })
        case .emotion(let e): return summaries.first(where: { $0.emotion == e.rawValue })
        }
    }

    private var summaryImage: UIImage? { loadImage(from: roomSummary) }

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.12).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Room header
                    VStack(alignment: .leading, spacing: 6) {
                        if case .emotion(let e) = room {
                            Text(e.icon).font(.system(size: 36))
                        }
                        Text(room.title)
                            .font(.system(size: 28, weight: .bold, design: .serif))
                            .foregroundColor(.white)
                    }
                    .padding(.top, 8)

                    // Summary image + 360° Enter button
                    if let img = summaryImage {
                        VStack(alignment: .leading, spacing: 8) {
                            // Header row: label on left, 360° button on right
                            HStack {
                                Text("Room Summary")
                                    .font(.caption)
                                    .foregroundColor(room.color)
                                    .tracking(1.5)
                                Spacer()
                                Button { showPanorama = true } label: {
                                    Label("Enter 360°", systemImage: "view.3d")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(room.color.opacity(0.85), in: Capsule())
                                }
                            }

                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .shadow(color: room.color.opacity(0.3), radius: 16)
                        }
                    } else {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(0.05))
                            .frame(height: 180)
                            .overlay(
                                VStack(spacing: 8) {
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.largeTitle)
                                        .foregroundColor(.white.opacity(0.2))
                                    Text("No summary yet")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.3))
                                }
                            )
                    }

                    // Individual exhibits
                    if roomEntries.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "tray")
                                .font(.largeTitle)
                                .foregroundColor(.white.opacity(0.2))
                            Text("No exhibits in this room yet.\nStart journaling to fill it!")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.4))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else {
                        Text("Exhibits (\(roomEntries.count))")
                            .font(.caption)
                            .foregroundColor(room.color)
                            .tracking(1.5)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(roomEntries) { entry in
                                ExhibitCard(entry: entry, accentColor: room.color)
                                    .onTapGesture { selectedEntry = entry }
                            }
                        }
                    }

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
            }
        }
        .navigationTitle(room.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(item: $selectedEntry) { entry in
            ExhibitDetailSheet(entry: entry)
        }
        .fullScreenCover(isPresented: $showPanorama) {
            if let img = summaryImage {
                PanoramaRoomView(roomTitle: room.title, roomColor: room.color, image: img)
            }
        }
    }
}

// MARK: - Exhibit Card (grid cell)

struct ExhibitCard: View {
    let entry: JournalEntry
    let accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let img = loadExhibitImage(from: entry) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 120)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(accentColor.opacity(0.1))
                    .frame(height: 120)
                    .overlay(
                        Text(entry.emotionEnum.icon)
                            .font(.system(size: 36))
                            .opacity(0.5)
                    )
            }

            Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))

            Text(entry.text.prefix(50) + (entry.text.count > 50 ? "…" : ""))
                .font(.system(size: 11, design: .serif))
                .foregroundColor(.white.opacity(0.7))
                .lineLimit(2)
        }
        .padding(10)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(accentColor.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Exhibit Detail Sheet

struct ExhibitDetailSheet: View {
    let entry: JournalEntry
    @Environment(\.dismiss) private var dismiss
    @State private var showPanorama = false

    private var exhibitImage: UIImage? { loadExhibitImage(from: entry) }

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.12).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text(entry.date.formatted(date: .complete, time: .omitted))
                            .font(.caption).foregroundColor(.white.opacity(0.5))
                        Spacer()
                        // View in 3D — only shown when exhibit image exists
                        if exhibitImage != nil {
                            Button { showPanorama = true } label: {
                                Label("View in 3D", systemImage: "view.3d")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(entry.emotionEnum.color.opacity(0.85), in: Capsule())
                            }
                        }
                        Label(entry.emotionEnum.rawValue, systemImage: "tag.fill")
                            .font(.caption)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(entry.emotionEnum.color.opacity(0.2))
                            .foregroundColor(entry.emotionEnum.color)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    }

                    if let img = exhibitImage {
                        Image(uiImage: img)
                            .resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: entry.emotionEnum.color.opacity(0.4), radius: 16)
                    }

                    Text("Journal Entry").font(.headline).foregroundColor(.white)
                    Text(entry.text)
                        .font(.system(size: 15, design: .serif))
                        .foregroundColor(.white.opacity(0.8)).lineSpacing(6)
                    Spacer(minLength: 40)
                }
                .padding(24)
            }
        }
        .presentationDragIndicator(.visible)
        .presentationDetents([.large])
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
    MuseumView()
        .modelContainer(for: [JournalEntry.self, RoomSummary.self], inMemory: true)
}
