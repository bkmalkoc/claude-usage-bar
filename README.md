# Claude Usage Bar

A tiny macOS menu-bar app that shows your Claude Code 5-hour and 7-day rate-limit utilization at a glance.

```
5h 42% · 7d 18%
```

Click for reset timers, status, manual refresh, and quit.

## Install

Requires **macOS 13+** and **Xcode 15+** (Command Line Tools are not enough — you need a full Xcode install for the macOS SDK).

```bash
git clone https://github.com/YOUR-USERNAME/claude-usage-bar.git
cd claude-usage-bar
brew install xcodegen
xcodegen generate
xcodebuild -scheme ClaudeUsageBar -configuration Release -derivedDataPath build
open build/Build/Products/Release/ClaudeUsageBar.app
```

Drag the resulting `ClaudeUsageBar.app` into `/Applications` if you want to keep it.

On first poll, macOS will prompt to read the `Claude Code-credentials` Keychain item — click **Always Allow**. Otherwise you'll be re-prompted every minute.

You must already be logged in to [Claude Code](https://docs.anthropic.com/en/docs/claude-code/) — this app reuses the same OAuth token Claude Code stored in your Keychain. If `claude` works in your terminal, this app will work.

## How it works

Once a minute, the app:

1. Reads the Claude Code OAuth access token from the macOS Keychain (generic password, service `Claude Code-credentials`).
2. Sends a 1-token `POST /v1/messages` to `api.anthropic.com` against Haiku — effectively free.
3. Parses the response headers:
   - `anthropic-ratelimit-unified-5h-utilization` / `…-5h-reset`
   - `anthropic-ratelimit-unified-7d-utilization` / `…-7d-reset`
   - `anthropic-ratelimit-unified-5h-status`

The app never sends your token anywhere except to `api.anthropic.com`. It does not write the token to disk, log it, or share it with any third party. All code is in this repo — read it.

## What it looks like

The status bar text:

```
5h 42% · 7d 18%
```

The dropdown:

```
Claude Code Usage
────────────────────────────
5h window      42%  · resets in 137m
7d window      18%  · resets in 4 day(s)
Status         allow
Updated        14:02:11
────────────────────────────
[ Refresh ]              [ Quit ]
```

States:

- `Claude —` — loading (first poll in flight)
- `Claude !` — error (click to see the message; usually means no Claude Code token in Keychain)

## Troubleshooting

**`Claude !` in the bar.** Click it. The most common cause is no token: run `claude` once in your terminal and log in.

**Numbers don't change.** Anthropic only updates rate-limit headers when you actually use Claude Code. Send a real prompt, then watch.

**Keychain prompts every minute.** You clicked "Allow" instead of "Always Allow". Open *Keychain Access*, find the `Claude Code-credentials` item, *Access Control* tab, add `ClaudeUsageBar.app`.

**Build fails with "no such SDK".** You have Command Line Tools, not full Xcode. Install Xcode from the App Store.

## Auto-launch at login (optional)

System Settings → General → Login Items → drag `ClaudeUsageBar.app` into the "Open at Login" list.

## Credits

Protocol and credential-handling approach borrowed from [HermannBjorgvin/Clawdmeter](https://github.com/HermannBjorgvin/Clawdmeter), which ships the same data to a custom ESP32 device over BLE. This project drops the device side and renders directly in the macOS status bar.

## Project layout

```
ClaudeUsageBar/
  ClaudeUsageBarApp.swift   # @main MenuBarExtra
  UsageStore.swift          # 60s poll loop + state
  AnthropicClient.swift     # API call + header parsing
  Keychain.swift            # SecItemCopyMatching
  MenuContent.swift         # dropdown UI
  Models.swift              # Usage / UsageState
  Info.plist                # LSUIElement = YES (no dock icon)
project.yml                 # xcodegen spec
```

No third-party dependencies. Pure SwiftUI + Foundation + Security.framework.
