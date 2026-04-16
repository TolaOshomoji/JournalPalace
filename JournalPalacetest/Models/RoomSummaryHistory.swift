// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// RoomSummaryHistory.swift
// Every time a room gets a new summary image I save the old one here
// so the user can scroll back and see how their rooms evolved over time.
// entryCount tells you how many entries were in the room when that image was generated.

import Foundation
import SwiftData
import UIKit

@Model
final class RoomSummaryHistory {
    var id: UUID = UUID()
    var emotion: String? = nil
    var imagePath: String? = nil
    var imageData: Data? = nil
    var generatedAt: Date = Date.now
    var entryCount: Int = 0

    init(
        emotion: Emotion?,
        imagePath: String? = nil,
        imageData: Data? = nil,
        entryCount: Int = 0
    ) {
        self.emotion = emotion?.rawValue
        self.imagePath = imagePath
        self.imageData = imageData
        self.generatedAt = .now
        self.entryCount = entryCount
    }

    var emotionEnum: Emotion? {
        guard let e = emotion else { return nil }
        return Emotion(rawValue: e)
    }

    var isOverall: Bool { emotion == nil }

    // same pattern as the other models - file path first, data as a fallback
    var image: UIImage? {
        if let path = imagePath,
           let img = ImageStorageService.shared.loadImage(relativePath: path) {
            return img
        }
        if let data = imageData { return UIImage(data: data) }
        return nil
    }
}
