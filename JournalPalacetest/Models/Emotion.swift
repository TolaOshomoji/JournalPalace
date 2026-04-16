// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// Emotion.swift
// I based these on Paul Ekman's 6 basic emotions and added a neutral
// category for entries that don't really fit any of the six.
// Each emotion gets a color and emoji for the UI and a room name for the museum.

import SwiftUI

enum Emotion: String, CaseIterable, Codable {
    case happiness = "Happiness"
    case sadness = "Sadness"
    case fear = "Fear"
    case anger = "Anger"
    case surprise = "Surprise"
    case disgust = "Disgust"
    case neutral = "Neutral"

    var color: Color {
        switch self {
        case .happiness: return Color(red: 1.0, green: 0.85, blue: 0.1)
        case .sadness:   return Color(red: 0.3, green: 0.5, blue: 0.85)
        case .fear:      return Color(red: 0.5, green: 0.15, blue: 0.6)
        case .anger:     return Color(red: 0.9, green: 0.15, blue: 0.15)
        case .surprise:  return Color(red: 1.0, green: 0.55, blue: 0.0)
        case .disgust:   return Color(red: 0.2, green: 0.65, blue: 0.2)
        case .neutral:   return Color(red: 0.55, green: 0.55, blue: 0.55)
        }
    }

    var icon: String {
        switch self {
        case .happiness: return "😊"
        case .sadness:   return "😢"
        case .fear:      return "😨"
        case .anger:     return "😠"
        case .surprise:  return "😲"
        case .disgust:   return "🤢"
        case .neutral:   return "😐"
        }
    }

    var roomName: String { "\(rawValue) Room" }
}
