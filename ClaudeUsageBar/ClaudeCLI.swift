import Foundation

enum ClaudeCLIError: LocalizedError {
    case notFound
    case exitCode(Int32, String)
    case timedOut

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "`claude` not found in PATH. Install Claude Code or add it to PATH."
        case .exitCode(let code, let stderr):
            return "claude exited with code \(code): \(stderr.prefix(160))"
        case .timedOut:
            return "claude refresh timed out (30s)"
        }
    }
}

/// Drives the local `claude` CLI to force a Keychain token refresh.
///
/// We never speak Anthropic's OAuth refresh protocol ourselves — instead
/// we hand control to the real Claude Code binary, which refreshes its
/// own token in Keychain. The next `AnthropicClient.poll()` then reads
/// the fresh token.
enum ClaudeCLI {
    /// Resolve the `claude` binary, honoring the user's login shell PATH
    /// (GUI apps don't inherit shell PATH, so `/usr/bin/env claude`
    /// alone is unreliable).
    static func locate() -> URL? {
        let homeRelative = [".claude/local/claude", ".local/bin/claude"]
        let absolute = [
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
            "/usr/bin/claude",
        ]
        for path in absolute where FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        let home = NSHomeDirectory()
        for rel in homeRelative {
            let full = "\(home)/\(rel)"
            if FileManager.default.isExecutableFile(atPath: full) {
                return URL(fileURLWithPath: full)
            }
        }
        if let resolved = whichViaLoginShell("claude") {
            return URL(fileURLWithPath: resolved)
        }
        return nil
    }

    private static func whichViaLoginShell(_ name: String) -> String? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/zsh")
        task.arguments = ["-lc", "command -v \(name)"]
        let out = Pipe()
        task.standardOutput = out
        task.standardError = Pipe()
        do { try task.run() } catch { return nil }
        task.waitUntilExit()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let trimmed = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed?.isEmpty == false) ? trimmed : nil
    }

    /// Force Claude Code to refresh its OAuth token by sending a minimal
    /// non-interactive prompt. Costs roughly one Haiku token.
    static func forceTokenRefresh() async throws {
        guard let claude = locate() else { throw ClaudeCLIError.notFound }

        let task = Process()
        task.executableURL = claude
        // `-p "."` runs a single non-interactive turn. That goes through
        // the auth layer, which refreshes and writes the new token to
        // Keychain before sending the request.
        task.arguments = ["-p", "."]

        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe
        task.standardInput = FileHandle.nullDevice

        try task.run()

        let started = Date()
        while task.isRunning {
            if Date().timeIntervalSince(started) > 30 {
                task.terminate()
                throw ClaudeCLIError.timedOut
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }

        if task.terminationStatus != 0 {
            let stderr = String(
                data: errPipe.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8
            ) ?? ""
            throw ClaudeCLIError.exitCode(task.terminationStatus, stderr)
        }
    }
}
