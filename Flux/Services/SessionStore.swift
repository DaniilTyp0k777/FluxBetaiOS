import Foundation
import SwiftData

enum AuthError: Error {
    case fillAllFields, invalidEmail, invalidUsername, passwordTooShort
    case usernameTaken, emailTaken, accountNotFound, wrongPassword, invalidCode

    var key: String {
        switch self {
        case .fillAllFields: return "fill_all_fields"
        case .invalidEmail: return "invalid_email"
        case .invalidUsername: return "invalid_username"
        case .passwordTooShort: return "password_min_8"
        case .usernameTaken: return "username_taken"
        case .emailTaken: return "email_taken"
        case .accountNotFound: return "account_not_found"
        case .wrongPassword: return "wrong_password"
        case .invalidCode: return "invalid_verification_code"
        }
    }
}

/// Local replacement for /api/auth/*, /api/me and /api/users/*.
@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var current: Account?
    let context: ModelContext

    private let sessionService = "com.flux.session"
    private let passwordService = "com.flux.password"

    init(context: ModelContext) {
        self.context = context
        restore()
    }

    // MARK: Lookup

    func allAccounts() -> [Account] {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func account(id: UUID) -> Account? {
        var descriptor = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func account(email: String) -> Account? {
        let e = email.trimmed.lowercased()
        return allAccounts().first { $0.email.lowercased() == e }
    }

    func account(username: String) -> Account? {
        let u = normalizeUsername(username).lowercased()
        return allAccounts().first { $0.username.lowercased() == u }
    }

    /// Search by name, @username or email (GET /api/users/search).
    func search(_ query: String, excluding: UUID?) -> [Account] {
        let q = query.trimmed.lowercased().replacingOccurrences(of: "@", with: "")
        guard !q.isEmpty else { return [] }
        return allAccounts().filter { acc in
            acc.id != excluding && (
                acc.name.lowercased().contains(q) ||
                acc.username.lowercased().contains(q) ||
                acc.email.lowercased().hasPrefix(q))
        }
    }

    // MARK: Auth

    func validateSignUp(name: String, email: String, username: String, password: String) throws {
        guard !name.trimmed.isEmpty, !email.trimmed.isEmpty, !username.trimmed.isEmpty, !password.isEmpty else {
            throw AuthError.fillAllFields
        }
        guard email.trimmed.isValidEmail else { throw AuthError.invalidEmail }
        guard normalizeUsername(username).isValidUsername else { throw AuthError.invalidUsername }
        guard password.count >= 8 else { throw AuthError.passwordTooShort }
        if account(username: username) != nil { throw AuthError.usernameTaken }
        if account(email: email) != nil { throw AuthError.emailTaken }
    }

    func signUp(name: String, email: String, username: String, password: String) throws {
        try validateSignUp(name: name, email: email, username: username, password: password)
        let acc = Account(name: name.trimmed, username: normalizeUsername(username), email: email.trimmed.lowercased())
        context.insert(acc)
        try context.save()
        Keychain.set(PasswordHasher.hash(password), service: passwordService, account: acc.id.uuidString)
        ChatService(context: context).ensureSavedMessages(for: acc)
        begin(acc)
    }

    func signIn(email: String, password: String) throws {
        guard let acc = account(email: email) else { throw AuthError.accountNotFound }
        guard let stored = Keychain.get(service: passwordService, account: acc.id.uuidString),
              PasswordHasher.verify(password, stored: stored) else { throw AuthError.wrongPassword }
        begin(acc)
    }

    func changePassword(current old: String, new: String) throws {
        guard let acc = current else { return }
        guard let stored = Keychain.get(service: passwordService, account: acc.id.uuidString),
              PasswordHasher.verify(old, stored: stored) else { throw AuthError.wrongPassword }
        guard new.count >= 8 else { throw AuthError.passwordTooShort }
        Keychain.set(PasswordHasher.hash(new), service: passwordService, account: acc.id.uuidString)
    }

    func signOut() {
        Keychain.delete(service: sessionService, account: "current")
        current = nil
    }

    func deleteCurrentAccount() {
        guard let acc = current else { return }
        let id = acc.id
        let chats = (try? context.fetch(FetchDescriptor<Chat>(predicate: #Predicate<Chat> { $0.ownerID == id }))) ?? []
        let service = ChatService(context: context)
        for chat in chats { service.deleteChat(chat) }
        let gifts = (try? context.fetch(FetchDescriptor<OwnedGift>(predicate: #Predicate<OwnedGift> { $0.ownerID == id }))) ?? []
        gifts.forEach { context.delete($0) }
        context.delete(acc)
        try? context.save()
        Keychain.delete(service: passwordService, account: id.uuidString)
        signOut()
    }

    // MARK: Profile

    func updateProfile(name: String, username: String, bio: String, avatar: Data?, removeAvatar: Bool) throws {
        guard let acc = current else { return }
        let cleanName = name.trimmed
        let cleanUsername = normalizeUsername(username)
        guard !cleanName.isEmpty, !cleanUsername.isEmpty else { throw AuthError.fillAllFields }
        guard cleanUsername.isValidUsername else { throw AuthError.invalidUsername }
        if let other = account(username: cleanUsername), other.id != acc.id { throw AuthError.usernameTaken }
        acc.name = cleanName
        acc.username = cleanUsername
        acc.bio = bio.trimmed
        if removeAvatar { acc.avatarData = nil } else if let avatar { acc.avatarData = avatar }

        // Other accounts' DM rows show this profile; keep them in sync.
        let me = acc.id
        let meOptional: UUID? = acc.id
        let mirrors = (try? context.fetch(FetchDescriptor<Chat>(predicate: #Predicate<Chat> { $0.peerID == meOptional }))) ?? []
        for chat in mirrors where chat.ownerID != me {
            chat.title = cleanName
            chat.avatarData = acc.avatarData
        }
        try context.save()
    }

    // MARK: Private

    private func begin(_ acc: Account) {
        Keychain.set(acc.id.uuidString, service: sessionService, account: "current")
        current = acc
    }

    private func restore() {
        guard let raw = Keychain.get(service: sessionService, account: "current"),
              let id = UUID(uuidString: raw),
              let acc = account(id: id) else { return }
        current = acc
    }

    private func normalizeUsername(_ raw: String) -> String {
        var u = raw.trimmed
        while u.hasPrefix("@") { u.removeFirst() }
        return u
    }
}
