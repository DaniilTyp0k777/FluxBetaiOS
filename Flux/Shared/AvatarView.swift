import SwiftUI

/// .chat-avatar: circle, accent gradient, white initial.
struct AvatarView: View {
    let title: String
    var data: Data? = nil
    var cacheKey: String = ""
    var size: CGFloat = Tokens.Size.chatAvatar
    var symbol: String? = nil
    var fill: AnyShapeStyle? = nil
    var ink: Color = .white

    @Environment(\.palette) private var p

    private var initial: String {
        String(title.trimmed.first ?? "?").uppercased()
    }

    var body: some View {
        ZStack {
            if let img = ImageStore.shared.image(for: cacheKey.isEmpty ? title : cacheKey, data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle().fill(fill ?? AnyShapeStyle(p.avatarGradient))
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(ink)
                } else {
                    Text(initial)
                        .font(.custom(RobotoWeight.medium.postScriptName, size: size * 0.36))
                        .foregroundStyle(ink)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Chat avatar that picks the right glyph for saved messages / groups / channels.
struct ChatAvatar: View {
    let chat: Chat
    var size: CGFloat = Tokens.Size.chatAvatar

    var body: some View {
        switch chat.kind {
        case .saved:
            AvatarView(title: "S", size: size, symbol: "bookmark.fill")
        case .group where chat.avatarData == nil:
            AvatarView(title: chat.title, size: size, symbol: "person.2.fill")
        case .channel where chat.avatarData == nil:
            AvatarView(title: chat.title, size: size, symbol: "megaphone.fill")
        default:
            AvatarView(title: chat.title, data: chat.avatarData, cacheKey: chat.id.uuidString, size: size)
        }
    }
}
