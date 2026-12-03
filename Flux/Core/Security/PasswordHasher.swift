import Foundation
import CommonCrypto
import Security

/// PBKDF2-SHA256, 100k iterations, 16-byte salt - same format as server.js: "iterations:salt:hash" (base64).
enum PasswordHasher {
    static let iterations: UInt32 = 100_000

    static func hash(_ password: String) -> String {
        var salt = [UInt8](repeating: 0, count: 16)
        let count = salt.count
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &salt)
        let key = derive(password, salt: salt, iterations: iterations, length: 32)
        return "\(iterations):\(Data(salt).base64EncodedString()):\(Data(key).base64EncodedString())"
    }

    static func verify(_ password: String, stored: String) -> Bool {
        let parts = stored.split(separator: ":").map(String.init)
        guard parts.count == 3,
              let rounds = UInt32(parts[0]), rounds > 0,
              let salt = Data(base64Encoded: parts[1]),
              let expected = Data(base64Encoded: parts[2]) else { return false }
        let key = derive(password, salt: [UInt8](salt), iterations: rounds, length: expected.count)
        guard key.count == expected.count else { return false }
        var diff: UInt8 = 0
        for (a, b) in zip(key, expected) { diff |= a ^ b }
        return diff == 0
    }

    private static func derive(_ password: String, salt: [UInt8], iterations: UInt32, length: Int) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: length)
        let passwordLength = password.utf8.count
        let saltLength = salt.count
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            password, passwordLength,
            salt, saltLength,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            iterations,
            &out, length)
        return status == Int32(kCCSuccess) ? out : []
    }
}
