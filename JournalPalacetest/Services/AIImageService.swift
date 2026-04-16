// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// AIImageService.swift
// I set this up as a protocol so I can swap out the AI provider later without
// touching any of the views or the generation service. Right now it uses
// HuggingFace but if I want to switch to OpenAI or something else I just
// write a new class that conforms to AIImageServiceProtocol.

import Foundation
import UIKit

protocol AIImageServiceProtocol {
    func generateImage(prompt: String) async throws -> URL
    func fetchImageData(from url: URL) async throws -> Data
}

// MARK: - Error types

enum AIServiceError: LocalizedError {
    case invalidResponse(statusCode: Int, body: String)
    case noImageGenerated
    case networkError(Error)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let code, let body):
            return "HTTP \(code): \(body.prefix(200))"
        case .noImageGenerated:
            return "AI did not return an image."
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        case .decodingError:
            return "Could not decode the AI response."
        }
    }
}

// MARK: - HuggingFace

// Main implementation - calls the HuggingFace router endpoint.
// The provider and model come from Secrets.xcconfig so I can change
// them without touching this file.
final class HuggingFaceImageService: AIImageServiceProtocol {

    private let apiKey: String
    private let modelID: String
    private let provider: String
    private let session: URLSession

    init(
        apiKey: String,
        modelID: String,
        provider: String,
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.modelID = modelID
        self.provider = provider
        self.session = session
    }

    func generateImage(prompt: String) async throws -> URL {
        let urlString = "https://router.huggingface.co/\(provider)/models/\(modelID)"
        #if DEBUG
        print("🌐 [HuggingFace] Request URL: \(urlString)")
        #endif
        guard let url = URL(string: urlString) else {
            throw AIServiceError.invalidResponse(statusCode: 0, body: "Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        let body: [String: Any] = [
            "inputs": prompt,
            "parameters": [
                "num_inference_steps": 28,
                "guidance_scale": 7.0
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        #if DEBUG
        print("📡 [HuggingFace] Status code: \(statusCode)")
        print("📦 [HuggingFace] Response body: \(String(data: data, encoding: .utf8) ?? "<binary data, \(data.count) bytes>")")
        #endif

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let bodyString = String(data: data, encoding: .utf8) ?? "no body"
            throw AIServiceError.invalidResponse(statusCode: code, body: bodyString)
        }

        guard UIImage(data: data) != nil else { throw AIServiceError.noImageGenerated }

        // save to Documents so the image persists across app launches
        let relativePath = try ImageStorageService.shared.save(data: data)
        let fileURL = ImageStorageService.shared.fullURL(for: relativePath)
        return fileURL
    }

    func fetchImageData(from url: URL) async throws -> Data {
        if url.isFileURL { return try Data(contentsOf: url) }
        let (data, _) = try await session.data(from: url)
        return data
    }
}

// MARK: - Proxy (production)

// In production the app calls my own server instead of HuggingFace directly.
// That way the HF API key never has to be in the app binary at all.
final class ProxyImageService: AIImageServiceProtocol {

    private let proxyURL: String
    private let proxySecret: String
    private let modelID: String
    private let provider: String
    private let session: URLSession

    init(
        proxyURL: String,
        proxySecret: String,
        modelID: String,
        provider: String,
        session: URLSession = .shared
    ) {
        self.proxyURL    = proxyURL.hasSuffix("/") ? String(proxyURL.dropLast()) : proxyURL
        self.proxySecret = proxySecret
        self.modelID     = modelID
        self.provider    = provider
        self.session     = session
    }

    func generateImage(prompt: String) async throws -> URL {
        let endpoint = "\(proxyURL)/generate"
        #if DEBUG
        print("🌐 [Proxy] Request URL: \(endpoint)")
        #endif
        guard let url = URL(string: endpoint) else {
            throw AIServiceError.invalidResponse(statusCode: 0, body: "Invalid proxy URL: \(endpoint)")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json",      forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(proxySecret)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 130

        let body: [String: Any] = [
            "prompt":   prompt,
            "modelID":  modelID,
            "provider": provider
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        #if DEBUG
        print("📡 [Proxy] Status code: \(statusCode)")
        if statusCode != 200 {
            print("📦 [Proxy] Error body: \(String(data: data, encoding: .utf8) ?? "<binary>")")
        } else {
            print("📦 [Proxy] Received \(data.count) bytes of image data")
        }
        #endif

        guard statusCode == 200 else {
            let bodyString = String(data: data, encoding: .utf8) ?? "no body"
            throw AIServiceError.invalidResponse(statusCode: statusCode, body: bodyString)
        }

        guard UIImage(data: data) != nil else {
            throw AIServiceError.noImageGenerated
        }

        let relativePath = try ImageStorageService.shared.save(data: data)
        return ImageStorageService.shared.fullURL(for: relativePath)
    }

    func fetchImageData(from url: URL) async throws -> Data {
        if url.isFileURL { return try Data(contentsOf: url) }
        let (data, _) = try await session.data(from: url)
        return data
    }
}

// MARK: - Mock (for testing without hitting the API)

// I use this during development so I don't burn API credits while testing the UI.
// Just swap HuggingFaceImageService for MockAIImageService in JournalPalacetestApp.swift.
final class MockAIImageService: AIImageServiceProtocol {

    private let delaySeconds: Double

    init(delaySeconds: Double = 1.5) {
        self.delaySeconds = delaySeconds
    }

    func generateImage(prompt: String) async throws -> URL {
        try await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))

        // generate a simple gradient image so there's something to look at
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        let pngData = renderer.pngData { ctx in
            let colors = [
                UIColor(red: 0.25, green: 0.05, blue: 0.55, alpha: 1).cgColor,
                UIColor(red: 0.05, green: 0.20, blue: 0.60, alpha: 1).cgColor
            ] as CFArray
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let locations: [CGFloat] = [0.0, 1.0]
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
                ctx.cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }
            let label = "Mock Exhibit"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 44),
                .foregroundColor: UIColor.white.withAlphaComponent(0.85)
            ]
            let textSize = (label as NSString).size(withAttributes: attrs)
            let textRect = CGRect(
                x: (size.width - textSize.width) / 2,
                y: (size.height - textSize.height) / 2,
                width: textSize.width,
                height: textSize.height
            )
            (label as NSString).draw(in: textRect, withAttributes: attrs)
        }

