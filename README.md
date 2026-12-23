# WhereIsPP

A lightweight, zero-dependency native macOS launcher built in Swift (SwiftUI + AppKit) as a minimal personal replacement for Raycast.

## Features

- **App Launcher** — Instant fuzzy search across `/Applications`, `/System/Applications`, `~/Applications`, and Finder, with frecency ranking and cached native icons.
- **Inline Calculator** — Safe, live math evaluation (`+ - * / % ^`, parentheses, percentages like `15% of 240`, `200 + 10%`, constants, and math functions). Press `⏎` to copy.
- **Offline Dictionary** — Built-in macOS `DictionaryServices` definitions shown automatically below matching apps (or prioritized with `d <word>` / `define <word>`). Press `⏎` to expand inline or `⌘⏎` to open in Dictionary.app.
- **Native macOS UX** — Translucent glass floating panel adapting to Light & Dark mode, global `⌘Space` hotkey (no Accessibility permission required), menu bar icon, and `SMAppService` Launch at Login.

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

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘Space` | Toggle launcher |
| `↑` / `↓` or `⌃P` / `⌃N` | Move selection |
| `⏎` | Launch app / copy math result / expand dictionary |
| `⌘⏎` | Reveal app in Finder / open in Dictionary.app |
| `⌘C` | Copy result, definition, or app path |
| `⌘1`–`⌘9` | Quick-trigger visible result |
| `Esc` | Collapse expanded definition or close |
