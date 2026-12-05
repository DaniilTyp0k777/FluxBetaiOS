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

    private let size: CGFloat = 44

    var body: some View {
        VStack(spacing: 6) {
            if let reply = vm.replyTo {
                replyStrip(reply)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            GlassGroup(spacing: 8) {
                HStack(alignment: .bottom, spacing: 8) {
                    attach
                        .opacity(recorder.isRecording ? 0 : 1)
                        .frame(width: recorder.isRecording ? 0 : size)
                        .allowsHitTesting(!recorder.isRecording)
                    ZStack {
                        if recorder.isRecording {
                            recordingRow.transition(.opacity)
                        } else {
                            field.transition(.opacity)
                        }
                    }
                    .frame(minHeight: size)
                    .fluxGlass(RoundedRectangle(cornerRadius: size / 2, style: .continuous), fallbackTint: p.glassFill)
                    actionButton
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .animation(settings.spring, value: vm.replyTo?.id)
        .animation(settings.spring, value: recorder.isRecording)
    }

    private var attach: some View {
        GlassMenuButton(accessibilityLabel: settings.t("attach"), items: {
            [
                GlassMenuItem(title: settings.t("photo"), systemImage: "photo") { vm.showPhotoPicker = true },
                GlassMenuItem(title: settings.t("file"), systemImage: "doc") { vm.showFileImporter = true },
            ]
        }) {
            Image(systemName: "paperclip")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(p.text.opacity(0.8))
                .frame(width: size, height: size)
                .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                .contentShape(Circle())
        }
    }

    /// Text field and the emoji / keyboard toggle inside one capsule.
    private var field: some View {
        HStack(alignment: .bottom, spacing: 2) {
            TextField("", text: $vm.draft,
                      prompt: Text(settings.t("message_placeholder")).foregroundStyle(p.muted),
                      axis: .vertical)
                .font(.roboto(16, relativeTo: .body))
                .foregroundStyle(p.text)
                .lineLimit(1...6)
                .focused(focused)
                .padding(.vertical, 11)
                .padding(.leading, 16)
                .onTapGesture { vm.showEmoji = false }
            Button {
                Haptics.selection()
                if vm.showEmoji {
                    vm.showEmoji = false
                    focused.wrappedValue = true
                } else {
                    focused.wrappedValue = false
                    vm.showEmoji = true
                }
            } label: {
                Image(systemName: vm.showEmoji ? "keyboard" : "face.smiling")
                    .font(.system(size: 20))
                    .foregroundStyle(p.muted)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 40, height: size)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(settings.t("emoji"))
            .padding(.trailing, 2)
        }
    }

    /// Microphone (glass) morphs into a filled accent send button while there is text.
    private var actionButton: some View {
        let sendMode = vm.hasText && !recorder.isRecording
        let filled = sendMode || recorder.isRecording
        return Button {
            if recorder.isRecording {
                if let result = recorder.stop(keep: true) { onVoiceDone(result.0, result.1) }
                Haptics.medium()
            } else if sendMode {
                Haptics.medium()
                onSend()
            } else {
                Haptics.medium()
                Task {
                    let ok = await recorder.start()
                    if !ok { onMicDenied() }
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(p.accent)
                    .scaleEffect(filled ? 1 : 0.3)
                    .opacity(filled ? 1 : 0)
                Image(systemName: filled ? "arrow.up" : "mic")
                    .font(.system(size: filled ? 18 : 20, weight: filled ? .bold : .medium))
                    .foregroundStyle(filled ? Color.white : p.text.opacity(0.8))
                    .contentTransition(.symbolEffect(.replace))
                    .rotationEffect(.degrees(filled ? 0 : -8))
            }
            .frame(width: size, height: size)
            .background {
                Circle().fill(Color.clear)
                    .fluxGlass(Circle(), interactive: true, fallbackTint: p.glassFill)
                    .opacity(filled ? 0 : 1)
            }
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(sendMode ? settings.t("send") : settings.t("voice_message"))
        .animation(.spring(response: 0.32, dampingFraction: 0.7), value: filled)
    }

    private var recordingRow: some View {
        HStack(spacing: 10) {
            Button {
                _ = recorder.stop(keep: false)
                Haptics.light()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 18))
                    .foregroundStyle(p.danger)
                    .frame(width: 40, height: size)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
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
                .padding(.trailing, 14)
        }
        .padding(.leading, 4)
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
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(p.muted)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(settings.t("cancel"))
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .fluxGlass(RoundedRectangle(cornerRadius: 20, style: .continuous), fallbackTint: p.glassFill)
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
        .fluxGlass(RoundedRectangle(cornerRadius: 26, style: .continuous), fallbackTint: p.glassFill)
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }
}
