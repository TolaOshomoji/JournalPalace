// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// AISummarizationService.swift
// Journal entries can be really long but the image model has a token limit,
// so I added this to condense entries down before sending them to the image API.
// SmartSummarizationService only calls the API when the entry is actually long -
// short entries just pass through as-is to save an API call.

import Foundation

// MARK: - Protocol

protocol AISummarizationServiceProtocol {
    /// Summarize text into a short visual description suitable for image generation.
    /// - Parameter text: The full journal entry text (any length)
    /// - Parameter emotion: The emotion tag to guide the summary style
    /// - Returns: A concise summary of ~100-150 words
    func summarize(text: String, emotion: Emotion) async throws -> String
}

// MARK: - Errors

enum SummarizationError: LocalizedError {
    case invalidResponse(statusCode: Int, body: String)
    case emptyResponse
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let code, let body):
            return "Summarization HTTP \(code): \(body.prefix(200))"
        case .emptyResponse:
            return "Summarization returned empty text."
        case .networkError(let e):
            return "Network error: \(e.localizedDescription)"
        }
    }
}

// MARK: - HuggingFace summarizer

// Uses facebook/bart-large-cnn which is free on hf-inference and works really well.
// I add the emotion as context so the summary focuses on the right kind of details.
final class HuggingFaceSummarizationService: AISummarizationServiceProtocol {

    private let apiKey: String
    private let session: URLSession
    private let modelID = "facebook/bart-large-cnn"

    init(apiKey: String, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    func summarize(text: String, emotion: Emotion) async throws -> String {
        let urlString = "https://router.huggingface.co/hf-inference/models/\(modelID)"
        guard let url = URL(string: urlString) else {
            throw SummarizationError.invalidResponse(statusCode: 0, body: "Invalid URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60

        // adding the emotion as context helps the summary be more visually descriptive
        let contextualText = """
        This is a \(emotion.rawValue.lowercased()) journal entry. \
        Summarize the key visual scenes, emotions, and memorable moments in 2-3 sentences: \(text)
        """

        let body: [String: Any] = [
            "inputs": contextualText,
            "parameters": [
                "max_length": 120,   // roughly 90 words - fits the T5 token budget
                "min_length": 40,    // need at least 30 words to have enough detail
                "do_sample": false
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        #if DEBUG
        print("📝 [Summarizer] Status: \(statusCode)")
        #endif

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let bodyString = String(data: data, encoding: .utf8) ?? "no body"
            #if DEBUG
            print("❌ [Summarizer] Error: \(bodyString)")
            #endif
            throw SummarizationError.invalidResponse(statusCode: statusCode, body: bodyString)
        }

        // the API returns [{"summary_text": "..."}]
        if let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
           let summary = json.first?["summary_text"] as? String,
           !summary.isEmpty {
            #if DEBUG
            print("✅ [Summarizer] Summary: \(summary)")
            #endif
            return summary
        }

        // sometimes it comes back as a single object instead of an array
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let summary = json["summary_text"] as? String,
           !summary.isEmpty {
            #if DEBUG
            print("✅ [Summarizer] Summary: \(summary)")
            #endif
            return summary
        }

        let bodyString = String(data: data, encoding: .utf8) ?? "unknown"
        #if DEBUG
        print("❌ [Summarizer] Unexpected response format: \(bodyString)")
        #endif
        throw SummarizationError.emptyResponse
    }
}

// MARK: - Proxy summarizer (used in Release builds)

// In production the app routes through our Node.js proxy so the HuggingFace
// key never lives in the binary. This hits /summarize on the proxy instead
// of calling HuggingFace directly.
final class ProxySummarizationService: AISummarizationServiceProtocol {

    private let proxyURL: String
    private let proxySecret: String
    private let session: URLSession

    init(proxyURL: String, proxySecret: String, session: URLSession = .shared) {
        self.proxyURL    = proxyURL
        self.proxySecret = proxySecret
        self.session     = session
    }

    func summarize(text: String, emotion: Emotion) async throws -> String {
        let urlString = "\(proxyURL)/summarize"
        guard let url = URL(string: urlString) else {
            throw SummarizationError.invalidResponse(statusCode: 0, body: "Invalid proxy URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(proxySecret)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60

        let body: [String: Any] = ["text": text, "emotion": emotion.rawValue]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1

        guard statusCode == 200 else {
            let bodyString = String(data: data, encoding: .utf8) ?? "no body"
            throw SummarizationError.invalidResponse(statusCode: statusCode, body: bodyString)
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let summary = json["summary"] as? String, !summary.isEmpty {
            return summary
        }

        throw SummarizationError.emptyResponse
    }
}

// MARK: - Smart proxy summarizer (used in Release builds)

// Same word-count check as SmartSummarizationService but routes through proxy.
final class SmartProxySummarizationService: AISummarizationServiceProtocol {

    private let proxyService: ProxySummarizationService
    private let wordThreshold = 150

    init(proxyURL: String, proxySecret: String) {
        self.proxyService = ProxySummarizationService(proxyURL: proxyURL, proxySecret: proxySecret)
    }

    func summarize(text: String, emotion: Emotion) async throws -> String {
        let wordCount = text.split(separator: " ").count
        if wordCount <= wordThreshold { return text }
        do {
            return try await proxyService.summarize(text: text, emotion: emotion)
        } catch {
            // fallback to truncation so the image generation still works
            let words = text.split(separator: " ").prefix(wordThreshold)
            return words.joined(separator: " ")
        }
    }
}

// MARK: - Passthrough (no-op for short entries)

// just returns the text unchanged - used when the entry is already short enough
final class PassthroughSummarizationService: AISummarizationServiceProtocol {
    func summarize(text: String, emotion: Emotion) async throws -> String {
        return text
    }
}

// MARK: - Smart summarizer

// This is what I actually use in production. It checks the word count first
// and only calls the API if the entry is over ~150 words. That way short
// entries don't waste an API call and still get processed quickly.
final class SmartSummarizationService: AISummarizationServiceProtocol {

    private let hfService: HuggingFaceSummarizationService
    private let wordThreshold = 150

    init(apiKey: String) {
        self.hfService = HuggingFaceSummarizationService(apiKey: apiKey)
    }

    func summarize(text: String, emotion: Emotion) async throws -> String {
        let wordCount = text.split(separator: " ").count

        if wordCount <= wordThreshold {
            #if DEBUG
            print("📝 [Summarizer] Entry is \(wordCount) words — short enough, skipping summarization")
            #endif
            return text
        }

        #if DEBUG
        print("📝 [Summarizer] Entry is \(wordCount) words — summarizing to fit token budget")
        #endif
        do {
            return try await hfService.summarize(text: text, emotion: emotion)
        } catch {
            // if summarization fails just truncate instead of crashing the whole flow
            #if DEBUG
            print("⚠️ [Summarizer] Summarization failed, truncating instead: \(error.localizedDescription)")
            #endif
            let words = text.split(separator: " ").prefix(wordThreshold)
            return words.joined(separator: " ")
        }
    }
}
