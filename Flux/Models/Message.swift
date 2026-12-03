import Foundation
import SwiftData

enum MessageKind: String {
    case text, image, file, voice, gift
}

/// Ticks from app.js `statusToTicks`: sent = 1, delivered = 2, read = 2 blue.
enum DeliveryStatus: String {
    case incoming, sent, delivered, read
}

@Model
final class Message {
    @Attribute(.unique) var id: UUID
    var chatID: UUID
    var senderID: UUID
    var senderName: String
    var text: String
    var kindRaw: String
    @Attribute(.externalStorage) var payload: Data?
    var fileName: String?
    var fileSize: Int
    var duration: Double
    var giftCatalogID: String?
    var statusRaw: String
    var createdAt: Date
    var replyText: String?
    var replySender: String?

    init(chatID: UUID, senderID: UUID, senderName: String, kind: MessageKind, text: String,
         status: DeliveryStatus, createdAt: Date = Date()) {
        self.id = UUID()
        self.chatID = chatID
        self.senderID = senderID
        self.senderName = senderName
        self.text = text
        self.kindRaw = kind.rawValue
        self.payload = nil
        self.fileName = nil
        self.fileSize = 0
        self.duration = 0
        self.giftCatalogID = nil
        self.statusRaw = status.rawValue
        self.createdAt = createdAt
        self.replyText = nil
        self.replySender = nil
    }

    var kind: MessageKind { MessageKind(rawValue: kindRaw) ?? .text }

    var status: DeliveryStatus {
        get { DeliveryStatus(rawValue: statusRaw) ?? .sent }
        set { statusRaw = newValue.rawValue }
    }
}
