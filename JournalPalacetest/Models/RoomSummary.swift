// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// RoomSummary.swift
// Keeps track of the current AI-generated image for each museum room.
// There's one record per emotion, and emotion=nil means the Overall Room.
// I store the image as a file path instead of raw Data to keep
// the SwiftData store small - learned that lesson the hard way.

import Foundation
import SwiftData
import UIKit

@Model
final class RoomSummary {
    var id: UUID = UUID()
    var emotion: String? = nil   // nil = Overall Room
    var imageURL: String? = nil
    var imageData: Data? = nil   // backup in case the file save didn't work
    var imagePath: String? = nil // the main one - relative path inside Documents/
    var updatedAt: Date = Date.now

    init(emotion: Emotion?, imageURL: String? = nil, imageData: Data? = nil, imagePath: String? = nil) {
        self.emotion = emotion?.rawValue
        self.imageURL = imageURL
        self.imageData = imageData
        self.imagePath = imagePath
    }

    var emotionEnum: Emotion? {
        guard let e = emotion else { return nil }
        return Emotion(rawValue: e)
    }

    var isOverall: Bool { emotion == nil }

    // try loading from the file first, use the data blob as a fallback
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
