# Claude Usage Bar

A tiny macOS menu-bar app that shows your Claude Code 5-hour and 7-day rate-limit utilization at a glance.

```
5h 42% · 7d 18%
```

Click the bar for reset timers, status, manual refresh, and quit. No dock icon, no window, no settings to configure.

> [!IMPORTANT]
> **Disclaimer.** This app reads the OAuth token Claude Code stores in your macOS Keychain and uses it to query `api.anthropic.com` directly. Anthropic's [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) state that OAuth credentials issued to Free/Pro/Max plans are intended for use by Claude Code and Claude.ai only. Using them from third-party tools may violate those terms. This project is provided as-is for personal experimentation. Use at your own discretion — the maintainers accept no responsibility for account actions taken by Anthropic.

## Install

Requires **macOS 13+**, **Xcode 15+** (full Xcode — Command Line Tools alone won't work), and an active **Claude Code** login.

```bash
git clone https://github.com/bkmalkoc/claude-usage-bar.git
cd claude-usage-bar
brew install xcodegen
./build.sh
open build/Build/Products/Release/ClaudeUsageBar.app
```

Drag `ClaudeUsageBar.app` into `/Applications` if you want to keep it.

On first poll, macOS will prompt to read the `Claude Code-credentials` Keychain item — click **Always Allow** or you'll be re-prompted every minute.

If `claude` works in your terminal, this app will work.

## How it works

Once a minute, the app:

1. Reads the Claude Code OAuth access token from the macOS Keychain (generic password, service `Claude Code-credentials`).
2. Sends a 1-token `POST /v1/messages` to `api.anthropic.com` against Haiku — effectively free.
3. Parses the response headers:
   - `anthropic-ratelimit-unified-5h-utilization` / `…-5h-reset`
   - `anthropic-ratelimit-unified-7d-utilization` / `…-7d-reset`
   - `anthropic-ratelimit-unified-5h-status`

Claude Code's access token expires roughly every few hours. When it does, the app shells out to the local `claude` CLI to force Claude Code to refresh its own token in Keychain — then re-polls. We never speak Anthropic's OAuth refresh protocol ourselves; we hand control to the real Claude Code binary.

## What it looks like

Status bar text:

```
5h 42% · 7d 18%
```

Dropdown:

```
Claude Code Usage
────────────────────────────
5h window      42%  · resets in 137m
7d window      18%  · resets in 4 day(s)
Status         allow
Updated        14:02:11
────────────────────────────
[ Refresh ] [ Refresh creds ]    [ Quit ]
```

States:

- `Claude —` — loading (first poll in flight)
- `Claude …` — refreshing OAuth token via `claude` CLI
- `Claude !` — error (click for details)

## Security & Privacy

- **The OAuth token never leaves your machine** except in `Authorization` headers sent to `api.anthropic.com`.
- The app does not write the token to disk, log it, or transmit it to any third party.
- The app has no network access of its own beyond `api.anthropic.com`.
- No telemetry. No crash reporting. No update check.
- All code is in this repo — read it before running.

The full source touched by your credentials is two files: [`Keychain.swift`](ClaudeUsageBar/Keychain.swift) (reads the token from Keychain) and [`AnthropicClient.swift`](ClaudeUsageBar/AnthropicClient.swift) (sends it to `api.anthropic.com`). Audit them.

## Troubleshooting

**`Claude !` in the bar.** Click it. The dropdown shows the actual error. Most common causes:

- *No token in Keychain* → run `claude` in your terminal and log in.
- *Token expired* → app will auto-refresh via `claude -p "."`. If that fails (e.g. `claude` not on `PATH` for GUI apps), use the **Refresh creds** button or run `claude` once manually.
- *HTTP 401* → token is invalid or revoked. Re-authenticate Claude Code.

**Numbers don't change.** Anthropic only updates rate-limit headers when you actually use Claude Code. Send a real prompt, then watch.

**Keychain prompts every minute.** You clicked "Allow" instead of "Always Allow". Open *Keychain Access*, find the `Claude Code-credentials` item, *Access Control* tab, add `ClaudeUsageBar.app`.

**Build fails with "no such SDK".** You have Command Line Tools, not full Xcode. Install Xcode from the App Store.

## Auto-launch at login (optional)

System Settings → General → Login Items → drag `ClaudeUsageBar.app` into the "Open at Login" list.

## Project layout

```
ClaudeUsageBar/
  ClaudeUsageBarApp.swift   # @main MenuBarExtra
  UsageStore.swift          # 60s poll loop + state
  AnthropicClient.swift     # API call + header parsing
  Keychain.swift            # SecItemCopyMatching
  ClaudeCLI.swift           # shells out to `claude` to refresh OAuth
  MenuContent.swift         # dropdown UI
  Models.swift              # Usage / UsageState
  Info.plist                # LSUIElement = YES (no dock icon)
project.yml                 # xcodegen spec
build.sh                    # one-shot Release build
```

No third-party dependencies. Pure SwiftUI + Foundation + Security.framework.

## Contributing

PRs welcome. Keep the dependency surface at zero — Foundation/SwiftUI/Security only. Keep the binary tiny. Keep the security story unchanged: token reads only from Keychain, token sends only to `api.anthropic.com`.

Ideas if you want to pick something up:

- Color/icon thresholds (warning >80%, critical >95%)
- Sparkline of utilization over the last hour
- Native `SMAppService` login-item toggle inside the dropdown
- Linux port (read from `~/.claude/.credentials.json` instead of Keychain)
- Notarization workflow so non-developers can run a signed binary

## Credits

Protocol and credential-handling approach borrowed from [HermannBjorgvin/Clawdmeter](https://github.com/HermannBjorgvin/Clawdmeter), which ships the same data to a custom ESP32 device over BLE. This project drops the device side and renders directly in the macOS status bar.

## License

No license is included. By default this means all rights are reserved — the code is public for inspection but not granted for reuse, modification, or redistribution. If you want to use this code, open an issue and we'll talk.
