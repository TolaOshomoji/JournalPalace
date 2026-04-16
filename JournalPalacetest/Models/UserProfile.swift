// Copyright © 2026 Tola Oshomoji. All rights reserved.
// Journal Palace — original work created for CSDS 392, Case Western Reserve University.
// Unauthorized copying, distribution, or use of this code is strictly prohibited.

// UserProfile.swift
// Simple model for the user's profile info.
// appleUserID comes from Sign in with Apple and is stable even
// if the app gets deleted and reinstalled - so I use it to find
// an existing profile when someone logs back in.

import Foundation
import SwiftData

@Model
final class UserProfile {
    var id: UUID = UUID()
    var name: String = ""
    var username: String = ""
    var bio: String = ""
    var avatarData: Data? = nil
    var appleUserID: String? = nil  // nil for profiles created before I added Sign in with Apple

    init(name: String = "", username: String = "", bio: String = "", appleUserID: String? = nil) {
        self.id          = UUID()
        self.name        = name
        self.username    = username
        self.bio         = bio
        self.appleUserID = appleUserID
    }
}
