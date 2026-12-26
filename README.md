# WhereIsPP

A lightweight, zero-dependency native macOS launcher built in Swift (SwiftUI + AppKit) as a minimal personal replacement for Raycast.

![WhereIsPP macOS launcher in the P2SK8 Cobalt theme on its first page showing Most Used apps, Recent items, the most recent screenshot with thumbnail, and the iced coffee mascot sticker at the top left](docs/screenshots/first-page.png)

![WhereIsPP macOS launcher in the P2SK8 Cobalt theme showing the inline calculator evaluating 15% of 240 to 36](docs/screenshots/p2sk8-cobalt.png)

## Features

- **App Launcher** — Instant fuzzy search across `/Applications`, `/System/Applications`, `~/Applications`, and Finder, with frecency ranking and cached native icons.
- **File & Folder Search** — Type any file or folder name directly (no prefix required) using a fast shallow fuzzy index plus macOS Spotlight (`MDQuery`), with `⏎` to open and `⌘⏎` to reveal in Finder.
- **System Settings Deep Links** — Jump directly to 38 macOS System Settings panes using natural keywords (e.g., `brightness` / `change brightness` → Displays, `dark mode` → Appearance, `volume` → Sound, `keyboard shortcuts` → Keyboard).
- **Inline Calculator** — Safe, live math evaluation (`+ - * / % ^`, parentheses, percentages like `15% of 240`, `200 + 10%`, constants, and math functions). Press `⏎` to copy.
- **Offline Dictionary** — Built-in macOS `DictionaryServices` definitions shown automatically below matching apps (or prioritized with `d <word>` / `define <word>`). Press `⏎` to expand inline or `⌘⏎` to open in Dictionary.app.
- **Slash Commands & Cloud AI** — Prefix commands with `/`: `/ai <prompt>` for quick inline streamed answers, `/chat` for interactive multi-turn AI chat, `/theme` to switch themes live (**Native Glass**, **P2SK8 Cobalt**, **Catppuccin Mocha**, **Retro Terminal**), and `/settings` to configure **Gemini**, **OpenAI**, or **Claude** (API keys stored securely in macOS Keychain).
- **In My Life Vocabulary (MCP)** — Connect to your [in-my-life](https://github.com/p2sk8/in-my-life) `/mcp` server via OAuth 2.1 + PKCE (tokens stored in Keychain): use `/vocab [word]` for English/Thai meanings, status, progress, and due counts, `/learn <word>` (or `⌘L` on any offline Dictionary result) to add words to Learning.
- **AI Usage** — `/usage` shows how much of your Claude and Antigravity limits you have used, with reset times, and the footer shows each one's 5-hour usage next to its app icon. It reads the local files saved by [Punpun Me Token](https://github.com/p2sk8/punpun-me-token), which must be running to keep them current.
- **Clipboard History** — `/clip` lists the text, links, and images you copied, newest first, and is searchable by typing. It is off until you turn it on, keeps 100 items for up to 7 days in a folder only your account can read, and skips copies marked as secret or made in password apps.
- **Recent Screenshots** — The newest screenshot also appears on the first page (empty search) below Most Used and Recent, and `/shots` lists your newest screenshots as small pictures. Press `⏎` or click to copy the image, or press `⌘⏎` to show it in Finder.
- **App Switcher** — An optional `⌘Tab` that shows your open apps, last used first, with the windows of the picked app below. Finder is left out unless you turn on **Show Finder**. **Icon size** has four choices, from Small to Extra Large. It is off until you turn it on in **App Switcher** in the menu bar menu, and needs the Accessibility permission. It shows window titles, never pictures of windows. It stays off while BetterCmdTab or AltTab runs, and the macOS switcher returns when WhereIsPP quits.
- **Native macOS UX** — Translucent glass floating panel adapting to Light & Dark mode, global `⌘Space` hotkey (this one needs no Accessibility permission), menu bar icon, and `SMAppService` Launch at Login.

## Requirements

- macOS 14+ (Apple Silicon / Intel)
- Xcode / Swift 6 toolchain

## Build & Install

```bash
# Run unit tests
swift test

# Build & package dist/WhereIsPP.app
./scripts/bundle.sh

# Build & install directly into /Applications/WhereIsPP.app
./scripts/bundle.sh --install
```

> **Tip:** To use `⌘Space`, disable Spotlight's shortcut in **System Settings → Keyboard → Keyboard Shortcuts → Spotlight**, or switch to `⌥Space` / `⌃Space` from the menu bar icon.

### Signing on your own Mac (optional)

Without a certificate, the app is signed ad hoc, and macOS sees every build as a new app. You may then have to give the Accessibility permission again after each build. One self-signed certificate avoids that:

```bash
./scripts/make-signing-certificate.sh
```

It makes a certificate named `WhereIsPP Local Signing` in your login keychain, for code signing only. The private key never leaves the keychain, and no trust settings change. `bundle.sh` uses it when it is there. The first time, macOS asks for your Mac password: choose **Always Allow**. It does not stop macOS asking about saved keys and logins after a new build, and it does not make the app trusted on other Macs.

- **Remove it:** `security delete-identity -c "WhereIsPP Local Signing" ~/Library/Keychains/login.keychain-db`
- **Make it again:** remove it, then run the script again. The Accessibility permission must then be given once more.
- **Sign ad hoc anyway:** `ADHOC_SIGN=1 ./scripts/bundle.sh`

## App Switcher keys

Hold `⌘` and press:

| Key | Action |
| --- | --- |
| `Tab` / `⇧Tab` or `→` / `←` | Next or previous app |
| `↓` / `↑` | Choose a window of the picked app |
| `H` | Hide or show the app |
| `Q` | Quit the app |
| `⏎`, a click, or letting go of `⌘` | Switch |
| `Esc` | Cancel |

A quick `⌘Tab` goes to the last app without showing the panel. In password fields macOS hides the keys, so its own switcher opens there. macOS lists only the windows on the Space you are looking at, so a full screen window can be missing until you have visited it once.

## Slash Commands & Shortcuts

| Input / Shortcut | Action |
| --- | --- |
| `/` | List available slash commands (`Tab` to autocomplete) |
| `/ai <prompt>` | Ask AI a quick question (streams inline) |
| `/chat [prompt]` | Open interactive multi-turn AI chat |
| `/vocab [word]` | Look up word info (English/Thai/status/progress) or due count in In My Life |
| `/learn <word>` | Add a word to Learning in In My Life (`⌘L` also works on offline Dictionary) |
| `/theme [name]` | Switch theme live (Native Glass, P2SK8 Cobalt, Catppuccin Mocha, Retro Terminal) |
| `/usage` | Show Claude and Antigravity usage limits |
| `/clip [text]` | Clipboard history: `⏎` copies, `⌘D` deletes one, `⌘K` twice clears all, `⌘P` pauses |
| `/shots` | Recent screenshots: `⏎` copies the image, `⌘⏎` shows it in Finder, `Tab` switches to `/clip` |
| `/settings` | Open AI provider & In My Life connection settings |
| `⌘Space` | Toggle launcher |
| `↑` / `↓` or `⌃P` / `⌃N` | Move selection |
| `⏎` | Launch app / copy math result / expand dictionary / send AI prompt |
| `⌘⏎` | Reveal app in Finder / open in Dictionary.app |
| `⌘C` | Copy result, AI reply, definition, or app path |
| `⌘K` | Clear AI chat history (in AI mode) |
| `⌘1`–`⌘9` | Quick-trigger visible result |
| `Esc` | Stop streaming / exit AI or dictionary view / close |
