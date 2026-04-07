// Models/JournalEntry.swift

import Foundation
import SwiftData
import UIKit

@Model
final class JournalEntry {
    var id: UUID
    var text: String
    var emotion: String          // Emotion.rawValue
    var date: Date
    var exhibitImageURL: String? // remote URL string returned by AI
    var exhibitImageData: Data?  // kept for backwards compat / in-memory fallback
    var exhibitImagePath: String? // relative path inside Documents (persistent)
    var isConfirmed: Bool        // true once user accepts the exhibit

    init(
        text: String,
        emotion: Emotion,
        date: Date = .now,
        exhibitImageURL: String? = nil,
        exhibitImageData: Data? = nil,
        exhibitImagePath: String? = nil,
        isConfirmed: Bool = false
    ) {
        self.id = UUID()
        self.text = text
        self.emotion = emotion.rawValue
        self.date = date
        self.exhibitImageURL = exhibitImageURL
        self.exhibitImageData = exhibitImageData
        self.exhibitImagePath = exhibitImagePath
        self.isConfirmed = isConfirmed
    }

    var emotionEnum: Emotion {
        Emotion(rawValue: emotion) ?? .neutral
    }

    /// Loads the exhibit image — prefers the Documents-persisted file, falls back to in-memory data.
    var exhibitImage: UIImage? {
        if let path = exhibitImagePath, let img = ImageStorageService.shared.loadImage(relativePath: path) {
            return img
        }
        if let data = exhibitImageData {
            return UIImage(data: data)
        }
        return nil
    }
}
