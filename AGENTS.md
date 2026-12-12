# Repository Guidelines

## Overview

Mac Clipboard (`com.manikpruthi.macclipboard`) is a native Swift 6 / AppKit menu bar clipboard manager for Apple Silicon Macs (`arm64`, macOS 14+). There is no Xcode project or third-party dependency; compilation uses `swiftc` directly via shell scripts.

## Architecture and Source Layout

- `Sources/App/` — `main.swift` (disables `NSAutoFillHeuristicsEnabled`), `AppDelegate.swift` (status bar menu, permission prompts)
- `Sources/Models/Models.swift` — `ClipboardItem` capture, pasteboard snapshots, limits (`maxImageBytes` / `maxSnapshotBytes`), and pasteboard restoration
- `Sources/Services/HistoryService.swift` — polling, deduplication, pinning, count cap (`50` unpinned), and byte cap (`200 MB` unpinned)
- `Sources/Services/HotkeyService.swift` — `CGEvent` tap for `Control+Shift+V` (requires Accessibility + Input Monitoring)
- `Sources/UI/ClipboardPanel.swift` — `NSPanel` popup, search, keyboard navigation
- `Tests/HistoryRegressionTests.swift` — offline history, pasteboard filtering, deduplication, and limits regressions
- `Resources/Info.plist` — bundle metadata and usage descriptions

## Build, Test, and Package Commands

All scripts default to Apple Silicon (`arm64`) only:

```bash
./test.sh            # Compile and run offline history & limits regression tests (arm64)
./build.sh           # Debug build (.app) into ~/Library/Caches/MacClipboardBuild
./build.sh release   # Release build (.app), ad-hoc signed with bundle-ID requirement
./package.sh         # Release build + DMG + SHA256SUMS.txt into release/ (or $MAC_CLIPBOARD_RELEASE_DIR)
```

Optional overrides: `MAC_CLIPBOARD_BUILD_DIR`, `MAC_CLIPBOARD_RELEASE_DIR`, `MAC_CLIPBOARD_ARCH`, `MAC_CLIPBOARD_ARCHS`. The equivalent legacy `CLIPBOARD_WIN_*` overrides still work.

## CI and Verification Boundaries

- **GitHub Actions (`Build and Package`)**: Runs **only** via manual `workflow_dispatch` (`Actions → Run workflow`, `permissions: contents: read`) on `macos-15` (`arm64`, Xcode 16.4). It executes `./test.sh`, `./package.sh`, DMG/signature/`arm64` checks, and uploads a 7-day artifact (`mac-clipboard-arm64-dmg`). No automatic triggers, no GitHub Releases, and no secrets. See [docs/releasing.md](docs/releasing.md).
- **Local physical Mac required**: Global `Control+Shift+V` hotkey event tap, Accessibility and Input Monitoring permission prompts/grants, menu bar UI interaction, and app-to-app synthetic `⌘V` paste cannot be verified in headless CI and must be tested locally on a physical Mac.
