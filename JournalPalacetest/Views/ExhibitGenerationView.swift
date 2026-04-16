// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// ExhibitGenerationView.swift
// Shows up while the AI is generating an exhibit for a journal entry.
// Phase 1 is the individual exhibit image, Phase 2 updates the room summaries.
// The user can accept the result or go back and edit their entry.

import SwiftUI
import SwiftData

struct ExhibitGenerationView: View {
    @Environment(ExhibitGenerationService.self) private var generationService
    @Environment(\.modelContext) private var modelContext

    var onAccepted: () -> Void
    var onEdit: (JournalEntry) -> Void

    @State private var imageRevealed = false

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.15)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 32) {
                    VStack(spacing: 6) {
                        Text("Exhibit Generation")
                            .font(.system(size: 28, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                        if let entry = generationService.pendingEntry {
                            Text(entry.emotionEnum.roomName)
                                .font(.subheadline)
                                .foregroundStyle(entry.emotionEnum.color)
                        }
                    }
                    .padding(.top, 16)

                    if generationService.isAccepting {
                        acceptingView
                    } else if generationService.isGenerating {
                        generatingView
                    } else if generationService.exhibitReady, let entry = generationService.pendingEntry {
                        exhibitReadyView(entry: entry)
                    } else if let errorMsg = generationService.error {
                        errorView(message: errorMsg)
                    } else {
                        Text("Waiting for entry…")
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.top, 60)
                    }

                    Spacer(minLength: 100)
                }
                .padding(.horizontal, 24)
            }
        }
        .navigationTitle("Exhibit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onChange(of: generationService.isGenerating) { _, generating in
            if generating { imageRevealed = false }
        }
    }

    // MARK: - Phase 1: Generating exhibit image

    private var generatingView: some View {
        VStack(spacing: 28) {
            spinnerIcon(colors: [.yellow, .orange, .purple, .yellow], iconName: "building.columns.fill", iconColors: [.yellow, .orange])

            VStack(spacing: 8) {
                Text("Creating Your Exhibit…")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(.white)
                Text("The AI is painting your memory")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.5))
                    .italic()
            }

            VStack(alignment: .leading, spacing: 10) {
                GenerationStep(icon: "doc.text.fill", label: "Analyzing journal entry", done: true)
                GenerationStep(icon: "paintbrush.fill", label: "Generating exhibit image", done: false, isActive: true)
            }
            .padding(20)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Phase 2: Updating room summaries after accept

    private var acceptingView: some View {
        VStack(spacing: 28) {
            spinnerIcon(colors: [.green, .yellow, .orange, .green], iconName: "building.columns.fill", iconColors: [.green, .yellow])

            VStack(spacing: 8) {
                Text("Updating Your Museum…")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(.white)
                Text("Regenerating room summaries")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.5))
                    .italic()
            }

            VStack(alignment: .leading, spacing: 10) {
                GenerationStep(icon: "paintbrush.fill", label: "Exhibit accepted", done: true)
                GenerationStep(icon: "photo.on.rectangle", label: "Updating room summary", done: false, isActive: true)
                GenerationStep(icon: "globe.americas.fill", label: "Updating Overall Room", done: false)
            }
            .padding(20)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Exhibit ready: accept or edit

    private func exhibitReadyView(entry: JournalEntry) -> some View {
        VStack(spacing: 24) {
            if let img = entry.exhibitImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: entry.emotionEnum.color.opacity(0.5), radius: 20, x: 0, y: 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(entry.emotionEnum.color.opacity(0.5), lineWidth: 1.5)
                    )
                    .scaleEffect(imageRevealed ? 1 : 0.85)
                    .opacity(imageRevealed ? 1 : 0)
                    .onAppear {
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                            imageRevealed = true
                        }
                    }
            } else {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.07))
                    .frame(height: 240)
                    .overlay(
                        VStack(spacing: 8) {
                            Image(systemName: "photo.artframe")
                                .font(.largeTitle)
                                .foregroundStyle(.white.opacity(0.3))
                            Text("Exhibit Generated")
                                .foregroundStyle(.white.opacity(0.4))
                        }
                    )
            }

            Label(entry.emotionEnum.rawValue, systemImage: "tag.fill")
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(entry.emotionEnum.color.opacity(0.2))
                .foregroundStyle(entry.emotionEnum.color)
                .clipShape(Capsule())
                .opacity(imageRevealed ? 1 : 0)
                .animation(.easeOut(duration: 0.3).delay(0.3), value: imageRevealed)

            Text(entry.text.prefix(120) + (entry.text.count > 120 ? "…" : ""))
                .font(.system(size: 14, design: .serif))
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(spacing: 12) {
                Button {
                    generationService.acceptExhibit(modelContext: modelContext)
                } label: {
                    Label("Accept Exhibit", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button {
                    if let e = generationService.discardAndEdit() { onEdit(e) }
                } label: {
                    Label("Edit & Regenerate", systemImage: "pencil.and.outline")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.2), lineWidth: 1))
                }
            }
        }
    }

    // MARK: - Error view

    private func errorView(message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.orange)
            Text("Generation Failed")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let entry = generationService.pendingEntry {
                VStack(spacing: 12) {
                    Button {
                        generationService.error = nil
                        generationService.generateExhibit(for: entry, allEntries: generationService.allEntriesSnapshot, modelContext: modelContext)
                    } label: {
                        Label("Retry", systemImage: "arrow.clockwise")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Button {
                        if let e = generationService.discardAndEdit() { onEdit(e) }
                    } label: {
                        Label("Edit Entry & Try Again", systemImage: "pencil.and.outline")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.2), lineWidth: 1))
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    // MARK: - Shared spinner component

    private func spinnerIcon(colors: [Color], iconName: String, iconColors: [Color]) -> some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.1), lineWidth: 2)
                .frame(width: 140, height: 140)

            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    AngularGradient(colors: colors, center: .center),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .frame(width: 140, height: 140)
                .rotationEffect(.degrees(-90))
                .modifier(SpinModifier())

            Image(systemName: iconName)
                .font(.system(size: 48))
                .foregroundStyle(LinearGradient(colors: iconColors, startPoint: .top, endPoint: .bottom))
        }
    }
}

// MARK: - Spin modifier

struct SpinModifier: ViewModifier {
    @State private var isSpinning = false
    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(isSpinning ? 360 : 0))
            .onAppear {
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    isSpinning = true
                }
            }
    }
}

// MARK: - Generation step row

struct GenerationStep: View {
    let icon: String
    let label: String
    var done: Bool = false
    var isActive: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(done ? Color.green.opacity(0.2) : (isActive ? Color.yellow.opacity(0.2) : Color.white.opacity(0.05)))
                    .frame(width: 32, height: 32)
                Image(systemName: done ? "checkmark" : icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(done ? .green : (isActive ? .yellow : .white.opacity(0.3)))
            }
            Text(label)
                .font(.subheadline)
                .foregroundStyle(done ? .white : (isActive ? .yellow : .white.opacity(0.4)))
            Spacer()
            if isActive {
                ProgressView()
                    .scaleEffect(0.7)
                    .tint(.yellow)
            }
        }
    }
}

//#Preview {
//    NavigationStack {
//        ExhibitGenerationView(onAccepted: {}, onEdit: { _ in })
//            .environment(ExhibitGenerationService(aiService: MockAIImageService()))
//            .modelContainer(for: [JournalEntry.self, RoomSummary.self], inMemory: true)
//    }
//}
