import Foundation
import CryptoKit
import Security
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

public enum PrivateVaultError: LocalizedError {
    case keyGenerationFailed
    case encryptionFailed
    case decryptionFailed
    case invalidBackupPassword
    case integrityCheckFailed
    case biometricUnavailable(String)

    public var errorDescription: String? {
        switch self {
        case .keyGenerationFailed: return "私密保险库密钥初始化失败"
        case .encryptionFailed: return "数据加密失败"
        case .decryptionFailed: return "数据解密失败或密钥不匹配"
        case .invalidBackupPassword: return "备份密码错误或文件已损坏"
        case .integrityCheckFailed: return "备份文件完整性校验失败"
        case .biometricUnavailable(let msg): return msg
        }
    }
}

/// 私密健康档案加密与身份验证保险库（CryptoKit AES-GCM + Keychain + LocalAuthentication）
public final class PrivateVaultCrypto: @unchecked Sendable {
    private static let service = "com.mimifitness.MimiAIFitness.privatevault"
    private static let masterKeyAccount = "private_vault_aes256_key"
    private static let pinHashAccount = "private_vault_pin_sha256"
    private static let pinSaltAccount = "private_vault_pin_salt"

    private var cachedKeyData: Data?
    private let lock = NSLock()

    public init(ephemeralKeyForTesting: SymmetricKey? = nil) {
        if let key = ephemeralKeyForTesting {
            self.cachedKeyData = key.withUnsafeBytes { Data($0) }
        }
    }

    // MARK: - 主密钥管理（Keychain 存储 256-bit AES 密钥）

