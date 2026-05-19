import Foundation

enum AnthropicClientError: LocalizedError {
    case missingToken
    case expiredToken
    case http(Int, String)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "No Claude Code token in Keychain. Run `claude` in your terminal to log in."
        case .expiredToken:
            return "Claude Code access token expired. Run `claude` (or any prompt) in your terminal to refresh it, then click Refresh."
        case .http(let code, let body): return "HTTP \(code): \(body.prefix(160))"
        case .transport(let error): return error.localizedDescription
        }
    }
}

struct AnthropicClient {
    static let url = URL(string: "https://api.anthropic.com/v1/messages")!

    static let body: Data = {
        let payload: [String: Any] = [
            "model": "claude-haiku-4-5-20251001",
            "max_tokens": 1,
            "messages": [["role": "user", "content": "hi"]],
        ]
        return try! JSONSerialization.data(withJSONObject: payload)
    }()

    static func poll() async throws -> Usage {
        guard let creds = Keychain.readClaudeCodeCredentials() else {
            throw AnthropicClientError.missingToken
        }
        if creds.isExpired { throw AnthropicClientError.expiredToken }
        let token = creds.accessToken
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("claude-code/2.1.5", forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = body
        request.timeoutInterval = 20

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw AnthropicClientError.transport(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw AnthropicClientError.http(0, "no response")
        }
        // We accept any status — headers are present on 200 and on rate-limit denials.
        let now = Date()

        func header(_ name: String) -> String? {
            return http.value(forHTTPHeaderField: name)
        }

        // If Anthropic didn't return the rate-limit headers, the request was
        // rejected before metering — surface the HTTP status + body so the
        // dropdown shows what actually went wrong instead of "unknown / 0%".
        if header("anthropic-ratelimit-unified-5h-utilization") == nil {
            let bodyStr = String(data: data, encoding: .utf8) ?? ""
            throw AnthropicClientError.http(http.statusCode, bodyStr)
        }

        func pct(_ raw: String?) -> Int {
            guard let raw, let v = Double(raw) else { return 0 }
            return Int((v * 100).rounded())
        }

        func resetMinutes(_ raw: String?) -> Int {
            guard let raw, let ts = Double(raw) else { return 0 }
            let mins = (ts - now.timeIntervalSince1970) / 60.0
            return mins > 0 ? Int(mins.rounded()) : 0
        }

        return Usage(
            fiveHourPct: pct(header("anthropic-ratelimit-unified-5h-utilization")),
            fiveHourResetMinutes: resetMinutes(header("anthropic-ratelimit-unified-5h-reset")),
            weeklyPct: pct(header("anthropic-ratelimit-unified-7d-utilization")),
            weeklyResetMinutes: resetMinutes(header("anthropic-ratelimit-unified-7d-reset")),
            status: header("anthropic-ratelimit-unified-5h-status") ?? "unknown",
            fetchedAt: now
        )
    }
}
