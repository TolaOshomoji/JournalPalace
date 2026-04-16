// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// JournalEntry.swift
// This is the main data model for a single journal entry.
// I store the emotion as a raw String instead of the enum directly
// because SwiftData / CloudKit doesn't handle custom enums well.
// The image is saved as a file path rather than raw Data so the
// SwiftData store doesn't get bloated with large blobs.

import Foundation
import SwiftData
import UIKit

@Model
final class JournalEntry {
    var id: UUID = UUID()
    var text: String = ""
    var summary: String? = nil          // AI-summarized version used as the image prompt
    var emotion: String = Emotion.neutral.rawValue           // raw string so SwiftData can persist it without issues
    var date: Date = Date.now
    var exhibitImageURL: String? = nil  // keeping this around just in case but not really used anymore
    var exhibitImageData: Data? = nil   // only used if the file save fails for some reason
    var exhibitImagePath: String? = nil // relative path inside Documents/ - this is what I actually use
    var isConfirmed: Bool = false         // set to true when the user taps Accept Exhibit

    init(
        text: String,
        emotion: Emotion,
        date: Date = .now,
        summary: String? = nil,
        exhibitImageURL: String? = nil,
        exhibitImageData: Data? = nil,
        exhibitImagePath: String? = nil,
        isConfirmed: Bool = false
    ) {
        self.id = UUID()
        self.text = text
        self.summary = summary
        self.emotion = emotion.rawValue
        self.date = date
        self.exhibitImageURL = exhibitImageURL
        self.exhibitImageData = exhibitImageData
        self.exhibitImagePath = exhibitImagePath
        self.isConfirmed = isConfirmed
    }

    // turn the stored string back into the enum - defaults to neutral if something goes wrong
    var emotionEnum: Emotion {
        Emotion(rawValue: emotion) ?? .neutral
    }

    // try to load from the saved file first, fall back to the raw data if needed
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