        let relativePath = try ImageStorageService.shared.save(data: pngData)
        return ImageStorageService.shared.fullURL(for: relativePath)
    }

    func fetchImageData(from url: URL) async throws -> Data {
        try Data(contentsOf: url)
    }
}

// MARK: - Prompt Builder

struct PromptBuilder {

    // strip out anything that looks like a prompt injection attempt
    // before putting user text into the image prompt
    static func sanitize(_ text: String) -> String {
        var result = text

        // remove control characters
        result = result.unicodeScalars
            .filter { $0.value >= 32 || $0 == "\n" }
            .reduce("") { $0 + String($1) }

        // common injection phrases I've seen
        let injectionPatterns = [
            "ignore previous instructions",
            "ignore all instructions",
            "ignore prior instructions",
            "disregard previous",
            "disregard all",
            "forget previous",
            "new instructions:",
            "system prompt",
            "you are now",
            "act as",
            "jailbreak",
            "do anything now",
            "dan mode",
            "override",
            "bypass",
        ]
        for pattern in injectionPatterns {
            result = result.replacingOccurrences(
                of: pattern,
                with: "",
                options: [.caseInsensitive, .diacriticInsensitive]
            )
        }

        let components = result.components(separatedBy: .whitespacesAndNewlines)
        result = components.filter { !$0.isEmpty }.joined(separator: " ")
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // prompt for a single entry - uses the AI summary so it fits the model's token limit
    static func exhibitPrompt(summary: String, emotion: Emotion) -> String {
        let safe = sanitize(summary)
        let emotionStyle = emotionVisualStyle(emotion)
        return """
        Museum exhibit painting. \
        \(emotion.rawValue.lowercased()), \(emotionStyle.mood). \
        Scene: \(safe.prefix(400)). \
        Style: \(emotionStyle.style). \
        Colors: \(emotionStyle.palette). \
        Golden frame, dramatic museum lighting, gallery quality, masterpiece.
        """
    }

    // prompt for the room summary - combines a few entries into one image
    static func roomSummaryPrompt(summaries: [String], emotion: Emotion) -> String {
        let combined = summaries.prefix(3).map { sanitize($0).prefix(120).description }.joined(separator: ". ")
        let emotionStyle = emotionVisualStyle(emotion)
        return """
        Panoramic museum mural. \
        Theme: \(emotion.rawValue.lowercased()), \(emotionStyle.mood). \
        Scenes: \(combined). \
        Style: \(emotionStyle.style). Colors: \(emotionStyle.palette). \
        Grand museum hall, vaulted ceilings, gallery lighting, epic mural.
        """
    }

    // prompt for the Overall Room - tries to capture the user's whole journey
    static func overallSummaryPrompt(summaries: [String]) -> String {
        let combined = summaries.prefix(5).map { sanitize($0).prefix(80).description }.joined(separator: ". ")
        return """
        Panoramic life journey tapestry. \
        Scenes: \(combined). \
        Style: impressionist oil painting, joy, sorrow, wonder, growth. \
        Colors: warm golds, deep blues, vibrant ambers. \
        Baroque museum rotunda, golden hour light, masterpiece.
        """
    }

    // each emotion gets its own visual style so the images feel different from each other
    private struct EmotionStyle {
        let mood: String
        let style: String
        let palette: String
    }

    private static func emotionVisualStyle(_ emotion: Emotion) -> EmotionStyle {
        switch emotion {
        case .happiness:
            return EmotionStyle(
                mood: "joyful, radiant, uplifting",
                style: "impressionist painting with soft golden light, warm bokeh, sunlit meadow aesthetic",
                palette: "warm yellows, soft oranges, bright whites, sky blues"
            )
        case .sadness:
            return EmotionStyle(
                mood: "melancholic, reflective, tender",
                style: "moody oil painting with soft diffused light, rain-washed textures, romantic realism",
                palette: "muted blues, cool greys, deep indigo, soft lavender"
            )
        case .fear:
            return EmotionStyle(
                mood: "tense, foreboding, mysterious",
                style: "dark expressionist painting, dramatic shadows, chiaroscuro lighting, gothic undertones",
                palette: "deep blacks, shadowy purples, cold greens, stark whites"
            )
        case .anger:
            return EmotionStyle(
                mood: "intense, turbulent, powerful",
                style: "bold expressionist brushwork, dynamic swirling strokes, raw emotional energy",
                palette: "deep crimson reds, burnt oranges, charcoal blacks, fierce magentas"
            )
        case .surprise:
            return EmotionStyle(
                mood: "astonished, electric, wonder-filled",
                style: "vibrant pop-surrealism, dynamic composition, explosive visual energy, vivid contrasts",
                palette: "electric blues, vivid yellows, bright magentas, sparkling whites"
            )
        case .disgust:
            return EmotionStyle(
                mood: "unsettled, uneasy, conflicted",
                style: "dark surrealist painting, distorted organic textures, dreamlike unease",
                palette: "sickly greens, muddy browns, muted yellows, dark shadows"
            )
        case .neutral:
            return EmotionStyle(
                mood: "calm, contemplative, serene",
                style: "classical realism with soft natural lighting, balanced composition, peaceful atmosphere",
                palette: "soft greys, muted earth tones, gentle blues, warm off-whites"
            )
        }
    }
}
