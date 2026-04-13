// Views/LoginView.swift

import SwiftUI
import SwiftData

struct LoginView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    @State private var name: String = ""
    @State private var username: String = ""
    @State private var showingCreate: Bool = false
    @Binding var isLoggedIn: Bool

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.05, blue: 0.15),
                    Color(red: 0.1, green: 0.05, blue: 0.3),
                    Color(red: 0.15, green: 0.1, blue: 0.4)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Decorative museum pillars
            HStack {
                PillarShape()
                    .fill(Color.white.opacity(0.04))
                    .frame(width: 40)
                Spacer()
                PillarShape()
                    .fill(Color.white.opacity(0.04))
                    .frame(width: 40)
            }
            .ignoresSafeArea()

            VStack(spacing: 36) {
                Spacer()

                // Logo area
                VStack(spacing: 12) {
                    Image(systemName: "building.columns.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 90, height: 90)
                        .foregroundStyle(
                            LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom)
                        )
                        .shadow(color: .orange.opacity(0.6), radius: 20, x: 0, y: 8)

                    Text("Journal Palace")
                        .font(.system(size: 36, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.5), radius: 4)

                    Text("Your memories, immortalized")
                        .font(.system(size: 15, weight: .light, design: .serif))
                        .foregroundColor(.white.opacity(0.7))
                        .italic()
                }

                Spacer()

                // Auth card
                VStack(spacing: 20) {
                    if profiles.isEmpty || showingCreate {
                        // Create profile
                        Text("Create Your Profile")
                            .font(.headline)
                            .foregroundColor(.white)

                        TextField("Your Name", text: $name)
                            .textFieldStyle(GlassTextFieldStyle())

                        TextField("Username", text: $username)
                            .textFieldStyle(GlassTextFieldStyle())
                            .textInputAutocapitalization(.never)

                        Button(action: createAndLogin) {
                            Text("Enter the Palace")
                                .font(.headline)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(14)
                        }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)

                    } else {
                        // Welcome back
                        let profile = profiles[0]
                        Text("Welcome back,")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.7))
                        Text(profile.name.isEmpty ? profile.username : profile.name)
                            .font(.system(size: 24, weight: .bold, design: .serif))
                            .foregroundColor(.white)

                        Button(action: { isLoggedIn = true }) {
                            Text("Continue")
                                .font(.headline)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(14)
                        }

                        Button("Use a different account") {
                            showingCreate = true
                        }
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                    }
                }
                .padding(28)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 28)

                Spacer()
            }
        }
    }

    private func createAndLogin() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return }
        let profile = UserProfile(
            name: trimmedName,
            username: username.trimmingCharacters(in: .whitespaces).isEmpty ? trimmedName : username.trimmingCharacters(in: .whitespaces)
        )
        modelContext.insert(profile)
        try? modelContext.save()
        isLoggedIn = true
    }
}

// MARK: - Glass text field style
struct GlassTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .padding(12)
            .background(Color.white.opacity(0.1))
            .cornerRadius(10)
            .foregroundColor(.white)
            .tint(.yellow)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
            )
    }
}

// MARK: - Decorative pillar shape
struct PillarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addRect(rect)
        return p
    }
}

#Preview {
    LoginView(isLoggedIn: .constant(false))
        .modelContainer(for: [UserProfile.self], inMemory: true)
}
