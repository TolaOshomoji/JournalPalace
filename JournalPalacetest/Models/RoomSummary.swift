// Models/RoomSummary.swift

import Foundation
import SwiftData
import UIKit

/// Stores the AI-generated summary image for each emotion room (and overall).
@Model
final class RoomSummary {
    var id: UUID
    var emotion: String?   // nil = Overall Room
    var imageURL: String?
    var imageData: Data?   // kept for backwards compat / in-memory fallback
    var imagePath: String? // relative path inside Documents (persistent)
    var updatedAt: Date

    init(emotion: Emotion?, imageURL: String? = nil, imageData: Data? = nil, imagePath: String? = nil) {
        self.id = UUID()
        self.emotion = emotion?.rawValue
        self.imageURL = imageURL
        self.imageData = imageData
        self.imagePath = imagePath
        self.updatedAt = .now
    }

    var emotionEnum: Emotion? {
        guard let e = emotion else { return nil }
        return Emotion(rawValue: e)
    }

    var isOverall: Bool { emotion == nil }

    /// Loads the summary image — prefers the Documents-persisted file, falls back to in-memory data.
    var summaryImage: UIImage? {
        if let path = imagePath, let img = ImageStorageService.shared.loadImage(relativePath: path) {
            return img
        }
        if let data = imageData {
            return UIImage(data: data)
        }
        return nil
    }
}
