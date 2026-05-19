import Foundation
import SwiftUI

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var state: UsageState = .loading
    @Published private(set) var isRefreshingCreds: Bool = false

    private var task: Task<Void, Never>?
    private static let pollInterval: TimeInterval = 60

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(
                    nanoseconds: UInt64(Self.pollInterval * 1_000_000_000)
                )
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    func refreshNow() {
        Task { await refresh() }
    }

    /// Force a Claude Code OAuth refresh and re-poll. Bound to the
    /// "Refresh credentials" menu item and triggered automatically
    /// when poll() detects an expired token or gets a 401.
    func refreshCredentials() {
        Task { await refreshCredentialsAndPoll() }
    }

    private func refresh() async {
        do {
            let usage = try await AnthropicClient.poll()
            self.state = .ok(usage)
        } catch let error as AnthropicClientError {
            switch error {
            case .expiredToken:
                await refreshCredentialsAndPoll()
            case .http(let code, _) where code == 401:
                await refreshCredentialsAndPoll()
            default:
                self.state = .error(error.errorDescription ?? "error")
            }
        } catch {
            self.state = .error(error.localizedDescription)
        }
    }

    private func refreshCredentialsAndPoll() async {
        guard !isRefreshingCreds else { return }
        isRefreshingCreds = true
        defer { isRefreshingCreds = false }

        do {
            try await ClaudeCLI.forceTokenRefresh()
        } catch {
            self.state = .error(
                "Couldn't refresh credentials: "
                + ((error as? LocalizedError)?.errorDescription
                   ?? error.localizedDescription)
            )
            return
        }

        // Token should now be fresh in Keychain — poll once.
        do {
            let usage = try await AnthropicClient.poll()
            self.state = .ok(usage)
        } catch {
            self.state = .error(
                "Refreshed credentials but poll still failed: "
                + ((error as? LocalizedError)?.errorDescription
                   ?? error.localizedDescription)
            )
        }
    }

    var menuBarTitle: String {
        if isRefreshingCreds { return "Claude …" }
        switch state {
        case .loading: return "Claude —"
        case .error: return "Claude !"
        case .ok(let u): return "5h \(u.fiveHourPct)% · 7d \(u.weeklyPct)%"
        }
    }
}
