import Foundation
import Security

enum Keychain {
    static let service = "Claude Code-credentials"

    static func readClaudeCodeToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: NSUserName(),
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data,
              let blob = String(data: data, encoding: .utf8) else {
            return nil
        }
        return extractAccessToken(from: blob)
    }

    static func extractAccessToken(from blob: String) -> String? {
        let trimmed = blob.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if let data = trimmed.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let direct = json["accessToken"] as? String { return direct }
            for value in json.values {
                if let nested = value as? [String: Any],
                   let token = nested["accessToken"] as? String {
                    return token
                }
            }
        }
        // Regex fallback
        if let range = trimmed.range(of: #""accessToken"\s*:\s*"([^"]+)""#, options: .regularExpression) {
            let match = String(trimmed[range])
            if let valueRange = match.range(of: #"(?<=:\s")[^"]+"#, options: .regularExpression) {
                return String(match[valueRange])
            }
        }
        // Raw token fallback
        if trimmed.range(of: #"^[A-Za-z0-9_\-.~+/=]{20,}$"#, options: .regularExpression) != nil {
            return trimmed
        }
        return nil
    }
}
