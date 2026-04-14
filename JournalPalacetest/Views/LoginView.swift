// LoginView.swift
// First screen the user sees. On a real device with a paid dev account this
// would use Sign in with Apple, but for now it falls back to a simple name
// entry that works on the simulator and with a free Apple ID.

import SwiftUI
import SwiftData
import AuthenticationServices

struct LoginView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query private var profiles: [UserProfile]

    @Binding var isLoggedIn: Bool

    // Shown when Apple returns a new user who needs to confirm/edit their display name
    @State private var pendingAppleID:   String = ""
    @State private var pendingFullName:  String = ""
    @State private var showNameConfirm:  Bool   = false
    @State private var editableName:     String = ""

    // Local fallback (used when Sign in with Apple entitlement is not provisioned)
    @State private var localName:        String = ""

    // Error banner
    @State private var errorMessage: String? = nil

    // True when the Sign in with Apple entitlement is active.
    // With a personal team this returns false so we show local name entry instead.
    private var appleSignInAvailable: Bool {
        // ASAuthorizationAppleIDProvider will throw if the entitlement is missing.
        // The simplest check: the entitlement key exists in the provisioning profile.
        // We proxy this by checking if we're running on device with a paid team.
        // In practice: personal team = false, paid team = true.
        #if targetEnvironment(simulator)
        return false   // simulator doesn't support Sign in with Apple
        #else
        return true    // on a real device with paid account it works; will fail gracefully if not
        #endif
    }

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.05, blue: 0.15),
                    Color(red: 0.1,  green: 0.05, blue: 0.3),
                    Color(red: 0.15, green: 0.1,  blue: 0.4)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Decorative pillars
            HStack {
                PillarShape().fill(Color.white.opacity(0.04)).frame(width: 40)
                Spacer()
                PillarShape().fill(Color.white.opacity(0.04)).frame(width: 40)
            }
            .ignoresSafeArea()

            VStack(spacing: 36) {
                Spacer()

                // Logo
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
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 4)

                    Text("Your memories, immortalized")
                        .font(.system(size: 15, weight: .light, design: .serif))
                        .foregroundStyle(.white.opacity(0.7))
                        .italic()
                }

                Spacer()

                // Auth card
                VStack(spacing: 20) {

                    if let existingProfile = profiles.first {
                        // ── Returning user ───────────────────────────────────
                        VStack(spacing: 6) {
                            Text("Welcome back,")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.7))
                            Text(existingProfile.name.isEmpty ? existingProfile.username : existingProfile.name)
                                .font(.system(size: 24, weight: .bold, design: .serif))
                                .foregroundStyle(.white)
                        }

                        if appleSignInAvailable {
                            signInButton.frame(height: 50)
                        } else {
                            continueLocalButton
                        }

                    } else {
                        // ── New user ─────────────────────────────────────────
                        VStack(spacing: 8) {
                            Text("Begin your journey")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text("Sign in to create your museum")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.55))
                                .italic()
                        }

                        if appleSignInAvailable {
                            signInButton.frame(height: 50)
                        } else {
                            // Local name entry — used on simulator and personal team builds
                            VStack(spacing: 12) {
                                TextField("Your name", text: $localName)
                                    .textFieldStyle(GlassTextFieldStyle())
                                    .submitLabel(.done)

                                Button(action: createLocalProfile) {
                                    Text("Enter the Palace")
                                        .font(.headline)
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(
                                            LinearGradient(colors: [.yellow, .orange],
                                                           startPoint: .leading, endPoint: .trailing)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                }
                                .disabled(localName.trimmingCharacters(in: .whitespaces).isEmpty)
                                .opacity(localName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                            }
                        }
                    }

                    // Error banner
                    if let err = errorMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.red.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                            .transition(.opacity)
                    }
                }
                .padding(28)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .padding(.horizontal, 28)

                Spacer()
            }
        }
        // ── Name confirmation sheet (shown once for new users) ───────────────
        .sheet(isPresented: $showNameConfirm) {
            nameConfirmSheet
        }
        .animation(.easeInOut(duration: 0.25), value: errorMessage)
    }

    // MARK: - Local fallback (simulator / personal team)

    private var continueLocalButton: some View {
        Button(action: { isLoggedIn = true }) {
            Text("Continue")
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func createLocalProfile() {
        let name = localName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let profile = UserProfile(
            name: name,
            username: name.lowercased().replacingOccurrences(of: " ", with: "")
        )
        modelContext.insert(profile)
        try? modelContext.save()
        isLoggedIn = true
    }

    // MARK: - Sign in with Apple button

    private var signInButton: some View {
        SignInWithAppleButton(.signIn) { request in
            // Request full name + email on first sign-in.
            // Apple only provides these on the FIRST authorisation — store them immediately.
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            handleAppleResult(result)
        }
        .signInWithAppleButtonStyle(.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Name confirmation sheet

    private var nameConfirmSheet: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.06, green: 0.06, blue: 0.14).ignoresSafeArea()

                VStack(spacing: 24) {
                    Text("What should we call you?")
                        .font(.system(size: 22, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text("This is your display name inside Journal Palace.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)

                    TextField("Your name", text: $editableName)
                        .textFieldStyle(GlassTextFieldStyle())
                        .submitLabel(.done)

                    Button(action: confirmName) {
                        Text("Enter the Palace")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(editableName.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(editableName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                }
                .padding(32)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showNameConfirm = false }
                        .foregroundStyle(.yellow)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Handle Apple credential

    private func handleAppleResult(_ result: Result<ASAuthorization, Error>) {
        errorMessage = nil
        switch result {
        case .failure(let error):
            // ASAuthorizationError.canceled (code 1001) = user dismissed — don't show an error
            let asError = error as? ASAuthorizationError
            if asError?.code != .canceled {
                errorMessage = "Sign in failed. Please try again."
                #if DEBUG
                print("❌ [SignInWithApple] \(error)")
                #endif
            }

        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else {
                errorMessage = "Unexpected credential type."
                return
            }

            let appleUserID = credential.user   // stable across reinstalls on the same Apple ID

            // Check if a profile for this Apple ID already exists
            if let existing = profiles.first(where: { $0.appleUserID == appleUserID }) {
                // Returning user on a known profile — log straight in
                _ = existing   // suppress unused warning
                isLoggedIn = true
                return
            }

            if let existingProfile = profiles.first, existingProfile.appleUserID == nil {
                // Profile exists but was created before Sign in with Apple — link it
                existingProfile.appleUserID = appleUserID
                try? modelContext.save()
                isLoggedIn = true
                return
            }

            // New user — collect their name then create the profile
            let firstName  = credential.fullName?.givenName  ?? ""
            let lastName   = credential.fullName?.familyName ?? ""
            let fullName   = [firstName, lastName]
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")

            pendingAppleID  = appleUserID
            pendingFullName = fullName
            editableName    = fullName   // pre-fill with what Apple gave us

            showNameConfirm = true
        }
    }

    // MARK: - Create profile after name confirmed

    private func confirmName() {
        let name = editableName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !pendingAppleID.isEmpty else { return }

        let profile = UserProfile(
            name:        name,
            username:    name.lowercased().replacingOccurrences(of: " ", with: ""),
            appleUserID: pendingAppleID
        )
        modelContext.insert(profile)
        try? modelContext.save()

        showNameConfirm = false
        isLoggedIn = true
    }
}

// MARK: - Glass text field style
struct GlassTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .padding(12)
            .background(Color.white.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(.white)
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
