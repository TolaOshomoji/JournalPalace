// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// MainTabView.swift
// Root view after login. Has the custom tab bar at the bottom and handles
// all the cross-tab stuff like auto-switching to the Exhibit tab when
// generation starts and showing alerts when things finish.

import SwiftUI
import SwiftData

struct MainTabView: View {
    @Environment(ExhibitGenerationService.self) private var generationService
    @State private var selectedTab: AppTab = .journal
    @State private var showExhibitAlert: Bool = false
    @State private var showSummaryAlert: Bool = false
    @State private var showExhibitSheet: Bool = false
    @State private var editingEntry: JournalEntry? = nil

    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: Journal Entry
            NavigationStack {
                JournalEntryView(editingEntry: editingEntry)
                    .onAppear { editingEntry = nil }
            }
            .toolbar(.hidden, for: .tabBar)
            .tag(AppTab.journal)

            // Tab 2: Museum
            MuseumView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.museum)

            // Tab 3: Search / History
            SearchView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.search)

            // Tab 4: Profile
            ProfileView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.profile)

            // Tab 5 (temporary): Exhibit Generation
            NavigationStack {
                ExhibitGenerationView(
                    onAccepted: { selectedTab = .museum },
                    onEdit: { entry in
                        editingEntry = entry
                        selectedTab = .journal
                    }
                )
            }
            .toolbar(.hidden, for: .tabBar)
            .tag(AppTab.exhibit)
        }
        .accentColor(.yellow)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CustomTabBar(
                selectedTab: $selectedTab,
                showExhibitTab: Binding(
                    get: { generationService.showExhibitTab },
                    set: { _ in }
                )
            )
        }
        .ignoresSafeArea(.keyboard)
        // Auto-switch to exhibit the moment generation starts
        .onChange(of: generationService.isGenerating) { _, generating in
            if generating {
                selectedTab = .exhibit
            }
        }
        // Navigate to exhibit tab when exhibit becomes ready
        .onChange(of: generationService.exhibitReady) { _, ready in
            if ready && selectedTab != .exhibit {
                showExhibitAlert = true
            } else if ready {
                // already on exhibit tab – no alert needed
            }
        }
        // After accept the exhibit tab disappears – go to museum
        .onChange(of: generationService.showExhibitTab) { _, show in
            if !show && selectedTab == .exhibit {
                selectedTab = .museum
            }
        }
        // Also navigate to exhibit tab when an error occurs so user sees it
        .onChange(of: generationService.error) { _, errorMsg in
            if errorMsg != nil {
                selectedTab = .exhibit
            }
        }
        // Go to exhibit tab when journal's "Go to Exhibit" alert button is tapped
        .onReceive(NotificationCenter.default.publisher(for: .goToExhibitTab)) { _ in
            if generationService.showExhibitTab {
                selectedTab = .exhibit
            }
        }
        // Exhibit-ready alert when user is on another tab
        .alert("Your Exhibit Is Ready!", isPresented: $showExhibitAlert) {
            Button("See") { selectedTab = .exhibit }
            Button("Later", role: .cancel) {}
        } message: {
            Text("Your journal entry has been transformed into an exhibit. Tap 'See' to review it.")
        }
        // Museum updated alert — fires when Phase 2 (room summaries) finishes
        .onChange(of: generationService.summaryReady) { _, ready in
            if ready {
                showSummaryAlert = true
                generationService.summaryReady = false  // reset so it doesn't re-fire
            }
        }
        .alert("Museum Updated!", isPresented: $showSummaryAlert) {
            Button("View Museum") { selectedTab = .museum }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your room summary and Overall Room have been regenerated with your latest entry.")
        }
    }
}

// MARK: - App Tabs

enum AppTab: Int, CaseIterable {
    case journal = 0
    case museum
    case search
    case profile
    case exhibit   // transient – only shown during generation

    var icon: String {
        switch self {
        case .journal: return "book.fill"
        case .museum:  return "building.columns.fill"
        case .search:  return "magnifyingglass"
        case .profile: return "person.fill"
        case .exhibit: return "sparkles"
        }
    }

    var label: String {
        switch self {
        case .journal: return "Journal"
        case .museum:  return "Museum"
        case .search:  return "History"
        case .profile: return "Profile"
        case .exhibit: return "Exhibit"
        }
    }
}

// MARK: - Custom Tab Bar

struct CustomTabBar: View {
    @Binding var selectedTab: AppTab
    @Binding var showExhibitTab: Bool
    @State private var bouncingTab: AppTab? = nil

    private var visibleTabs: [AppTab] {
        var tabs: [AppTab] = [.journal, .museum, .search, .profile]
        if showExhibitTab { tabs.insert(.exhibit, at: 2) }
        return tabs
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(visibleTabs, id: \.self) { tab in
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        selectedTab = tab
                    }
                    bouncingTab = tab          // only the tapped tab gets the bounce
                } label: {
                    tabItemView(tab: tab)
                }
                Spacer()
            }
        }
        .padding(.top, 12)
        .background(
            Color(red: 0.06, green: 0.06, blue: 0.12)
                .ignoresSafeArea()
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 0.5)
        }
    }

    private func tabItemView(tab: AppTab) -> some View {
        let isSelected = selectedTab == tab
        return VStack(spacing: 3) {
            ZStack {
                if isSelected {
                    Capsule()
                        .fill(tabAccent(tab).opacity(0.15))
                        .frame(width: 44, height: 30)
                }

                Image(systemName: tab.icon)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? tabAccent(tab) : .white.opacity(0.4))
                    .symbolEffect(.bounce, value: bouncingTab == tab ? bouncingTab : nil)

                // Badge for exhibit tab while generating
                if tab == .exhibit {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .offset(x: 12, y: -12)
                }
            }
            .frame(height: 30)

            Text(tab.label)
                .font(.system(size: 9, weight: isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? tabAccent(tab) : .white.opacity(0.4))
        }
        .frame(minWidth: 44)
    }

    private func tabAccent(_ tab: AppTab) -> Color {
        tab == .exhibit ? .orange : .yellow
    }
}

//#Preview {
//    MainTabView()
//        .environment(ExhibitGenerationService(
//            aiService: HuggingFaceImageService(apiKey: "preview")
//        ))
//        .modelContainer(for: [JournalEntry.self, RoomSummary.self, UserProfile.self], inMemory: true)
//}

// MARK: - Notification

extension Notification.Name {
    static let goToExhibitTab = Notification.Name("goToExhibitTab")
}
