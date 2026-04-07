// Services/APIKeys.swift
// Reads API keys from Secrets.xcconfig directly at runtime.
// The xcconfig file is gitignored and never committed to source control.

import Foundation

enum APIKeys {

    /// HuggingFace Inference API key
    static var huggingFaceAPIKey: String {
        value(for: "HF_API_KEY")
    }

    /// HuggingFace model ID
    static var huggingFaceModelID: String {
        value(for: "HF_MODEL_ID")
    }

    // MARK: - Private

    /// Parsed key-value pairs from Secrets.xcconfig
    private static let secrets: [String: String] = {
        // Look for Secrets.xcconfig next to the .xcodeproj (one level up from the bundle)
        let searchPaths: [URL] = {
            var paths: [URL] = []
            // 1. Bundle resources (if xcconfig was accidentally added to target)
            if let bundlePath = Bundle.main.path(forResource: "Secrets", ofType: "xcconfig") {
                paths.append(URL(fileURLWithPath: bundlePath))
            }
            // 2. Project root — walk up from the bundle until we find it
            var dir = URL(fileURLWithPath: Bundle.main.bundlePath)
            for _ in 0..<8 {
                dir = dir.deletingLastPathComponent()
                let candidate = dir.appendingPathComponent("Secrets.xcconfig")
                if FileManager.default.fileExists(atPath: candidate.path) {
                    paths.append(candidate)
                    break
                }
            }
            return paths
        }()

        for url in searchPaths {
            guard let content = try? String(contentsOf: url, encoding: .utf8) else { continue }
            var result: [String: String] = [:]
            for line in content.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.hasPrefix("//"), !trimmed.isEmpty else { continue }
                let parts = trimmed.components(separatedBy: "=")
                guard parts.count >= 2 else { continue }
                let key = parts[0].trimmingCharacters(in: .whitespaces)
                let val = parts.dropFirst().joined(separator: "=").trimmingCharacters(in: .whitespaces)
                result[key] = val
            }
            if !result.isEmpty { return result }
        }
        return [:]
    }()

    private static func value(for key: String) -> String {
        // 1. Try Secrets.xcconfig (parsed above)
        if let val = secrets[key], !val.isEmpty, !val.contains("YOUR_") {
            return val
        }
        // 2. Try Info.plist injection (works if xcconfig is wired up in Xcode correctly)
        if let val = Bundle.main.object(forInfoDictionaryKey: key) as? String,
           !val.isEmpty, !val.contains("YOUR_") {
            return val
        }
        // 3. Fail loudly in Debug so the missing key is caught immediately.
        //    In Release builds assertionFailure is stripped — returns "" and API calls fail gracefully.
        assertionFailure("""
            ⚠️ Missing API key: '\(key)' not found.
            Make sure Secrets.xcconfig exists at the project root with:
                \(key) = <your value>
            See Secrets.xcconfig.template for the required format.
            """)
        return ""
    }
}
