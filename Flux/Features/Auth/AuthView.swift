import SwiftUI

/// auth.html: gradient page, white card, Flux star logo, sign in / sign up / verification.
struct AuthView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var toasts: ToastCenter
    @StateObject private var vm = AuthViewModel()
    @FocusState private var focus: Field?

    enum Field: Hashable { case email, password, name, signUpEmail, username, signUpPassword, code }

    var body: some View {
        ZStack {
            Tokens.Gradient.authBackground.ignoresSafeArea()
            ScrollView {
                card
                    .frame(maxWidth: 420)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .environment(\.colorScheme, .light)
    }

    private var card: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                FluxLogoShape()
                    .fill(Tokens.Gradient.logo)
                    .frame(width: 40, height: 40)
                Text(settings.t("brand"))
                    .font(.roboto(24, .medium, relativeTo: .title2))
                    .foregroundStyle(Tokens.Brand.telegramBlue)
            }
            .padding(.bottom, 30)

            Group {
                switch vm.step {
                case .signIn: signInForm
                case .password: passwordForm
                case .signUp: signUpForm
                case .verify: verifyForm
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .padding(.vertical, 30)
        .padding(.horizontal, 20)
        .background(.white, in: RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 12.5, y: 10)
        .animation(settings.spring, value: vm.step)
        .clipped()
    }

    // MARK: Forms

    private var signInForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(settings.t("sign_in_title"), hint: settings.t("sign_in_hint"))
            AuthField(label: settings.t("email_label"), placeholder: settings.t("email_placeholder"), text: $vm.email,
                      kind: .email, focused: focus == .email)
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit(next)
            PrimaryAuthButton(title: settings.t("next"), busy: vm.busy, action: next)
            switchLine(settings.t("dont_have_account"), settings.t("sign_up")) { go(.signUp) }
        }
    }

    private var passwordForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(settings.t("enter_password_title"), hint: vm.email.trimmed)
            AuthField(label: settings.t("password_label"), placeholder: settings.t("password_label"), text: $vm.password,
                      kind: .password, focused: focus == .password)
                .focused($focus, equals: .password)
                .submitLabel(.go)
                .onSubmit(signIn)
            PrimaryAuthButton(title: settings.t("sign_in"), busy: vm.busy, action: signIn)
            switchLine(settings.t("not_you"), settings.t("change_email")) { go(.signIn) }
        }
        .onAppear { focus = .password }
    }

    private var signUpForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(settings.t("create_account_title"), hint: settings.t("create_account_hint"))
            AuthField(label: settings.t("full_name_label"), placeholder: "John Doe", text: $vm.name, kind: .name,
                      focused: focus == .name)
                .focused($focus, equals: .name)
            AuthField(label: settings.t("email_label"), placeholder: settings.t("email_placeholder"), text: $vm.signUpEmail,
                      kind: .email, focused: focus == .signUpEmail)
                .focused($focus, equals: .signUpEmail)
            AuthField(label: settings.t("username_label"), placeholder: "username", text: $vm.username, kind: .username,
                      focused: focus == .username)
                .focused($focus, equals: .username)
            AuthField(label: settings.t("password_label"), placeholder: settings.t("create_password_placeholder"),
                      text: $vm.signUpPassword, kind: .newPassword, focused: focus == .signUpPassword)
                .focused($focus, equals: .signUpPassword)
                .submitLabel(.done)
                .onSubmit(signUp)
            PrimaryAuthButton(title: settings.t("sign_up"), busy: vm.busy, action: signUp)
            switchLine(settings.t("already_have_account"), settings.t("sign_in")) { go(.signIn) }
        }
    }

    private var verifyForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(settings.t("verification_title"), hint: settings.t("verification_hint"))
            Text(settings.t("test_code") + " " + vm.issuedCode)
                .font(.roboto(14, .medium))
                .foregroundStyle(Tokens.Brand.telegramBlue)
                .frame(maxWidth: .infinity)
                .padding(10)
                .background(Color(hex: 0x0088CC, opacity: 0.08), in: RoundedRectangle(cornerRadius: 8))
                .textSelection(.enabled)
            CodeCells(code: $vm.code, focused: $focus)
                .padding(.vertical, 30)
            HStack(spacing: 4) {
                Text(settings.t("didnt_receive_code")).foregroundStyle(Color(hex: 0x666666))
                Button(settings.t("resend_code")) {
                    vm.issueCode()
                    toasts.show(settings.t("code_resent"), .success)
                }
                .font(.roboto(14, .medium))
                .foregroundStyle(Tokens.Brand.telegramBlue)
            }
            .font(.roboto(14, relativeTo: .footnote))
            .padding(.vertical, 15)
            PrimaryAuthButton(title: settings.t("verify"), busy: vm.busy, action: verify)
        }
        .onAppear { focus = .code }
        .onChange(of: vm.code) { _, new in if new.count == 5 { verify() } }
    }

    // MARK: Pieces

    private func heading(_ title: String, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.roboto(22, .bold, relativeTo: .title2))
                .foregroundStyle(Color(hex: 0x333333))
            Text(hint)
                .font(.roboto(14, relativeTo: .subheadline))
                .foregroundStyle(Color(hex: 0x666666))
                .padding(.bottom, 15)
        }
    }

    private func switchLine(_ text: String, _ link: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(text).foregroundStyle(Color(hex: 0x666666))
            Button(link, action: action)
                .font(.roboto(14, .medium))
                .foregroundStyle(Tokens.Brand.telegramBlue)
        }
        .font(.roboto(14, relativeTo: .footnote))
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
    }

    private func go(_ step: AuthViewModel.Step) {
        Haptics.selection()
        focus = nil
        vm.step = step
    }

    // MARK: Actions

    private func run(_ block: () throws -> Void) {
        do {
            try block()
        } catch let e as AuthError {
            toasts.show(settings.t(e.key), .error)
        } catch {
            toasts.show(settings.t("registration_failed"), .error)
        }
    }

    private func next() { run { try vm.continueWithEmail(session) } }

    private func signIn() {
        run {
            try vm.signIn(session)
            toasts.show(settings.t("welcome_back"), .success)
        }
    }

    private func signUp() {
        run {
            try vm.startSignUp(session)
            focus = .code
        }
    }

    private func verify() {
        run {
            try vm.verify(session)
            toasts.show(settings.t("registration_success"), .success)
        }
    }
}

