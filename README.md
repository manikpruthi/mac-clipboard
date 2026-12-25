# Mac Clipboard

Native macOS menu bar app that brings Windows 11-style clipboard history (`Win+V`) to the Mac. Press **Control+Shift+V** anywhere to open a searchable popup, then pick a text snippet or image to paste into the app you were using.

![Mac Clipboard history panel](docs/screenshots/clipboard-panel.png)

Pinned items stay at the top, image entries get thumbnails, and long text truncates cleanly.

![Searching clipboard history](docs/screenshots/clipboard-search.png)

## Features

- **Global hotkey** — `Control+Shift+V`, swallowed so it never types a stray `V` into your document; press it again to close the panel
- **Text and image history** with thumbnails, capped at 50 unpinned entries and 200 MB of unpinned data to keep memory low (single images over 25 MB are skipped)
- **Live search** — case-insensitive filtering as you type, across the full text
- **Password-safe** — skips anything a password manager marks as concealed or transient ([nspasteboard.org](http://nspasteboard.org) markers)
- **Formatting preserved** — every representation the source app provides (RTF, HTML, file URLs, custom app types) is stored and restored on paste, so bold text, links, spreadsheet cells and Finder files paste back exactly as copied
- **Text first** — when a copy carries both text and a rendered image (spreadsheet cells, rich text, Finder files), the text is kept; browser "Copy Image" still records the image
- **Pinning** — `⌘P` or the right-click menu keeps an entry at the top permanently
- **No duplicates** — re-copying the same content moves the existing entry to the top (keeping the newest formatting) instead of cloning it
- **Hover and selection feedback** with a native accent highlight
- **Light on memory** — about 16 MB at idle with an empty history (memory footprint, as Activity Monitor shows it); it grows with what you keep, within the caps above
- **Menu bar only** — runs as an `LSUIElement`, no Dock icon
- **Apple Silicon (`arm64`) native** — builds for `arm64` by default
- **Native AppKit** — no web views, no third-party dependencies

## Install

### Option 1: GitHub Actions DMG artifact (easiest)

1. Commit and push any changes, then open **Actions → Build and Package → Run workflow** on GitHub (or download the latest **`mac-clipboard-arm64-dmg`** artifact from a recent run; artifacts are kept for 7 days).
2. Unzip the artifact and optionally verify its checksum (`shasum -a 256 -c SHA256SUMS.txt`).
3. Open `Mac-Clipboard-1.2.0.dmg` and drag **Mac Clipboard.app** into `Applications`.
4. Open it from Applications (right-click → **Open** the first time, since the build is ad-hoc signed and not notarized).
5. Grant **Accessibility** and **Input Monitoring** access — see below.

See [docs/releasing.md](docs/releasing.md) for full CI packaging details and what still requires testing on a physical Mac.

### Option 2: Build from source

```bash
./test.sh             # run offline history and limits regression tests (arm64)
./build.sh release    # builds arm64 Mac Clipboard.app
cp -R "$HOME/Library/Caches/MacClipboardBuild/Mac Clipboard.app" /Applications/
open "/Applications/Mac Clipboard.app"
```

### Option 3: Build and package a DMG

```bash
./package.sh          # builds arm64 app, writes release/Mac-Clipboard-<version>.dmg and SHA256SUMS.txt
```

## Permissions

Mac Clipboard installs a session-wide keyboard event tap to catch (and swallow) `Control+Shift+V`, and posts a synthetic `⌘V` when you pick an item. On current macOS this needs two permissions:

- **Accessibility** — to swallow the hotkey and to post the synthetic paste
- **Input Monitoring** — to receive keyboard events at all

1. On first launch the app shows the macOS prompts for whichever is missing. You can also use the menu bar clipboard icon → **Grant … Access…**, which opens the right Settings pane.
2. Enable **Mac Clipboard** under **System Settings → Privacy & Security → Accessibility** and **→ Input Monitoring**.
3. No relaunch needed — the app retries every 3 seconds and starts the hotkey as soon as both are granted. The menu item then reads **Permissions Granted ✓**.

`build.sh` pins the ad-hoc code signature's designated requirement to the bundle identifier, so these grants survive rebuilds. Older builds were signed against their exact binary: if the hotkey does nothing after updating, remove **Mac Clipboard** from both lists with **−** and add it again.

**Upgrading from Clipboard Win (1.1.0):** Quit the older app so it does not intercept the same shortcut. Mac Clipboard 1.2.0 uses a new bundle ID, so grant Accessibility and Input Monitoring to Mac Clipboard if prompted.

To check the hotkey's state, run `log show --info --last 5m --predicate 'subsystem == "com.manikpruthi.macclipboard"'`.

## Usage

| Action | Shortcut |
|---|---|
| Open / close history | `Control+Shift+V` |
| Move selection | `↑` / `↓` |
| Paste selected item | `Return` or click |
| Pin / unpin selected item | `⌘P` (or right-click) |
| Delete selected item | `⌘Delete`, or `Delete` when the search field is empty (or right-click) |
| Dismiss and return to the previous app | `Esc` (or click away) |

The panel opens on whichever display your pointer is on, and dismisses as soon as another app takes focus. The menu bar icon also offers **Clear Unpinned** and **Quit**.

Pasting needs Accessibility. Without it the item is still placed on the clipboard and focus returns to your app, so you can press `⌘V` yourself.

## How it works

- `HistoryService` polls `NSPasteboard.general.changeCount` every 250 ms, dedupes by a SHA-256 of the content, and keeps pinned entries above unpinned ones.
- `ClipboardItem` snapshots every concrete pasteboard representation for faithful re-pasting, stores images as PNG (converting TIFF with ImageIO), records their real pixel size, and pre-renders a 96 px thumbnail once so the list never decodes full images while scrolling.
- `HotkeyService` creates a `CGEvent` tap, ignores key auto-repeat, re-enables itself when macOS disables the tap on timeout, and retries every few seconds until the tap can be created.
- `main.swift` sets `NSAutoFillHeuristicsEnabled` to false for this app, so focusing the search field doesn't spawn an extra "AutoFill (Mac Clipboard)" helper process.
- `ClipboardPanel` is a borderless `NSPanel` with vibrancy, reusable row and cell views, and a local key monitor for navigation.

Pasting writes the stored snapshot back to the pasteboard (falling back to plain text, or PNG with TIFF created on demand), reactivates the previous frontmost app, then posts a synthetic `⌘V` — so history itself never pollutes the history.

### Known limitations

- History lives in memory only and is cleared when the app quits.
- A copy whose representations add up to more than 25 MB is kept as plain text or PNG only, without formatting.
- File promises and system-synthesized (`dyn.*`) types aren't captured, so apps that copy only via file promises may paste plain content.
- The hotkey and the synthetic paste use the physical `V` key position (ANSI keycode 9), so on non-QWERTY layouts such as Dvorak the keys differ.

## Requirements

- Apple Silicon Mac (`arm64`), macOS 14 or later
- Xcode Command Line Tools (`xcode-select --install`) to build; Xcode 16+ also works
- `package.sh` creates the DMG with `diskutil image create` when available and falls back to `hdiutil create` on macOS 15 and earlier
- Ad-hoc signed (not notarized), so the first launch needs right-click → **Open**

## Project layout

```
mac-clipboard/
├── .github/workflows/
│   └── build-and-package.yml  manual workflow_dispatch CI/packaging on macos-15 (arm64)
├── Sources/
│   ├── App/                   AppDelegate (status item, permissions), main.swift
│   ├── Models/                ClipboardItem — pasteboard capture and paste
│   ├── Services/              HistoryService, HotkeyService
│   └── UI/                    ClipboardPanel — popup, rows, search, keyboard
├── Tests/                     offline history and limits regression tests
├── Resources/                 Info.plist
├── docs/
│   ├── releasing.md           manual CI workflow, artifact verification, and physical Mac checks
│   └── screenshots/
├── build.sh                   builds an arm64 .app into ~/Library/Caches/MacClipboardBuild
├── package.sh                 builds + wraps it in a DMG + SHA256SUMS.txt
└── test.sh                    compiles and runs Tests/HistoryRegressionTests.swift
```

## License

MIT — see [LICENSE](LICENSE).
