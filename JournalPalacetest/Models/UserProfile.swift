// Models/UserProfile.swift

import Foundation
import SwiftData

@Model
final class UserProfile {
    var id: UUID
    var name: String
    var username: String
    var bio: String
    var avatarData: Data?

    init(name: String = "", username: String = "", bio: String = "") {
        self.id = UUID()
        self.name = name
        self.username = username
        self.bio = bio
    }
}
