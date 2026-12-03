import Foundation
import SwiftData

/// Local account (replaces `users` in db.js). Password hash lives in the Keychain, not here.
@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var username: String
    var email: String
    var bio: String
    @Attribute(.externalStorage) var avatarData: Data?
    var stars: Int
    var fluxPlusTier: String?
    var fluxPlusUntil: Date?
    var createdAt: Date

    init(name: String, username: String, email: String) {
        self.id = UUID()
        self.name = name
        self.username = username
        self.email = email
        self.bio = ""
        self.avatarData = nil
        self.stars = 0
        self.fluxPlusTier = nil
        self.fluxPlusUntil = nil
        self.createdAt = Date()
    }

    var handle: String { "@" + username }

    var fluxPlusActive: Bool {
        guard fluxPlusTier != nil, let until = fluxPlusUntil else { return false }
        return until > Date()
    }
}
