import SwiftUI

/// .message-input: attach, field, emoji, mic <-> send. Min height 56, #17212B.
struct InputBar: View {
    @ObservedObject var vm: ChatViewModel
    @ObservedObject var recorder: VoiceRecorder
    var focused: FocusState<Bool>.Binding
    var onSend: () -> Void
    var onVoiceDone: (Data, TimeInterval) -> Void
    var onMicDenied: () -> Void

    @EnvironmentObject private var settings: AppSettings
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 0) {
            if let reply = vm.replyTo {
                replyStrip(reply)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(alignment: .bottom, spacing: 8) {
                if recorder.isRecording {
                    recordingRow
                } else {
                    attach
                    field
                    icon(vm.showEmoji ? "keyboard" : "face.smiling", label: settings.t("emoji")) {
                        if vm.showEmoji {
                            vm.showEmoji = false
                            focused.wrappedValue = true
                        } else {
                            focused.wrappedValue = false
                            vm.showEmoji = true
                        }
                    }
                }
                actionButton
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(minHeight: 56)
        }
        .background {
            Color.clear
                .fluxGlass(Rectangle(), tint: p.inputBar.opacity(0.85), fallbackTint: p.inputBar)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) { Rectangle().fill(p.border).frame(height: 1) }
        .animation(settings.spring, value: vm.replyTo?.id)
        .animation(settings.spring, value: recorder.isRecording)
    }

    private var attach: some View {
        Menu {
            Button { vm.showPhotoPicker = true } label: { Label(settings.t("photo"), systemImage: "photo") }
            Button { vm.showFileImporter = true } label: { Label(settings.t("file"), systemImage: "doc") }
        } label: {
            Image(systemName: "paperclip")
                .font(.system(size: 21))
                .foregroundStyle(p.muted)
                .frame(width: Tokens.Size.inputIcon, height: Tokens.Size.inputIcon)
                .contentShape(Circle())
        }
        .accessibilityLabel(settings.t("attach"))
    }

    private var field: some View {
        TextField("", text: $vm.draft,
                  prompt: Text(settings.t("message_placeholder")).foregroundStyle(p.muted),
                  axis: .vertical)
            .font(.roboto(15, relativeTo: .body))
            .foregroundStyle(p.text)
            .lineLimit(1...6)
            .focused(focused)
            .padding(.vertical, 11)
            .padding(.horizontal, 8)
            .frame(minHeight: Tokens.Size.inputIcon)
            .onTapGesture { vm.showEmoji = false }
    }

    private var actionButton: some View {
        let sendMode = vm.hasText && !recorder.isRecording
        return Button {
            if recorder.isRecording {
                if let result = recorder.stop(keep: true) { onVoiceDone(result.0, result.1) }
            } else if sendMode {
                onSend()
            } else {
                Haptics.medium()
                Task {
                    let ok = await recorder.start()
                    if !ok { onMicDenied() }
                }
            }
        } label: {
            Image(systemName: recorder.isRecording ? "arrow.up" : (sendMode ? "paperplane.fill" : "mic"))
                .font(.system(size: recorder.isRecording ? 18 : 21, weight: recorder.isRecording ? .bold : .regular))
                .foregroundStyle(recorder.isRecording ? Color.white : (sendMode ? p.accent : p.muted))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: Tokens.Size.inputIcon, height: Tokens.Size.inputIcon)
                .background(recorder.isRecording ? p.accent : Color.clear, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(sendMode ? settings.t("send") : settings.t("voice_message"))
        .animation(.easeOut(duration: 0.15), value: sendMode)
    }

    private var recordingRow: some View {
        HStack(spacing: 10) {
            Button {
                _ = recorder.stop(keep: false)
                Haptics.light()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 19))
                    .foregroundStyle(p.danger)
                    .frame(width: Tokens.Size.inputIcon, height: Tokens.Size.inputIcon)
            }
            .accessibilityLabel(settings.t("cancel"))
            Circle().fill(p.danger).frame(width: 9, height: 9)
                .opacity(Int(recorder.elapsed * 2) % 2 == 0 ? 1 : 0.3)
            Text(recorder.elapsed.clock)
                .font(.roboto(15).monospacedDigit())
                .foregroundStyle(p.text)
            Spacer()
            Text(settings.t("recording"))
                .font(.roboto(13))
                .foregroundStyle(p.muted)
        }
        .frame(minHeight: Tokens.Size.inputIcon)
    }

    private func replyStrip(_ reply: Message) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrowshape.turn.up.left.fill")
                .foregroundStyle(p.accent)
            RoundedRectangle(cornerRadius: 1).fill(p.accent).frame(width: 2, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(reply.senderName)
                    .font(.roboto(13, .medium))
                    .foregroundStyle(p.accent)
                Text(reply.text.isEmpty ? (reply.fileName ?? settings.t("attachment")) : reply.text)
                    .font(.roboto(13))
                    .foregroundStyle(p.muted)
                    .lineLimit(1)
            }
            Spacer()
            Button { vm.replyTo = nil } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(p.muted)
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel(settings.t("cancel"))
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.top, 6)
    }

    private func icon(_ name: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Image(systemName: name)
                .font(.system(size: 21))
                .foregroundStyle(p.muted)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: Tokens.Size.inputIcon, height: Tokens.Size.inputIcon)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Emoji panel (app.js setEmojiPanelOpen).
struct EmojiPanel: View {
    var onPick: (String) -> Void
    @Environment(\.palette) private var p

    private static let emoji: [String] = Array(
        "😀😃😄😁😆😅😂🤣🙂🙃😉😊😇🥰😍🤩😘😗😚😙😋😛😜🤪😝🤑🤗🤭🤫🤔🤐🤨😐😑😶😏😒🙄😬😮‍💨🤥😌😔😪🤤😴😷🤒🤕🤢🤮🥵🥶🥴😵🤯🤠🥳😎🤓🧐😕😟🙁😮😯😲😳🥺😦😧😨😰😥😢😭😱😖😣😞😓😩😫🥱😤😡😠🤬😈👿💀👻👽🤖💩👍👎👏🙌🤝🙏💪👀🔥✨🎉💯❤️🧡💛💚💙💜🖤🤍💔"
    ).map(String.init)

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), spacing: 4) {
                ForEach(Self.emoji, id: \.self) { e in
                    Button {
                        Haptics.selection()
                        onPick(e)
                    } label: {
                        Text(e).font(.system(size: 28)).frame(height: 40)
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(10)
        }
        .frame(height: 260)
        .background(p.inputBar)
    }
}