/// .form-group: 14/500 label in #555, 1pt #DDD input with #0088CC focus ring.
private struct AuthField: View {
    enum Kind { case email, password, newPassword, name, username }

    let label: String
    let placeholder: String
    @Binding var text: String
    let kind: Kind
    let focused: Bool
    @State private var reveal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.roboto(14, .medium, relativeTo: .subheadline))
                .foregroundStyle(Color(hex: 0x555555))
            HStack {
                field
                    .font(.roboto(14, relativeTo: .body))
                    .foregroundStyle(Color(hex: 0x111111))
                if isSecure {
                    Button { reveal.toggle() } label: {
                        Image(systemName: reveal ? "eye.slash" : "eye")
                            .foregroundStyle(Color(hex: 0x999999))
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel(reveal ? "Hide password" : "Show password")
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 15)
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.input, style: .continuous)
                    .stroke(focused ? Tokens.Brand.telegramBlue : Color(hex: 0xDDDDDD), lineWidth: 1)
            )
            .background(
                RoundedRectangle(cornerRadius: Tokens.Radius.input + 2, style: .continuous)
                    .stroke(Color(hex: 0x0088CC, opacity: focused ? 0.2 : 0), lineWidth: 2)
                    .padding(-2)
            )
            .animation(.easeOut(duration: 0.3), value: focused)
        }
        .padding(.bottom, 20)
    }

    private var isSecure: Bool { kind == .password || kind == .newPassword }

    @ViewBuilder
    private var field: some View {
        let prompt = Text(placeholder).foregroundStyle(Color(hex: 0x999999))
        if isSecure && !reveal {
            SecureField("", text: $text, prompt: prompt)
                .textContentType(kind == .newPassword ? .newPassword : .password)
        } else {
            TextField("", text: $text, prompt: prompt)
                .textContentType(contentType)
                .keyboardType(kind == .email ? .emailAddress : .default)
                .textInputAutocapitalization(kind == .name ? .words : .never)
                .autocorrectionDisabled(kind != .name)
        }
    }

    private var contentType: UITextContentType? {
        switch kind {
        case .email: return .emailAddress
        case .name: return .name
        case .username: return .username
        case .password: return .password
        case .newPassword: return .newPassword
        }
    }
}

/// .verification-code: five 40x50 cells, 2pt border, 20pt digits. One hidden field drives them.
private struct CodeCells: View {
    @Binding var code: String
    var focused: FocusState<AuthView.Field?>.Binding

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused(focused, equals: .code)
                .opacity(0.02)
                .frame(width: 1, height: 1)
            HStack(spacing: 8) {
                ForEach(0..<5, id: \.self) { i in
                    let chars = Array(code)
                    let active = focused.wrappedValue == .code && i == min(chars.count, 4)
                    Text(i < chars.count ? String(chars[i]) : "")
                        .font(.roboto(22, relativeTo: .title2))
                        .foregroundStyle(Color(hex: 0x111111))
                        .frame(maxWidth: 50, minHeight: 56)
                        .background(
                            RoundedRectangle(cornerRadius: Tokens.Radius.input, style: .continuous)
                                .stroke(active ? Tokens.Brand.telegramBlue : Color(hex: 0xDDDDDD), lineWidth: 2)
                        )
                        .shadow(color: Color(hex: 0x0088CC, opacity: active ? 0.5 : 0), radius: 2.5)
                        .animation(.easeOut(duration: 0.2), value: active)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused.wrappedValue = .code }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Verification code")
        .accessibilityValue(code)
    }
}

private struct PrimaryAuthButton: View {
    let title: String
    var busy: Bool
    var action: () -> Void

    var body: some View {
        Button(action: { Haptics.light(); action() }) {
            ZStack {
                Text(title).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(.white) }
            }
            .font(.roboto(16, .medium, relativeTo: .headline))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Tokens.Brand.telegramBlue, in: RoundedRectangle(cornerRadius: Tokens.Radius.input, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .padding(.top, 10)
        .disabled(busy)
    }
}
