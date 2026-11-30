import Foundation
import Security

/// Lưu API key trong Keychain của máy (an toàn hơn UserDefaults).
/// Key không rời khỏi thiết bị, chỉ được gửi thẳng tới API của nhà cung cấp khi chat.
enum KeyStore {
    private static let service = "com.nu.nucode.apikeys"

    static func set(_ value: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var attributes = query
        attributes[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func get(_ account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static func apiKey(for provider: AIProvider) -> String {
        get("apikey.\(provider.rawValue)")
    }

    static func setAPIKey(_ key: String, for provider: AIProvider) {
        set(key.trimmingCharacters(in: .whitespacesAndNewlines), account: "apikey.\(provider.rawValue)")
    }
}

/// Các lựa chọn không nhạy cảm (model, base URL) lưu ở UserDefaults.
enum AppSettings {
    static func model(for provider: AIProvider) -> String {
        let saved = UserDefaults.standard.string(forKey: "model.\(provider.rawValue)") ?? ""
        return saved.isEmpty ? provider.defaultModel : saved
    }

    static func setModel(_ model: String, for provider: AIProvider) {
        UserDefaults.standard.set(model.trimmingCharacters(in: .whitespacesAndNewlines),
                                  forKey: "model.\(provider.rawValue)")
    }

    static var customBaseURL: String {
        get {
            let saved = UserDefaults.standard.string(forKey: "baseurl.custom") ?? ""
            return saved.isEmpty ? AIProvider.custom.defaultBaseURL : saved
        }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "baseurl.custom") }
    }

    static func baseURL(for provider: AIProvider) -> String {
        provider == .custom ? customBaseURL : provider.defaultBaseURL
    }
}
