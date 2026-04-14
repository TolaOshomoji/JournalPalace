// APIKeys.swift
// I didn't want to hardcode the API key anywhere in the project so I put it
// in a Secrets.xcconfig file that's gitignored. This reads from that file
// at runtime so the key never shows up in the repo or the compiled binary.
// In release builds it comes from Info.plist injection instead.

import Foundation

enum APIKeys {

    // HuggingFace key - loaded from Secrets.xcconfig at runtime
    static var huggingFaceAPIKey: String { value(for: "HF_API_KEY") }

    // which model to use - I can swap this in Secrets.xcconfig without touching Swift code
    static var huggingFaceModelID: String { value(for: "HF_MODEL_ID") }

    // the inference provider - defaults to hf-inference if not set
    static var huggingFaceProvider: String {
        let val = value(for: "HF_PROVIDER")
        return val.isEmpty ? "hf-inference" : val
    }

    // proxy server URL - http://localhost:3000 in dev, real URL in production
    static var proxyURL: String { value(for: "PROXY_URL") }

    // the token the app sends to the proxy to prove it's allowed to use it
    static var proxySecret: String { value(for: "PROXY_SECRET") }

    // MARK: - Private

    #if DEBUG
    // parse the xcconfig file once at startup and cache the result
    private static let secrets: [String: String] = parseSecrets()

    private static func parseSecrets() -> [String: String] {
        // the simulator path always contains /Users/<username>/ so I can find
        // my actual Mac home directory from inside the sandbox
        let homePath = NSHomeDirectory()
        if let usersRange = homePath.range(of: "/Users/") {
            let afterUsers = homePath[usersRange.upperBound...]
            if let slashAfterUser = afterUsers.firstIndex(of: "/") {
                let macHome = String(homePath[..<slashAfterUser])
                let knownPath = URL(fileURLWithPath: macHome)
                    .appendingPathComponent("Desktop/CSDS 392/JournalPalacetest/Secrets.xcconfig")
                if let parsed = parse(url: knownPath) {
                    #if DEBUG
                    print("✅ [APIKeys] Loaded \(parsed.count) key(s) from Secrets.xcconfig")
                    #endif
                    return parsed
                }
            }
        }

        // fallback - check next to the app bundle (works when running on a real device)
        let bundleSibling = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("Secrets.xcconfig")
        if let parsed = parse(url: bundleSibling) {
            #if DEBUG
            print("✅ [APIKeys] Loaded \(parsed.count) key(s) from bundle sibling")
            #endif
            return parsed
        }

        #if DEBUG
        print("⚠️ [APIKeys] Secrets.xcconfig not found")
        #endif
        return [:]
    }

    // parse the key = value lines from the xcconfig file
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
        // debug: check the parsed xcconfig first
        #if DEBUG
        if let val = secrets[key], !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }
        #endif

        // release: the key should be in Info.plist from build-time injection
        if let val = Bundle.main.object(forInfoDictionaryKey: key) as? String,
           !val.isEmpty, !val.hasPrefix("$(") {
            return val
        }

        // also check environment vars for CI/CD setups
        if let val = ProcessInfo.processInfo.environment[key], !val.isEmpty {
            return val
        }

        // crash in debug so I notice missing keys right away
        assertionFailure("⚠️ [APIKeys] Missing key '\(key)'. Add it to Secrets.xcconfig.")
        return ""
    }
}
