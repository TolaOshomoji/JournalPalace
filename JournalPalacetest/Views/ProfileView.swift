// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// ProfileView.swift
// Shows the user's profile info and lets them edit it.
// Also has a debug-only section to wipe all data, which I use during testing.

import SwiftUI
import SwiftData
import PhotosUI

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var entries: [JournalEntry]

    @AppStorage("isLoggedIn") private var isLoggedIn = false
    @State private var isEditing = false
    @State private var editName = ""
    @State private var editUsername = ""
    @State private var editBio = ""
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var avatarImage: UIImage? = nil
    @State private var showResetConfirm = false

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.06, green: 0.06, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 28) {
                        // Avatar + name section
                        avatarSection

                        // Stats
                        statsRow

                        // Emotion breakdown
                        emotionBreakdown

                        // Edit section
                        if isEditing {
                            editForm
                        }

                        // Debug reset — only compiled/visible in DEBUG builds
                        #if DEBUG
                        debugResetSection
                        #endif

                        Spacer(minLength: 40)
                    }
                    .padding(.top, 20)
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Done" : "Edit") {
                        if isEditing { saveProfile() }
                        else { beginEditing() }
                        withAnimation { isEditing.toggle() }
                    }
                    .foregroundStyle(.yellow)
                    .fontWeight(.semibold)
                }
            }
            .onAppear { loadAvatarFromProfile() }
        }
    }

    // MARK: - Avatar Section

    private var avatarSection: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(colors: [.yellow.opacity(0.5), .orange.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .frame(width: 100, height: 100)

                if let img = avatarImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                } else {
                    Text(initials)
                        .font(.system(size: 36, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                }

                if isEditing {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        ZStack {
                            Circle()
                                .fill(Color.black.opacity(0.5))
                                .frame(width: 100, height: 100)
                            Image(systemName: "camera.fill")
                                .foregroundStyle(.white)
                                .font(.title2)
                        }
                    }
                    .onChange(of: selectedPhotoItem) { _, newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self),
                               let img = UIImage(data: data) {
                                avatarImage = img
                                profile?.avatarData = data
                                try? modelContext.save()
                            }
                        }
                    }
                }
            }

            VStack(spacing: 4) {
                Text(profile?.name.isEmpty == false ? profile!.name : "Curator")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(.white)

                if let username = profile?.username, !username.isEmpty {
                    Text("@\(username)")
                        .font(.subheadline)
                        .foregroundStyle(.yellow.opacity(0.8))
                }

                if let bio = profile?.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.system(size: 14, design: .serif))
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                        .italic()
                }
            }
        }
    }

    // MARK: - Stats Row

    private var statsRow: some View {
        let confirmedEntries = entries.filter { $0.isConfirmed }
        let totalEntries = confirmedEntries.count
        let streak = calculateStreak(entries: confirmedEntries)
        let uniqueEmotions = Set(confirmedEntries.map(\.emotion)).count

        return HStack(spacing: 0) {
            StatCell(value: "\(totalEntries)", label: "Entries")
            Divider()
                .background(Color.white.opacity(0.1))
                .frame(height: 40)
            StatCell(value: "\(streak)", label: "Day Streak")
            Divider()
                .background(Color.white.opacity(0.1))
                .frame(height: 40)
            StatCell(value: "\(uniqueEmotions)", label: "Emotions")
        }
        .padding(.vertical, 16)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .padding(.horizontal, 24)
    }

    // MARK: - Emotion Breakdown

    private var emotionBreakdown: some View {
        let confirmed = entries.filter { $0.isConfirmed }
        let total = max(confirmed.count, 1)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Emotion Breakdown")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)

            VStack(spacing: 10) {
                ForEach(Emotion.allCases, id: \.self) { emotion in
                    let count = confirmed.filter { $0.emotion == emotion.rawValue }.count
                    let pct = Double(count) / Double(total)
                    if count > 0 {
                        EmotionBar(emotion: emotion, count: count, pct: pct)
                    }
                }
            }
            .padding(.horizontal, 24)
        }
    }

    // MARK: - Edit Form

    private var editForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Profile")
                .font(.headline)
                .foregroundStyle(.white)

            VStack(spacing: 12) {
                ProfileField(label: "Name", text: $editName)
                ProfileField(label: "Username", text: $editUsername)
                ProfileField(label: "Bio", text: $editBio, isMultiline: true)
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .padding(.horizontal, 24)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Helpers

    private var initials: String {
        let n = profile?.name ?? ""
        let parts = n.split(separator: " ")
        if parts.count >= 2 {
            return String((parts[0].first ?? "J").uppercased() + (parts[1].first ?? "P").uppercased())
        }
        return String((n.first ?? "J").uppercased())
    }

    private func beginEditing() {
        editName = profile?.name ?? ""
        editUsername = profile?.username ?? ""
        editBio = profile?.bio ?? ""
    }

    private func saveProfile() {
        guard let profile else { return }
        profile.name = editName
        profile.username = editUsername
        profile.bio = editBio
        try? modelContext.save()
    }

    private func loadAvatarFromProfile() {
        if let data = profile?.avatarData {
            avatarImage = UIImage(data: data)
        }
    }

    private func calculateStreak(entries: [JournalEntry]) -> Int {
        let calendar = Calendar.current
        let sorted = entries
            .map { calendar.startOfDay(for: $0.date) }
            .sorted(by: >)
        guard !sorted.isEmpty else { return 0 }

        var streak = 1
        var current = sorted[0]
        for i in 1..<sorted.count {
            let prev = calendar.date(byAdding: .day, value: -1, to: current)!
            if calendar.isDate(sorted[i], inSameDayAs: prev) {
                streak += 1
                current = sorted[i]
            } else {
                break
            }
        }
        return streak
    }

    // MARK: - Debug Reset

    #if DEBUG
    private var debugResetSection: some View {
        VStack(spacing: 8) {
            Divider()
                .background(Color.white.opacity(0.1))
                .padding(.horizontal)

            Text("RESET ALL DATA")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.25))
                .tracking(3)

            Button(role: .destructive) {
                showResetConfirm = true
            } label: {
                Label("Clear All Data", systemImage: "trash.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(.red.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.2), lineWidth: 1))
            }
            .padding(.horizontal)
            .confirmationDialog(
                "Clear All Data?",
                isPresented: $showResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete Everything", role: .destructive) { resetAllData() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will delete all journal entries, exhibits, room summaries, and your profile. This cannot be undone.")
            }

            // Test logout — resets isLoggedIn to false WITHOUT deleting any data.
            // Use this to test the returning user flow in LoginView (Block 9).
            // Profile and all journal data stays in SwiftData.
            Button {
                isLoggedIn = false
            } label: {
                Label("Test Logout (keep data)", systemImage: "arrow.backward.circle")
                    .font(.subheadline.bold())
                    .foregroundStyle(.orange.opacity(0.8))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.orange.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.2), lineWidth: 1))
            }
            .padding(.horizontal)
        }
        .padding(.top, 8)
    }
    #endif

    private func resetAllData() {
        // 1. Delete image files from Documents directory
        ImageStorageService.shared.deleteAll(userID: nil)

        // 2. Delete all SwiftData records
        let entryDescriptor = FetchDescriptor<JournalEntry>()
        let allEntries = (try? modelContext.fetch(entryDescriptor)) ?? []
        allEntries.forEach { modelContext.delete($0) }

        let summaryDescriptor = FetchDescriptor<RoomSummary>()
        let allSummaries = (try? modelContext.fetch(summaryDescriptor)) ?? []
        allSummaries.forEach { modelContext.delete($0) }

        let profileDescriptor = FetchDescriptor<UserProfile>()
        let allProfiles = (try? modelContext.fetch(profileDescriptor)) ?? []
        allProfiles.forEach { modelContext.delete($0) }

        try? modelContext.save()

        // 3. Clear AppStorage so login screen shows again
        isLoggedIn = false
    }
}

// MARK: - Helper views

struct StatCell: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

struct EmotionBar: View {
    let emotion: Emotion
    let count: Int
    let pct: Double

    var body: some View {
        HStack(spacing: 10) {
            Text(emotion.icon)
                .font(.system(size: 16))
                .frame(width: 24)

            Text(emotion.rawValue)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 70, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 8)
                    Capsule()
                        .fill(emotion.color)
                        .frame(width: geo.size.width * pct, height: 8)
                }
            }
            .frame(height: 8)

            Text("\(count)")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 24, alignment: .trailing)
        }
    }
}

struct ProfileField: View {
    let label: String
    @Binding var text: String
    var isMultiline: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))

            if isMultiline {
                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(.white)
                    .frame(height: 80)
                    .padding(10)
                    .background(Color.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                TextField(label, text: $text)
                    .foregroundStyle(.white)
                    .tint(.yellow)
                    .padding(10)
                    .background(Color.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

#Preview {
    ProfileView()
        .modelContainer(for: [UserProfile.self, JournalEntry.self], inMemory: true)
}
