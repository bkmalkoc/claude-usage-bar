import Foundation
import SwiftUI

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var state: UsageState = .loading

    private var task: Task<Void, Never>?
    private let interval: TimeInterval = 60

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: UInt64(60_000_000_000))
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

    private func refresh() async {
        do {
            let usage = try await AnthropicClient.poll()
            self.state = .ok(usage)
        } catch {
            self.state = .error((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    var menuBarTitle: String {
        switch state {
        case .loading: return "Claude —"
        case .error: return "Claude !"
        case .ok(let u): return "5h \(u.fiveHourPct)% · 7d \(u.weeklyPct)%"
        }
    }
}
