import SwiftUI

/// .message / .message.sent / .message.received with .message-meta in the bottom-right corner.
struct MessageBubble: View {
    let message: Message
    let isOutgoing: Bool
    let showSender: Bool
    let fontSize: Double
    let radius: Double
    var groupedTop: Bool = false
    var groupedBottom: Bool = false
    var onReply: () -> Void
    var onDelete: () -> Void
    var onShare: () -> Void

    @Environment(\.palette) private var p
    @EnvironmentObject private var settings: AppSettings
    @State private var dragX: CGFloat = 0
    @State private var armed = false

    private var shape: BubbleShape {
        BubbleShape(radius: CGFloat(radius), outgoing: isOutgoing, tail: !groupedBottom,
                    groupedTop: groupedTop, groupedBottom: groupedBottom)
    }

    private var textColor: Color { isOutgoing ? p.bubbleOutText : p.text }
    private var tw: CGFloat { BubbleShape.tailWidth }

    var body: some View {
        HStack(spacing: 0) {
            if isOutgoing { Spacer(minLength: 44) }
            bubble
                .contentShape(.contextMenuPreview, shape)
                .contextMenu { menu }
            if !isOutgoing { Spacer(minLength: 44) }
        }
        .overlay(alignment: .trailing) {
            Image(systemName: "arrowshape.turn.up.left.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.black.opacity(0.3), in: Circle())
                .scaleEffect(armed ? 1 : 0.6)
                .opacity(min(1, Double(-dragX) / 50))
                .offset(x: 40)
        }
        .offset(x: dragX)
        .simultaneousGesture(swipeToReply)
    }

    // MARK: Bubble

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 3) {
            if showSender {
                Text(message.senderName)
                    .font(.roboto(12, .medium, relativeTo: .caption))
                    .foregroundStyle(p.accent)
                    .lineLimit(1)
            }
            if let replyText = message.replyText {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 1).fill(p.accent).frame(width: 2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(message.replySender ?? "")
                            .font(.roboto(12, .medium))
                            .foregroundStyle(p.accent)
                        Text(replyText)
                            .font(.roboto(12))
                            .foregroundStyle(textColor.opacity(0.75))
                    }
                    .lineLimit(1)
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 6)
                .background(p.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            content
        }
        .padding(.top, 7)
        .padding(.leading, 10 + (isOutgoing ? 0 : tw))
        .padding(.trailing, 10 + (isOutgoing ? tw : 0))
        .padding(.bottom, 22)
        .frame(minWidth: 84 + tw, alignment: .leading)
        .background {
            shape.fill(isOutgoing ? p.bubbleOut : p.bubbleIn)
                .shadow(color: .black.opacity(p.isLight ? 0.08 : 0.2), radius: 1.5, y: 1)
        }
        .overlay(alignment: .bottomTrailing) { meta }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var content: some View {
        switch message.kind {
        case .text:
            messageText(message.text)
        case .image:
            if let img = ImageStore.shared.image(for: message.id.uuidString, data: message.payload) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 240, maxHeight: 320)
                    .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.image, style: .continuous))
                    .onTapGesture(perform: onShare)
            }
            if !message.text.isEmpty { messageText(message.text) }
        case .file:
            Button(action: onShare) {
                HStack(spacing: 10) {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(p.accent, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(message.fileName ?? "file")
                            .font(.roboto(CGFloat(fontSize), .medium))
                            .foregroundStyle(textColor)
                            .lineLimit(2)
                        Text(Formatters.bytes.string(fromByteCount: Int64(message.fileSize)))
                            .font(.roboto(12))
                            .foregroundStyle(isOutgoing ? p.timeOut : p.timeIn)
                    }
                }
                .padding(.trailing, 20)
            }
            .buttonStyle(.plain)
        case .voice:
            VoiceBubble(message: message, isOutgoing: isOutgoing)
        case .gift:
            GiftBubble(message: message, fontSize: fontSize)
        }
    }

    private func messageText(_ text: String) -> some View {
        Text(text)
            .font(.roboto(CGFloat(fontSize), relativeTo: .body))
            .lineSpacing(CGFloat(fontSize) * 0.18)
            .foregroundStyle(textColor)
            .padding(.trailing, 46)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    private var meta: some View {
        HStack(spacing: 4) {
            Text(message.createdAt.bubbleTime)
                .font(.roboto(11, relativeTo: .caption2))
                .foregroundStyle(isOutgoing ? p.timeOut : p.timeIn)
            if isOutgoing {
                StatusTicks(status: message.status, color: p.timeOut, readColor: p.readTick)
            }
        }
        .padding(.trailing, 9 + (isOutgoing ? tw : 0))
        .padding(.bottom, 5)
        .opacity(0.9)
    }

    @ViewBuilder
    private var menu: some View {
        Button { onReply() } label: { Label(settings.t("reply"), systemImage: "arrowshape.turn.up.left") }
        if !message.text.isEmpty {
            Button {
                UIPasteboard.general.string = message.text
                Haptics.success()
            } label: { Label(settings.t("copy"), systemImage: "doc.on.doc") }
        }
        if message.payload != nil {
            Button { onShare() } label: { Label(settings.t("share"), systemImage: "square.and.arrow.up") }
        }
        Button(role: .destructive) { onDelete() } label: { Label(settings.t("delete"), systemImage: "trash") }
    }

    // MARK: Swipe to reply

    private var swipeToReply: some Gesture {
        DragGesture(minimumDistance: 18)
            .onChanged { value in
                let dx = value.translation.width
                guard dx < 0, abs(dx) > abs(value.translation.height) * 1.6 else { return }
                dragX = max(dx, -90) * 0.8
                let nowArmed = dragX < -55
                if nowArmed != armed {
                    armed = nowArmed
                    if nowArmed { Haptics.light() }
                }
            }
            .onEnded { _ in
                if armed { onReply() }
                armed = false
                withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) { dragX = 0 }
            }
    }
}

