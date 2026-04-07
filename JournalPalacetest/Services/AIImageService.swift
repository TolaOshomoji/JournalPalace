// Services/AIImageService.swift
// Protocol-based abstraction so the underlying AI provider can be swapped freely.

import Foundation
import UIKit

// MARK: - Protocol

protocol AIImageServiceProtocol {
    /// Generate an image from a text prompt and return the URL/data.
    func generateImage(prompt: String) async throws -> URL
    /// Fetch image data from a remote URL (decoupled from generation).
    func fetchImageData(from url: URL) async throws -> Data
}

// MARK: - Errors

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

// MARK: - HuggingFace Implementation

/// Uses HuggingFace Inference API (text-to-image).
/// Swap this class or provide a different AIImageServiceProtocol conformer to change providers.
final class HuggingFaceImageService: AIImageServiceProtocol {

    private let apiKey: String
    private let modelID: String
    private let session: URLSession

    /// - Parameter apiKey:  HuggingFace API token.
    /// - Parameter modelID: Inference model ID, e.g. "stabilityai/stable-diffusion-2-1"
    init(
        apiKey: String,
        modelID: String = "stabilityai/stable-diffusion-xl-base-1.0",
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.modelID = modelID
        self.session = session
    }

    func generateImage(prompt: String) async throws -> URL {
        let urlString = "https://router.huggingface.co/hf-inference/models/\(modelID)"
        guard let url = URL(string: urlString) else {
            throw AIServiceError.invalidResponse(statusCode: 0, body: "Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = ["inputs": prompt]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        // DEBUG ▼
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        print("📡 [HuggingFace] Status code: \(statusCode)")
        print("📦 [HuggingFace] Response body: \(String(data: data, encoding: .utf8) ?? "<binary data, \(data.count) bytes>")")
        // DEBUG ▲

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let bodyString = String(data: data, encoding: .utf8) ?? "no body"
            throw AIServiceError.invalidResponse(statusCode: code, body: bodyString)
        }

        // HuggingFace text-to-image returns raw image bytes
        guard UIImage(data: data) != nil else { throw AIServiceError.noImageGenerated }

        // Save to Documents directory (persistent across app launches)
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

// MARK: - Mock Implementation (for local testing without API calls)

/// Generates a solid-color gradient PNG locally with a short delay.
/// Swap `HuggingFaceImageService` for `MockAIImageService` in the app entry point to test the full UI flow.
final class MockAIImageService: AIImageServiceProtocol {

    private let delaySeconds: Double

    init(delaySeconds: Double = 1.5) {
        self.delaySeconds = delaySeconds
    }

    func generateImage(prompt: String) async throws -> URL {
        // Simulate network delay
        try await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))

        // Build a simple gradient PNG in memory
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        let pngData = renderer.pngData { ctx in
            // Background gradient: deep purple → blue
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

            // Overlay label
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

        // Save to Documents directory (persistent across app launches)
        let relativePath = try ImageStorageService.shared.save(data: pngData)
        return ImageStorageService.shared.fullURL(for: relativePath)
    }

    func fetchImageData(from url: URL) async throws -> Data {
        try Data(contentsOf: url)
    }
}

// MARK: - Prompt Builder

struct PromptBuilder {

    /// Single-entry exhibit prompt
    static func exhibitPrompt(entry: String, emotion: Emotion) -> String {
        """
        A digital museum exhibit painting representing the following journal entry. \
        The artwork should capture the emotion of \(emotion.rawValue.lowercased()). \
        The scene is rendered in a rich, impressionistic art style suitable for a virtual gallery. \
        Journal entry: \"\(entry.prefix(400))\"
        """
    }

    /// Room summary prompt from multiple entries
    static func roomSummaryPrompt(entries: [String], emotion: Emotion) -> String {
        let combined = entries.prefix(5).joined(separator: "; ")
        return """
        A panoramic digital museum mural representing the collective emotional theme of \
        \(emotion.rawValue.lowercased()) drawn from these journal entries: \"\(combined.prefix(600))\". \
        Art style: dramatic impressionism, suitable for a virtual museum wall.
        """
    }

    /// Overall room summary prompt
    static func overallSummaryPrompt(entries: [String]) -> String {
        let combined = entries.prefix(8).joined(separator: "; ")
        return """
        A sweeping panoramic digital museum mural representing a person's complete emotional \
        and personal journey, derived from these journal entries: \"\(combined.prefix(800))\". \
        The artwork blends many emotions and memories into a single cohesive composition. \
        Art style: epic impressionism, museum quality.
        """
    }
}
