import Foundation
import PhotosUI
import SwiftUI

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var draft = ""
    @Published var replyTo: Message?
    @Published var showEmoji = false
    @Published var isSearching = false
    @Published var searchQuery = ""
    @Published var showPhotoPicker = false
    @Published var showFileImporter = false
    @Published var photoItems: [PhotosPickerItem] = []
    @Published var shareFile: SharedFile?
    @Published var showInfo = false

    var hasText: Bool { !draft.trimmed.isEmpty }

    func sendText(chat: Chat, me: Account, service: ChatService) {
        let text = draft.trimmed
        guard !text.isEmpty else { return }
        service.send(OutgoingMessage(kind: .text, text: text, replyTo: replyTo), in: chat, from: me)
        draft = ""
        replyTo = nil
        Haptics.light()
    }

    func sendPhotos(chat: Chat, me: Account, service: ChatService) async {
        let items = photoItems
        photoItems = []
        for item in items {
            guard let raw = try? await item.loadTransferable(type: Data.self),
                  let data = ImageStore.downsample(raw, maxPixel: 1600) else { continue }
            service.send(OutgoingMessage(kind: .image, payload: data, fileSize: data.count, replyTo: replyTo), in: chat, from: me)
            replyTo = nil
        }
        Haptics.light()
    }

    func sendFiles(_ urls: [URL], chat: Chat, me: Account, service: ChatService) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { continue }
            service.send(OutgoingMessage(kind: .file, payload: data, fileName: url.lastPathComponent,
                                         fileSize: data.count, replyTo: replyTo), in: chat, from: me)
            replyTo = nil
        }
        Haptics.light()
    }

    func sendVoice(_ data: Data, duration: TimeInterval, chat: Chat, me: Account, service: ChatService) {
        service.send(OutgoingMessage(kind: .voice, payload: data, fileName: "voice.m4a", fileSize: data.count,
                                     duration: duration, replyTo: replyTo), in: chat, from: me)
        replyTo = nil
        Haptics.light()
    }

    /// Search inside the chat (header search button).
    func filter(_ messages: [Message]) -> [Message] {
        let q = searchQuery.trimmed.lowercased()
        guard isSearching, !q.isEmpty else { return messages }
        return messages.filter { $0.text.lowercased().contains(q) || ($0.fileName?.lowercased().contains(q) ?? false) }
    }
}

/// Row in the message list. `groupedTop` / `groupedBottom`: the neighbouring message comes from the
/// same sender within a few minutes on the same day, so the bubbles stack tightly and only the last
/// one of a run gets a tail.
enum ChatItem: Identifiable {
    case day(Date)
    case message(Message, groupedTop: Bool, groupedBottom: Bool)

    var id: String {
        switch self {
        case .day(let d): return "day-\(d.timeIntervalSince1970)"
        case .message(let m, _, _): return m.id.uuidString
        }
    }

    private static func sameRun(_ a: Message, _ b: Message, _ cal: Calendar) -> Bool {
        a.senderID == b.senderID && abs(b.createdAt.timeIntervalSince(a.createdAt)) < 300
            && cal.isDate(a.createdAt, inSameDayAs: b.createdAt)
    }

    static func build(_ messages: [Message]) -> [ChatItem] {
        var out: [ChatItem] = []
        out.reserveCapacity(messages.count + 8)
        let cal = Calendar.current
        var lastDay: Date?
        for (i, m) in messages.enumerated() {
            let day = cal.startOfDay(for: m.createdAt)
            if day != lastDay {
                out.append(.day(day))
                lastDay = day
            }
            let top = i > 0 && sameRun(messages[i - 1], m, cal)
            let bottom = i < messages.count - 1 && sameRun(m, messages[i + 1], cal)
            out.append(.message(m, groupedTop: top, groupedBottom: bottom))
        }
        return out
    }
}
