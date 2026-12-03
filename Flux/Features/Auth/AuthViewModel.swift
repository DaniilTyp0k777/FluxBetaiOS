import Foundation

@MainActor
final class AuthViewModel: ObservableObject {
    enum Step: Equatable { case signIn, password, signUp, verify }

    @Published var step: Step = .signIn
    @Published var email = ""
    @Published var password = ""
    @Published var name = ""
    @Published var signUpEmail = ""
    @Published var username = ""
    @Published var signUpPassword = ""
    @Published var code = "" {
        didSet {
            let digits = code.filter(\.isNumber)
            if digits != code || digits.count > 5 { code = String(digits.prefix(5)) }
        }
    }
    @Published private(set) var issuedCode = ""
    @Published var busy = false

    /// "Next" on the email form: the account must exist on this device.
    func continueWithEmail(_ session: SessionStore) throws {
        let e = email.trimmed
        guard !e.isEmpty else { throw AuthError.fillAllFields }
        guard e.isValidEmail else { throw AuthError.invalidEmail }
        guard session.account(email: e) != nil else { throw AuthError.accountNotFound }
        step = .password
    }

    func signIn(_ session: SessionStore) throws {
        guard !password.isEmpty else { throw AuthError.fillAllFields }
        busy = true
        defer { busy = false }
        try session.signIn(email: email, password: password)
    }

    /// Validates the sign-up form and issues a local 5-digit code (auth.js generateVerificationCode).
    func startSignUp(_ session: SessionStore) throws {
        try session.validateSignUp(name: name, email: signUpEmail, username: username, password: signUpPassword)
        issueCode()
        step = .verify
    }

    func issueCode() {
        issuedCode = String(format: "%05d", Int.random(in: 0...99_999))
        code = ""
    }

    func verify(_ session: SessionStore) throws {
        guard code == issuedCode else { throw AuthError.invalidCode }
        busy = true
        defer { busy = false }
        try session.signUp(name: name, email: signUpEmail, username: username, password: signUpPassword)
    }
}
