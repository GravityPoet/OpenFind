<h2 align="center">🌐 <a href="./README-zh.md">中文用户：点击查看中文版本</a></h2>

# 🚀 OpenFind

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](LICENSE)
[![Platform: macOS 14+](https://img.shields.io/badge/Platform-macOS_14+-black.svg)](https://apple.com)
[![Swift: 6.0](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

**One App, 5 Creative Tools**  
*Millisecond Deep Search, Encrypted OCR Clipboard, Lid-Closed KeepAwake, External Disk Assistant & KeyLock.*

OpenFind frees you from multi-app lag: **Zero-latency search inside ZIPs and PDFs**, **Instant text extraction from screenshot clipboards with AES encryption**, **Keep servers and builds running with lid closed**, and **Check external-disk status on demand with one-time wake**.

[**🚀 Download OpenFind v1.1.8 (macOS ARM64)**](https://github.com/GravityPoet/OpenFind/releases/tag/v1.1.8) ·
[v1.1.8 Release Notes](https://github.com/GravityPoet/OpenFind/releases/tag/v1.1.8)

![OpenFind first-run guide showing five capabilities and their shortcuts](docs/assets/openfind-welcome-en.png)

| Minimum-window search | Unified interface size |
| :---: | :---: |
| ![OpenFind search at its minimum window size](docs/assets/openfind-search-en.png) | ![OpenFind compact, default, and large interface-size settings](docs/assets/openfind-interface-size-en.png) |

---

## 🎯 Core Value Proposition

This isn't just a simple replacement or bloated utility bundle. OpenFind unifies 5 creative tools into a single micro-native process, so five always-on utilities stop each holding their own resident memory. Measured, not promised — one process at ~274 MB after 21 hours of uptime with live search indexes:

![OpenFind in Activity Monitor: a single process at 274 MB after 21 hours of uptime](docs/assets/openfind-memory-actual.png)

---

## 🔥 The Why: Why You Need OpenFind

### The Bloated Utility Nightmare
To get a decent workflow on macOS, developers usually end up installing:
1. **Spotlight Alternatives / Search tools**: Heavy, slow indexing that burns CPU cycles.
2. **Clipboard Managers**: Unencrypted clipboard history tools that accidentally leak passwords.
3. **Keep-Awake Utilities (Caffeine/Amphetamine)**: Basic menu bar toggles without smart automation or clamshell support.
4. **Drive Keep-Alive Utilities**: Separate scripts to stop external drives from spinning down.
5. **Keyboard Cleaner Tools**: Single-function utility apps just to wipe off keycaps.

### The OpenFind Solution
OpenFind combines all 5 essential power-tools into a single, unified, privacy-first native macOS application that consumes minimal system RAM and CPU.

---

## 🆚 Before vs. After

| Scenario / Feature | 5 Separate Apps (Spotlight + Paste + Amphetamine + etc.) | OpenFind Way 🚀 |
| :--- | :--- | :--- |
| **System Resource Impact** | 🥵 5 background processes, each holding its own resident memory and battery drain. | 🍃 **One lightweight native engine** with `mmap` binary index — ~274 MB measured after 21 h uptime. |
| **File & Content Search** | ⏱️ 5~10s disk scans; no regex, no deep search in ZIPs. | ⚡ **Instant millisecond search** across code, PDFs, Office & inside ZIPs without extracting. |
| **Clipboard History** | 🔓 Plaintext storage, security risk for API keys. | 🔐 **Encrypted SQLite storage**, Vision OCR text recognition, Paste Stack & auto-privacy masking. |
| **Sleep Prevention** | ☕ Manual toggles; breaks when you close the MacBook lid. | ☕ **Smart Keep-Awake**, Clamshell (Lid-Closed) Mode, and condition-based automation (App/Download). |
| **External Drive Health** | 🛑 Hard drives sleep, disconnect, or freeze Finder. | 💾 **External Disk Assistant**: Shows per-folder status with one-time wake; optional advanced continuous mode may only reduce wake-up waits on some spinning drives. |
| **Keyboard Maintenance** | 🧼 Download another 3rd-party app to lock keyboard. | 🔒 **Instant Keyboard Lock** via shortcut to clean keycaps or block pet accidents. |

---

## ✨ One App, 5 Creative Tools

### 1. ⚡ Hyper-Fast Local Engine (File & Content Search)
* **Quick Search**: Find apps, files, System Settings, Safari/Chrome bookmarks (including Safari Reading List), authorized contacts, and instant calculations (scientific functions, exponents, percentages, and hex/binary/octal/decimal conversions) in one panel. Chinese, English, and pinyin matching are supported. `⌘1–9` opens the first nine results; load more for the rest. The Search Modes menu exposes each source.
* **Full Search**: File contents, regex, tags, size/date filters, scope selection, an optional right-side Preview Inspector (`⌥⌘P`) with highlighted match excerpts, and all results. Transfer from Quick Search with `in query`, `tags label`, or `⌥↩`.
* **Native File Browser (`⇧⌘B`)**: Finder-style tabbed browser with Icons, List, Columns, and Gallery views, sidebar favorites and volume eject, Quick Look, batch rename, ZIP compress/extract, Open in Terminal, conflict resolution, and undo/redo — jump straight from search results via **Manage in File Browser**.
* **Instant `mmap` Indexing**: Loads millions of file paths in microseconds without heap memory overhead.
* **Real-time FSEvents Sync**: Instantly indexes terminal changes (`git pull`, `touch`) as they happen.
* **Deep Space Extraction**: Search inside PDFs, Word/Excel, Apple iWork, and stream inside `.zip` / `.tar.gz` compressed archives without disk extraction.
* **Image & Scan Content Search**: Find Chinese and English text in PNG, JPEG, HEIC, WebP, TIFF and BMP images, and PDF pages without a text layer, with matching-text previews. Use `in keyword` or `content:"keyword"`; macOS performs OCR locally on demand during content searches, with no additional AI model download. This searches recognized words; scene descriptions, semantic similarity and audio/video content search are not included.
* **Regex, Globs & Quick Look**: Complete support for `src/**/*.swift`, `regex:^Report-[0-9]+$`, and instant `Space` key Quick Look preview.

### 2. 📋 Encrypted Clipboard Manager & OCR Tool
* **Encrypted Storage**: AES-GCM encryption. Apple-signed builds keep the key in the macOS Keychain; the self-signed local/customer build uses a user-only (`0600`) key file so updates do not repeatedly prompt for credentials. Clipboard payloads never enter logs.
* **Vision Framework OCR**: Copy any screenshot or image, and OpenFind automatically extracts and lets you search text inside images.
* **Sequential Paste Stack**: Copy 10 items in order, then paste them sequentially with a single shortcut.
* **Snippet Expansion & Auto-Privacy**: Pin frequent snippets and automatically ignore 1Password, Keychain, and sensitive app data.
* **Immediate Two-Column Preview**: Clipboard history opens with the list and selected-item preview side by side; your resized window frame is remembered.
* **Configuration Transfer & Sync**: Settings → Search → Configuration and Sync exports/imports portable preferences and saved text snippets, or syncs through a folder you choose. Clipboard history, keys, permissions, login items, and machine-specific folder/drive targets remain local. Conflicts preserve both copies; import has a recovery action. The JSON contains readable snippets, so choose a private folder.

### 3. ☕ Smart Keep-Awake & Clamshell (Lid-Closed) Mode
* **Sleep Prevention**: Keep your Mac display or system awake for custom durations or indefinitely.
* **Clamshell Mode**: Keep your MacBook running complex scripts or servers even when the lid is closed. Toggling it runs `pmset disablesleep`, so macOS asks for an administrator password.
* **Automated Condition Triggers**: Activate keep-awake automatically on 14 condition types — running apps, active downloads, CPU load, Wi-Fi/VPN network, connected displays, USB/Bluetooth devices, schedules, and more.
* **Low-Battery Guard**: Automatically restores normal sleep rules when battery drops below safety thresholds.
* **Amphetamine-Compatible AppleScript**: OpenFind implements Amphetamine's AppleScript command set, so your existing keep-awake automation scripts keep working (no affiliation with Amphetamine).

### 4. 💾 External Disk Assistant
* **On-Demand Status and Wake**: Shows connection and writability per folder, with a one-time wake per target that never starts a background loop.
* **Advanced Continuous Mode (Optional)**: Rewrites one small bounded marker on a timer only when explicitly enabled; uses extra power and cannot fix disconnects caused by cables, power, docks, drivers, networks, or firmware.

### 5. 🔒 Instant Keyboard Lock
* **One-Click Cleaning**: Instantly lock all keyboard inputs with a customizable hotkey to safely wipe your MacBook keyboard or protect against accidental pet typing.
* **Secure Input Awareness**: Detects macOS secure-input sessions and avoids claiming a lock when the system cannot deliver keyboard events to the app.

---

## ⚡ Quick Start (60 Seconds)

> **Prerequisites**: macOS 14.0+ (Sonoma or later) · Apple silicon Mac · Swift 6.0 / Xcode 16+ (for source build)

### Run CLI Mode
```bash
# 1. Clone & Navigate
git clone https://github.com/GravityPoet/OpenFind.git && cd OpenFind

# 2. Build with macOS 14+ SDK
xcrun --sdk macosx swift build

# 3. Perform an instant search for code containing "OpenFind"
xcrun --sdk macosx swift run OpenFind --search "ext:swift content:OpenFind"
```

### Install with Homebrew

```bash
brew install --cask GravityPoet/tap/openfind
```

### Install the signed GUI release

1. Download `OpenFind.dmg` and `OpenFind.dmg.sha256` (recommended for drag-and-drop
   installation), or `OpenFind.zip` and `OpenFind.zip.sha256`, from the
   [latest GitHub Release](https://github.com/GravityPoet/OpenFind/releases/latest).
2. Put the selected package and checksum file in the same folder and verify it:

```bash
shasum -a 256 -c OpenFind.dmg.sha256
# For the ZIP alternative, use:
# shasum -a 256 -c OpenFind.zip.sha256
```

3. Double-click the DMG and move `OpenFind.app` to **Applications**. If using the
   ZIP, double-click it first, then move `OpenFind.app`. Open it from
   **Finder → Applications**.
4. If macOS blocks that first launch, close the alert and open
   **System Settings → Privacy & Security**. In the **Security** section, click
   **Open Anyway** next to OpenFind, then confirm **Open**.

> **Open Anyway** appears only after one blocked launch attempt and is normally
> needed once. If it is missing, try opening OpenFind once from Applications,
> then return to Privacy & Security.

To build from source instead, clone the repository and run
`bash Scripts/build_customer_app.sh`; maintainers can install atomically with
`bash Scripts/install_local_app.sh`.

---

## ⚙️ Power Commands & Syntax Examples

```text
# --- QUICK SEARCH (add a space after each command) ---
app Safari             # Apps only; settings Bluetooth searches settings
open Report-*.pdf      # Open files; a leading space also selects files
find Report            # Reveal in Finder
in quarterly budget    # Transfer to Full Search contents
bm Swift               # Bookmarks; contacts Alex searches contacts
recent TextEdit        # Choose an app to view its recent documents
~/Documents/*.pdf      # Directory navigation and wildcards
calc (2+3)*4           # Return copies the result; direct arithmetic also works
define launch          # Local dictionary; Return opens Dictionary
web OpenFind           # Choose a search engine, then Return opens the browser
system lock            # Lock Screen; system screensaver / sleep
g pwd                  # Return runs the command in your selected terminal

# --- SEARCH SYNTAX ---
*.pdf briefing          # PDF files containing briefing in name
type:code openfind      # Source code files containing openfind
regex:^Report-[0-9]+$   # Match names using regex
content:"API_SECRET"    # Deep text search in files, PDFs & Zipped sources
in:~/Projects   # Search recursively inside specific directory
tag:Project;Important  # Finder tag filtering
size:>10mb dm:today     # Filter by size and modified (dm:) / created (dc:) date
report AND NOT draft    # Boolean operators: AND / OR / NOT

# --- SHORTCUT CHEAT SHEET ---
⌃⌥F                     # Quick search: apps, files, and folders
⌃ ⌃                    # Optional: double-tap Control (Settings → Search → Trigger)
⌘1…9                   # Open a quick result directly
⌘↩                     # Reveal the selected result in Finder
⌥↩                     # From Quick Search, open Full Search
Tab / →                # Enter a folder or show an app’s recent documents
⇧Tab / ⌘←              # Go back
⌘Y (Quick Search)     # Preview; Space also works after ↑↓ selection
Space (Full Search)    # Native Quick Look preview
```

Use `contacts ` to grant Contacts access on first use. Safari bookmarks and some recent-document lists require Full Disk Access. Recent documents depend on the app publishing its list to macOS; supported file types are never treated as usage history. Lock Screen requires Accessibility access.

The terminal prefix defaults to `g`. Choose any English letter in Settings → Search → Run in Terminal. Empty Quick Search shows a clickable hint for the current prefix; clicking it fills the prefix and positions the cursor after the space. New installations use Terminal.app by default; upgrades preserve the previous selection, including the legacy system-file association; Settings lists installed direct integrations such as Terminal.app, Ghostty, and iTerm2. Choose one once and OpenFind sends commands through that terminal's native scripting interface, without relying on `.command` file associations or helper apps. Use Test Run to confirm execution and first-use Automation permission. Ghostty 1.3+ and iTerm2 3+ are supported. Commands use the selected terminal's normal new-window or new-tab behavior; use `g cd /target/directory && command` to choose a directory explicitly. OpenFind does not save command history; your shell's history settings still apply.

---

## 🏗️ Architecture & Security First

OpenFind is built using **Swift 6 & SwiftUI** with strict privacy guarantees:
* **Local Search**: No telemetry or cloud analytics. Bookmarks, contacts, and recent documents stay local and are excluded from configuration sync. Web searches go to your browser only when activated. Sparkle update checks can be disabled.
* **Unidirectional State Architecture**: Clean separation between `Views -> State -> Engine -> Models`.
* **Process-Isolated Extraction**: Decompression and text extraction for untrusted archives run in isolated helper processes with output and time limits.

---

## 📦 Packaging & Code Signing

The official v1.1.8 customer artifact is a native ARM64 (`arm64`) build
signed by OpenFind's pinned customer certificate. It is not Apple-notarized;
the one-time first-launch override above is expected.

```bash
# Pinned customer release build
bash Scripts/build_customer_app.sh

# Optional Developer ID signed and notarized build for maintainers
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  NOTARIZE=1 \
  NOTARY_PROFILE="openfind-notary" \
  bash Scripts/build_app.sh
```

---

## ⚖️ Licensing & Commercial Terms

OpenFind Community Edition is open source under the **[AGPL-3.0 License](./LICENSE)**.

- **Open Source Free Use**: Any individual or enterprise may use and distribute OpenFind for free in accordance with AGPL-3.0 license terms.
- **Commercial Dual-License**: If you or your organization need closed-source integration, exemption from AGPL-3.0 copyleft obligations, or proprietary redistribution rights, please contact us for a [Commercial License](mailto:gravitypoet&#64;icloud.com). See [COMMERCIAL_LICENSE.md](./COMMERCIAL_LICENSE.md) for details.
- **Contributor Agreement (CLA)**: External contributions are covered by our CLA to maintain dual-licensing clean rights. See [CONTRIBUTING.md](./CONTRIBUTING.md).
- **Trademarks**: See [TRADEMARKS.md](./TRADEMARKS.md).
