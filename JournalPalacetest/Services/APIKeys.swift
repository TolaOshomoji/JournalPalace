// Services/APIKeys.swift
// API keys are read from Secrets.xcconfig at runtime (DEBUG) or Info.plist (Release).
// Secrets.xcconfig is gitignored and never committed to source control.
//
// ⚠️ PRODUCTION NOTE:
// parseSecrets() only runs in DEBUG builds — the file walk never ships to users.
// For App Store / TestFlight builds keys come from Info.plist injection via xcconfig.
// Recommended production architecture: backend proxy so the key never ships in the binary.

import Foundation

enum APIKeys {

    /// HuggingFace Inference API key
    static var huggingFaceAPIKey: String { value(for: "HF_API_KEY") }

    /// HuggingFace model ID
    static var huggingFaceModelID: String { value(for: "HF_MODEL_ID") }

    // MARK: - Private

    #if DEBUG
    /// Loaded once at first use — never blocks the main thread at launch.
    /// Uses nonisolated(unsafe) because the dict is write-once and read-only after init.
    private static let secrets: [String: String] = parseSecrets()

    private static func parseSecrets() -> [String: String] {
        // Fast path 1 — derive real Mac user home from the simulator sandbox path.
        // NSHomeDirectory() in simulator:
        //   /Users/<user>/Library/Developer/CoreSimulator/Devices/<UUID>/data/Containers/Data/Application/<UUID>
        // We extract everything up to and including /Users/<user> by splitting on "/Users/".
        let homePath = NSHomeDirectory()
        if let usersRange = homePath.range(of: "/Users/") {
            // Find the next "/" after the username
            let afterUsers = homePath[usersRange.upperBound...]
            if let slashAfterUser = afterUsers.firstIndex(of: "/") {
                let macHome = String(homePath[..<slashAfterUser])
                let knownPath = URL(fileURLWithPath: macHome)
                    .appendingPathComponent("Desktop/CSDS 392/JournalPalacetest/Secrets.xcconfig")
                if let parsed = parse(url: knownPath) {
                    print("✅ [APIKeys] Loaded \(parsed.count) key(s) from known path.")
                    return parsed
                }
            }
        }

        // Fast path 2 — try one level up from the app bundle
        // (works when running directly from Xcode on a real device)
        let bundleSibling = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("Secrets.xcconfig")

        if let parsed = parse(url: bundleSibling) {
            print("✅ [APIKeys] Loaded \(parsed.count) key(s) from bundle sibling.")
            return parsed
        }

        print("⚠️ [APIKeys] Secrets.xcconfig not found — set HF_API_KEY in Secrets.xcconfig")
        return [:]
    }

    /// Parse a single xcconfig file. Returns nil if the file doesn't exist or has no keys.
    private static func parse(url: URL) -> [String: String]? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var result: [String: String] = [:]
        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("//"), !trimmed.isEmpty else { continue }
            let parts = trimmed.components(separatedBy: "=")
            guard parts.count >= 2 else { continue }
            let k = parts[0].trimmingCharacters(in: .whitespaces)
            let v = parts.dropFirst().joined(separator: "=").trimmingCharacters(in: .whitespaces)
            guard !k.isEmpty, !v.isEmpty else { continue }
            result[k] = v
        }
        return result.isEmpty ? nil : result
    }
    #endif

    private static func value(for key: String) -> String {
        #if DEBUG
        if let val = secrets[key], !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }
        #endif

        // Info.plist injection — the ONLY method that works in Release / production.
        if let val = Bundle.main.object(forInfoDictionaryKey: key) as? String,
           !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }

        // ProcessInfo environment — useful in CI/CD pipelines.
        if let val = ProcessInfo.processInfo.environment[key], !val.isEmpty {
            return val
        }

        assertionFailure("⚠️ [APIKeys] Missing key '\(key)'. Add it to Secrets.xcconfig.")
        return ""
    }
}
