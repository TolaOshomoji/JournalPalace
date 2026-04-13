// Views/LaunchScreenView.swift
// Animated splash screen shown briefly when the app starts.
// Transitions into the main app content after the animation completes.

import SwiftUI
import SwiftData

struct LaunchScreenView: View {
    @State private var logoScale: CGFloat = 0.6
    @State private var logoOpacity: Double = 0
    @State private var titleOpacity: Double = 0
    @State private var subtitleOpacity: Double = 0
    @State private var glowRadius: CGFloat = 0
    @State private var isFinished = false

    var body: some View {
        if isFinished {
            // Hand off to the real app — wrapped so it inherits environment
            ContentViewWrapper()
        } else {
            splashContent
        }
    }

    // MARK: - Splash content

    private var splashContent: some View {
        ZStack {
            // Background — matches the app's dark museum theme
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.04, blue: 0.12),
                    Color(red: 0.08, green: 0.04, blue: 0.22),
                    Color(red: 0.12, green: 0.06, blue: 0.30)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Decorative pillars (same motif as LoginView)
            HStack {
                pillars
                Spacer()
                pillars
            }
            .ignoresSafeArea()

            // Glow behind the logo
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.yellow.opacity(0.25), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: glowRadius
                    )
                )
                .frame(width: 260, height: 260)
                .opacity(logoOpacity)

            // Logo + wordmark
            VStack(spacing: 18) {
                Image(systemName: "building.columns.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 90, height: 90)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.yellow, .orange],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: .orange.opacity(0.7), radius: 24, x: 0, y: 8)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)

                VStack(spacing: 6) {
                    Text("Journal Palace")
                        .font(.system(size: 38, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                        .opacity(titleOpacity)

                    Text("Your memories, immortalized")
                        .font(.system(size: 15, weight: .light, design: .serif))
                        .foregroundColor(.white.opacity(0.6))
                        .italic()
                        .opacity(subtitleOpacity)
                }
            }
        }
        .onAppear { runAnimation() }
    }

    // MARK: - Pillar decoration

    private var pillars: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(0.03))
                .frame(width: 36)
        }
        .ignoresSafeArea()
    }

    // MARK: - Animation sequence

    private func runAnimation() {
        // 1. Logo bounces in
        withAnimation(.spring(response: 0.65, dampingFraction: 0.60).delay(0.1)) {
            logoScale = 1.0
            logoOpacity = 1.0
        }
        // 2. Glow expands
        withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
            glowRadius = 130
        }
        // 3. Title fades in
        withAnimation(.easeOut(duration: 0.5).delay(0.55)) {
            titleOpacity = 1.0
        }
        // 4. Subtitle fades in
        withAnimation(.easeOut(duration: 0.5).delay(0.8)) {
            subtitleOpacity = 1.0
        }
        // 5. Dismiss splash after everything is visible
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
            withAnimation(.easeInOut(duration: 0.45)) {
                isFinished = true
            }
        }
    }
}

// MARK: - Thin wrapper so LaunchScreenView can hand off to ContentView
// (ContentView's @Environment values are injected at the App level, not here,
//  so we just swap the view — the environments propagate automatically.)

private struct ContentViewWrapper: View {
    var body: some View {
        ContentView()
    }
}

#Preview {
    LaunchScreenView()
}
