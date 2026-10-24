import CommonCrypto
import Foundation
import Security

struct Account: Codable, Equatable {
    let email: String
    var name: String
}

enum AccountError: LocalizedError {
    case missingName, invalidEmail, weakPassword, passwordsDontMatch, emailTaken, wrongCredentials, storageFailed

    var errorDescription: String? {
        switch self {
        case .missingName: "Please enter your name."
        case .invalidEmail: "Please enter a valid email address."
        case .weakPassword: "Use at least 8 characters for your password."
        case .passwordsDontMatch: "The passwords don't match."
        case .emailTaken: "An account with this email already exists. Try signing in."
        case .wrongCredentials: "That email and password don't match an account."
        case .storageFailed: "Couldn't save your account. Please try again."
        }
    }
}

/// School Hub accounts, stored on this iPhone. The Keychain holds a salted PBKDF2 hash, never the password.
enum AccountStore {
    private struct Credential: Codable {
        var name: String
        var salt: Data
        var hash: Data
    }

    private static let service = "com.akuanoop.HelloiPhone.accounts"
    private static let rounds: UInt32 = 210_000
    static let minimumPasswordLength = 8

    static func normalize(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func signUp(name: String, email: String, password: String, confirmation: String) throws -> Account {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = normalize(email)
        guard !name.isEmpty else { throw AccountError.missingName }
        guard email.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil else { throw AccountError.invalidEmail }
        guard password.count >= minimumPasswordLength else { throw AccountError.weakPassword }
        guard password == confirmation else { throw AccountError.passwordsDontMatch }
        guard read(email) == nil else { throw AccountError.emailTaken }

        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard status == errSecSuccess else { throw AccountError.storageFailed }
        try write(Credential(name: name, salt: salt, hash: derive(password, salt: salt)), for: email)
        return Account(email: email, name: name)
    }

    static func signIn(email: String, password: String) throws -> Account {
        let email = normalize(email)
        guard let credential = read(email),
              constantTimeEqual(derive(password, salt: credential.salt), credential.hash)
        else { throw AccountError.wrongCredentials }
        return Account(email: email, name: credential.name)
    }

    static func account(email: String) -> Account? {
        read(email).map { Account(email: email, name: $0.name) }
    }

    static func delete(email: String) {
        SecItemDelete(query(for: email) as CFDictionary)
    }

    // MARK: - Keychain

    private static func query(for email: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: email]
    }

    private static func read(_ email: String) -> Credential? {
        var q = query(for: email)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Credential.self, from: data)
    }

    private static func write(_ credential: Credential, for email: String) throws {
        var q = query(for: email)
        q[kSecValueData as String] = try JSONEncoder().encode(credential)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw AccountError.storageFailed }
    }

    // MARK: - Hashing

    private static func derive(_ password: String, salt: Data) -> Data {
        let passwordBytes = Array(password.utf8).map { Int8(bitPattern: $0) }
        var key = [UInt8](repeating: 0, count: 32)
        salt.withUnsafeBytes { saltBytes in
            _ = CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2), passwordBytes, passwordBytes.count,
                saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &key, key.count)
        }
        return Data(key)
    }

    private static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}
