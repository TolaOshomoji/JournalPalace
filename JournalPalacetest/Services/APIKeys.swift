// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// APIKeys.swift
// I didn't want to hardcode the API key anywhere in the project so I put it
// in a Secrets.xcconfig file that's gitignored. This reads from that file
// at runtime so the key never shows up in the repo or the compiled binary.
// On a real device the xcconfig can't be read from the sandbox, so there's
// also a debug-only fallback dictionary baked in at compile time.

import Foundation

enum APIKeys {

    // HuggingFace key - loaded from Secrets.xcconfig at runtime
    static var huggingFaceAPIKey: String { value(for: "HF_API_KEY") }

    // which model to use - swap in Secrets.xcconfig without touching Swift code
    static var huggingFaceModelID: String { value(for: "HF_MODEL_ID") }

    // the inference provider - defaults to hf-inference if not set
    static var huggingFaceProvider: String {
        let val = value(for: "HF_PROVIDER")
        return val.isEmpty ? "hf-inference" : val
    }

    // proxy server URL
    static var proxyURL: String {
        value(for: "PROXY_URL").replacingOccurrences(of: "/$()/", with: "//")
    }

    // the token the app sends to the proxy
    static var proxySecret: String { value(for: "PROXY_SECRET") }

    // MARK: - Private

    // Keys baked in for device debug builds. On a real iPhone the app
    // sandbox doesn't have access to Secrets.xcconfig on the Mac, and
    // Info.plist injection via INFOPLIST_KEY_* only works reliably in
    // App Store/TestFlight builds. For personal-team device testing
    // this fallback is the practical solution.
    // Safe because the binary is signed with a personal cert and can't
    // leave your own device. Remove these before App Store submission.
    private static let deviceFallback: [String: String] = [
        "HF_API_KEY":   "",   // add your key here for device testing — never commit the real value
        "HF_MODEL_ID":  "stabilityai/stable-diffusion-3-medium-diffusers",
        "HF_PROVIDER":  "hf-inference",
        "PROXY_URL":    "http://localhost:3000",
        "PROXY_SECRET": ""    // add your proxy secret here for device testing — never commit the real value
    ]

    // parsed Secrets.xcconfig - only populated on the simulator
    private static let secrets: [String: String] = parseSecrets()

    private static func parseSecrets() -> [String: String] {
        // derive the Mac home dir from the simulator sandbox path
        let homePath = NSHomeDirectory()
        if let usersRange = homePath.range(of: "/Users/") {
            let afterUsers = homePath[usersRange.upperBound...]
            if let slashAfterUser = afterUsers.firstIndex(of: "/") {
                let macHome = String(homePath[..<slashAfterUser])
                let knownPath = URL(fileURLWithPath: macHome)
                    .appendingPathComponent("Desktop/CSDS 392/JournalPalacetest/Secrets.xcconfig")
                if let parsed = parse(url: knownPath) {
                    print("✅ [APIKeys] Loaded \(parsed.count) key(s) from Secrets.xcconfig")
                    return parsed
                }
            }
        }

        // try next to the app bundle (rarely works on device but worth trying)
        let bundleSibling = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("Secrets.xcconfig")
        if let parsed = parse(url: bundleSibling) {
            print("✅ [APIKeys] Loaded \(parsed.count) key(s) from bundle sibling")
            return parsed
        }

        print("ℹ️ [APIKeys] Secrets.xcconfig not found — using Info.plist / device fallback")
        return [:]
    }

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

    private static func value(for key: String) -> String {
        // 1. Simulator: parsed Secrets.xcconfig
        if let val = secrets[key], !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }

        // 2. Info.plist injection (works in properly configured App Store builds)
        if let val = Bundle.main.object(forInfoDictionaryKey: key) as? String,
           !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }

        // 3. Environment variables (CI/CD)
        if let val = ProcessInfo.processInfo.environment[key], !val.isEmpty {
            return val
        }

        // 4. Device debug fallback — baked-in for personal device testing
        if let val = deviceFallback[key], !val.isEmpty {
            print("ℹ️ [APIKeys] Using device fallback for '\(key)'")
            return val
        }

        // 5. Genuinely missing — log but don't crash
        print("⚠️ [APIKeys] Missing key '\(key)'")
        return ""
    }
}
