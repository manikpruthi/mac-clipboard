# Releasing and Manual CI Packaging

Clipboard Win uses a manual-only GitHub Actions workflow so builds only run when explicitly requested.

## Workflow Details

- **Workflow name:** `Build and Package`
- **Workflow file:** `.github/workflows/build-and-package.yml`
- **Trigger:** Manual `workflow_dispatch` only (no `push`, `pull_request`, or `schedule` triggers)
- **Permissions:** `contents: read` (no GitHub Releases are published; no secrets or live accounts are used)
- **Runner:** `macos-15` (Apple Silicon `arm64`) with `DEVELOPER_DIR=/Applications/Xcode_16.4.app/Contents/Developer`

## How to Run a Build

1. Commit and push your changes to `main`.
2. In GitHub, open **Actions → Build and Package → Run workflow**, keep `Branch: main`, and click **Run workflow** (or run `gh workflow run build-and-package.yml --ref main`).
3. Wait for the job (`Build, Test, and Package (arm64)`) to finish.

## What Runs on GitHub

1. Verifies the runner is `arm64` and prints Swift / Xcode versions.
2. Runs `./test.sh` — offline Swift 6 regression tests covering password-manager markers (`org.nspasteboard.*`, `com.agilebits.onepassword`), text-vs-image precedence, `dyn.*`/promise snapshot filtering, 25 MB image/snapshot limits, 50-item and 200 MB unpinned history caps, pinned exemptions, deduplication, and pasteboard restore state.
3. Runs `./package.sh` — builds the `arm64`-only release `.app`, ad-hoc signs it with a designated requirement pinned to `com.manikpruthi.clipboardwin`, creates `Clipboard-Win-<version>.dmg`, verifies the DMG with `hdiutil verify`, and writes `SHA256SUMS.txt`.
4. Mounts the DMG and verifies `lipo -archs` equals `arm64`, `codesign --verify --strict` passes, and `shasum -a 256 -c SHA256SUMS.txt` passes.
5. Uploads the artifact `clipboard-win-arm64-dmg` (`Clipboard-Win-<version>.dmg` + `SHA256SUMS.txt`) with `retention-days: 7`.

## Downloading and Installing the Artifact

1. Open the completed run in **Actions → Build and Package** and download **`clipboard-win-arm64-dmg`** (or use `gh run download <run-id> -n clipboard-win-arm64-dmg`).
2. Verify the checksum in the extracted folder:
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
3. Open `Clipboard-Win-<version>.dmg` and drag **Clipboard Win.app** into `/Applications`.
4. **Ad-hoc signed / not notarized:** The app is ad-hoc signed (`codesign --sign -`) and is **not** signed with a Developer ID certificate or Apple-notarized. On first launch, right-click **Clipboard Win.app** in `/Applications` → **Open** (or allow it under **System Settings → Privacy & Security → Open Anyway**).
5. Grant **Accessibility** and **Input Monitoring** permissions when prompted.

## What Still Needs a Physical Mac

Headless GitHub Actions runners cannot exercise interactive macOS TCC/window-server flows. Always verify these locally on a physical Apple Silicon Mac:

- Global `Control+Shift+V` hotkey capture and repeat-swallowing via `CGEvent` tap
- macOS **Accessibility** and **Input Monitoring** prompts, grants, and survival across rebuilds
- Menu bar icon, floating panel display/search/keyboard navigation (`↑`/`↓`, `Return`, `⌘P`, `⌘Delete`, `Esc`)
- App-to-app synthetic `⌘V` paste restoration into target apps