/// app.js statusToTicks: 1 tick sent, 2 delivered, 2 blue read.
struct StatusTicks: View {
    let status: DeliveryStatus
    let color: Color
    let readColor: Color

    var body: some View {
        switch status {
        case .incoming:
            EmptyView()
        case .sent:
            tick.foregroundStyle(color)
        case .delivered, .read:
            ZStack(alignment: .leading) {
                tick
                tick.offset(x: 4)
            }
            .frame(width: 16, alignment: .leading)
            .foregroundStyle(status == .read ? readColor : color)
            .transition(.scale.combined(with: .opacity))
        }
    }

    private var tick: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 9.5, weight: .bold))
    }
}

private struct VoiceBubble: View {
    let message: Message
    let isOutgoing: Bool
    @EnvironmentObject private var audio: AudioPlayerCenter
    @Environment(\.palette) private var p

    private var bars: [CGFloat] {
        var seed = UInt64(bitPattern: Int64(message.id.hashValue))
        return (0..<28).map { _ in
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return 0.25 + CGFloat((seed >> 33) % 75) / 100
        }
    }

    var body: some View {
        let playing = audio.playingID == message.id
        HStack(spacing: 10) {
            Button { audio.toggle(id: message.id, data: message.payload) } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(p.accent, in: Circle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(playing ? "Pause" : "Play")
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 2) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { i, h in
                        let filled = playing && Double(i) / Double(bars.count) <= audio.progress
                        Capsule()
                            .fill(filled ? p.accent : (isOutgoing ? p.timeOut : p.timeIn).opacity(0.7))
                            .frame(width: 3, height: 22 * h)
                    }
                }
                .frame(height: 22)
                Text(message.duration.clock)
                    .font(.roboto(12))
                    .foregroundStyle(isOutgoing ? p.timeOut : p.timeIn)
            }
        }
        .padding(.trailing, 20)
    }
}

private struct GiftBubble: View {
    let message: Message
    let fontSize: Double
    @Environment(\.palette) private var p
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        if let gift = GiftCatalog.find(message.giftCatalogID) {
            VStack(spacing: 6) {
                GiftArtwork(gift: gift, size: 96)
                Text(gift.title)
                    .font(.roboto(15, .medium))
                    .foregroundStyle(p.text)
                Text(settings.t("gift"))
                    .font(.roboto(12))
                    .foregroundStyle(p.muted)
                if !message.text.isEmpty {
                    Text(message.text)
                        .font(.roboto(CGFloat(fontSize)))
                        .foregroundStyle(p.text)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(minWidth: 170)
            .padding(.vertical, 4)
        }
    }
}