    public func loadOrCreateMasterKey() throws -> SymmetricKey {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cachedKeyData {
            return SymmetricKey(data: cached)
        }
        if let existing = Self.readKeychainData(account: Self.masterKeyAccount), existing.count == 32 {
            cachedKeyData = existing
            return SymmetricKey(data: existing)
        }
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }
        try Self.saveKeychainData(keyData, account: Self.masterKeyAccount)
        cachedKeyData = keyData
        return newKey
    }

    // MARK: - AES-GCM 加密与解密（结构化数据与私密照片通用）

    public func encryptData(_ plaintext: Data) throws -> Data {
        let key = try loadOrCreateMasterKey()
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw PrivateVaultError.encryptionFailed
        }
        return combined
    }

    public func decryptData(_ combined: Data) throws -> Data {
        let key = try loadOrCreateMasterKey()
        let box = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(box, using: key)
    }

    public func encryptCodable<T: Codable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(value)
        let encrypted = try encryptData(data)
        return encrypted.base64EncodedString()
    }

    public func decryptCodable<T: Codable>(_ type: T.Type, base64Cipher: String) throws -> T {
        guard let cipherData = Data(base64Encoded: base64Cipher) else {
            throw PrivateVaultError.decryptionFailed
        }
        let plaintext = try decryptData(cipherData)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: plaintext)
    }

    // MARK: - 加密备份（使用独立用户密码派生密钥 + SHA256 完整性校验）

    public func encryptBackup(_ payload: Data, password: String) throws -> Data {
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let key = deriveKey(password: password, salt: salt)
        let digest = Data(SHA256.hash(data: payload))
        var envelope = Data()
        envelope.append(digest) // 32 bytes integrity hash
        envelope.append(payload)

        let sealed = try AES.GCM.seal(envelope, using: key)
        guard let combined = sealed.combined else {
            throw PrivateVaultError.encryptionFailed
        }
        var output = Data("MIMIVLT1".utf8) // 8 bytes magic header
        output.append(salt)                 // 16 bytes salt
        output.append(combined)             // nonce + ciphertext + tag
        return output
    }

    public func decryptBackup(_ archiveData: Data, password: String) throws -> Data {
        let header = Data("MIMIVLT1".utf8)
        guard archiveData.count > 8 + 16 + 28,
              archiveData.prefix(8) == header else {
            throw PrivateVaultError.invalidBackupPassword
        }
        let salt = archiveData.subdata(in: 8..<24)
        let combined = archiveData.subdata(in: 24..<archiveData.count)
        let key = deriveKey(password: password, salt: salt)

        let opened: Data
        do {
            let box = try AES.GCM.SealedBox(combined: combined)
            opened = try AES.GCM.open(box, using: key)
        } catch {
            throw PrivateVaultError.invalidBackupPassword
        }
        guard opened.count >= 32 else {
            throw PrivateVaultError.integrityCheckFailed
        }
        let expectedHash = opened.prefix(32)
        let payload = opened.subdata(in: 32..<opened.count)
        let actualHash = Data(SHA256.hash(data: payload))
        guard expectedHash == actualHash else {
            throw PrivateVaultError.integrityCheckFailed
        }
        return payload
    }

    private func deriveKey(password: String, salt: Data) -> SymmetricKey {
        // 迭代拉伸密钥，防止弱密码暴力破解
        var material = Data(password.utf8) + salt
        for _ in 0..<10_000 {
            material = Data(SHA256.hash(data: material))
        }
        return SymmetricKey(data: material)
    }

    // MARK: - 独立密码管理（不依赖 Face ID，独立保存在 Keychain）

    public func hasPasscode() -> Bool {
        Self.readKeychainData(account: Self.pinHashAccount) != nil
    }

    public func setPasscode(_ passcode: String) throws {
        let trimmed = passcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let hash = Self.hashPasscode(trimmed, salt: salt)
        try Self.saveKeychainData(salt, account: Self.pinSaltAccount)
        try Self.saveKeychainData(hash, account: Self.pinHashAccount)
    }

    public func verifyPasscode(_ passcode: String) -> Bool {
        guard let salt = Self.readKeychainData(account: Self.pinSaltAccount),
              let expected = Self.readKeychainData(account: Self.pinHashAccount) else {
            return false
        }
        let actual = Self.hashPasscode(passcode.trimmingCharacters(in: .whitespacesAndNewlines), salt: salt)
        return actual == expected
    }

    public func clearPasscode() {
        Self.deleteKeychainItem(account: Self.pinHashAccount)
        Self.deleteKeychainItem(account: Self.pinSaltAccount)
    }

    private static func hashPasscode(_ passcode: String, salt: Data) -> Data {
        var data = Data(passcode.utf8) + salt
        for _ in 0..<5000 {
            data = Data(SHA256.hash(data: data))
        }
        return data
    }

    // MARK: - Face ID / Touch ID 身份验证

    public func authenticateWithBiometrics() async -> Result<Void, PrivateVaultError> {
        #if canImport(LocalAuthentication)
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .failure(.biometricUnavailable(error?.localizedDescription ?? "当前设备未开启或不支持 Face ID / 生物识别"))
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "解锁您的男性私密健康档案") { success, evalError in
                if success {
                    continuation.resume(returning: .success(()))
                } else {
                    continuation.resume(returning: .failure(.biometricUnavailable(evalError?.localizedDescription ?? "生物识别验证未通过")))
                }
            }
        }
        #else
        return .failure(.biometricUnavailable("当前环境不支持 LocalAuthentication"))
        #endif
    }

    // MARK: - 私密照片独立加密目录（绝不进入系统照片图库）

    public static func encryptedPhotosDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = docs.appendingPathComponent("MimiAIFitness/PrivateVault/EncryptedPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var rv = URLResourceValues()
        rv.isExcludedFromBackup = true // 默认禁止 iCloud 自动同步
        var mutableDir = dir
        try? mutableDir.setResourceValues(rv)
        return dir
    }

    public func saveEncryptedPhoto(_ jpegData: Data, id: String) throws -> String {
        let encrypted = try encryptData(jpegData)
        let filename = "\(id).enc"
        let url = Self.encryptedPhotosDirectory().appendingPathComponent(filename)
        try encrypted.write(to: url, options: [.atomic, .completeFileProtection])
        return filename
    }

    public func loadDecryptedPhoto(filename: String) throws -> Data {
        let url = Self.encryptedPhotosDirectory().appendingPathComponent(filename)
        let encrypted = try Data(contentsOf: url)
        return try decryptData(encrypted)
    }

    public func deleteEncryptedPhoto(filename: String) {
        let url = Self.encryptedPhotosDirectory().appendingPathComponent(filename)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Keychain 底层读写

    private static func saveKeychainData(_ data: Data, account: String) throws {
        deleteKeychainItem(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw PrivateVaultError.keyGenerationFailed
        }
    }

    private static func readKeychainData(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return data
    }

    private static func deleteKeychainItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
