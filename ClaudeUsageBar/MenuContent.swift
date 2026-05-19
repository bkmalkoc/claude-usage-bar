import SwiftUI

struct MenuContent: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Claude Code Usage")
                .font(.headline)

            Divider()

            switch store.state {
            case .loading:
                Text("Loading…").foregroundStyle(.secondary)
            case .error(let message):
                Text("Error").foregroundStyle(.red).bold()
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            case .ok(let u):
                row(label: "5h window", pct: u.fiveHourPct, reset: u.fiveHourResetMinutes)
                row(label: "7d window", pct: u.weeklyPct, reset: u.weeklyResetMinutes)
                HStack {
                    Text("Status").foregroundStyle(.secondary)
                    Spacer()
                    Text(u.status).monospaced()
                }
                HStack {
                    Text("Updated").foregroundStyle(.secondary)
                    Spacer()
                    Text(u.fetchedAt, style: .time).monospaced()
                }
            }

            Divider()

            if store.isRefreshingCreds {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Refreshing credentials via Claude Code…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Refresh") { store.refreshNow() }
                Button("Refresh creds") { store.refreshCredentials() }
                    .disabled(store.isRefreshingCreds)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(12)
        .frame(width: 260)
    }

    @ViewBuilder
    private func row(label: String, pct: Int, reset: Int) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text("\(pct)%").monospaced().bold()
            Text("· resets in \(reset)m")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
