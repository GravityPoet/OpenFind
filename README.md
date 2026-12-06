<h2 align="center">🌐 <a href="./README-zh.md">中文用户：点击查看中文版 README</a></h2>

<div align="center">

<img src="Scripts/Assets/OpenFindIcon.png" width="88" alt="OpenFind app icon" />

<h1>OpenFind</h1>

<p><strong>One fast, private Mac app that replaces 5 everyday tools — instantly find files and text inside screenshots, PDFs &amp; ZIPs, keep a private encrypted clipboard history, keep your Mac awake with the lid closed, wake external drives, and lock your keyboard to clean it.</strong></p>

<p>
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest"><img src="https://img.shields.io/github/v/release/GravityPoet/OpenFind?display_name=tag&style=flat-square&color=0071e3" alt="Latest Release" /></a>
  <a href="#quick-start-60-seconds"><img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+ Apple Silicon" /></a>
  <a href="#licensing--commercial-terms"><img src="https://img.shields.io/badge/License-AGPL--3.0%20%2F%20Commercial-blue?style=flat-square" alt="License: AGPL-3.0 or Commercial" /></a>
</p>

<p>
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg"><strong>Download macOS DMG (&lt; 10 MB, Apple Silicon)</strong></a>
  &nbsp;·&nbsp;
  <a href="#licensing--commercial-terms">Commercial License</a>
</p>

</div>

![OpenFind first-run guide showing five native macOS capabilities and shortcuts with 2.79 million files indexed](docs/assets/openfind-welcome-en.png)

| Instant Search Window | Unified Interface & Engine Settings |
| :---: | :---: |
| ![OpenFind compact search window with 2.79 million files ready](docs/assets/openfind-search-en.png) | ![OpenFind settings tabs across Search, Keep Awake, Triggers, Drive Alive, Clipboard History, and Keyboard Cleaning](docs/assets/openfind-interface-size-en.png) |

<p align="center">Want to see the full workflow first? <a href="docs/assets/OpenFind-60s-demo.mp4">Watch the 60-second demo video (MP4)</a> or read the <a href="https://github.com/GravityPoet/OpenFind/releases/latest">latest release notes</a>.</p>

---

## Why OpenFind Exists

Most Mac developers end up running **five separate menu-bar apps** just to get a sane daily workflow: a Spotlight replacement, a clipboard manager, a keep-awake utility, a drive spin-down script, and a keyboard cleaner. Every extra daemon eats resident memory, fragments your shortcuts, adds paid subscriptions, or stores sensitive copied secrets in plaintext.

**OpenFind collapses all five into one native Swift 6 / SwiftUI app under 10 MB — zero Electron, zero cloud dependency, zero telemetry.**

Measured, not promised — one resident process holding **274.3 MB** in Activity Monitor after 21 hours of uptime with live search indexes:

![Activity Monitor measurement showing OpenFind as a single process using 274.3 MB of memory after 21 hours of uptime](docs/assets/openfind-memory-actual.png)

| Dimension | OpenFind (1 Native Swift App) | 5 Separate Utilities (Spotlight + Paste + Amphetamine + Scripts) | Paid Bundles / Cloud Launchers |
| :--- | :--- | :--- | :--- |
| **Memory & Footprint** | **1 native process** (< 10 MB DMG; ~274 MB measured after 21 h uptime with `mmap` index) | 5 resident daemons competing for RAM, menu bar space, and battery | Heavy Electron or cloud-sync runtimes plus multiple subscriptions |
| **Deep File & Archive Search** | **Sub-second `mmap` path search** + content search inside code, PDFs, Office, iWork, `.zip`/`.tar.gz`, and **local Vision OCR** on images & scanned PDFs | Slow scans; usually misses archive interiors, regex, or scanned-PDF OCR | Often split across separate paid search tools or cloud indexing |
| **Clipboard Security** | **AES-GCM encrypted SQLite** (`secure_delete=ON`), local Vision OCR, Paste Stack, auto-ignore 1Password/Keychain | Plaintext caches or unencrypted history databases risk leaking API keys | Cloud-synced clipboard stores sensitive text off-device |
| **Power & Hardware Tools** | **Clamshell keep-awake**, 14 automated triggers, Amphetamine-compatible AppleScript, External Disk Assistant & Keyboard Lock | Requires 3 extra apps or fragile shell scripts | Typically not included |
| **Privacy & Licensing** | **100% local-first**, free under `AGPL-3.0-only`, optional **Commercial Dual-License** | Mixed closed-source privacy models and separate updates | Recurring monthly fees and closed source |

**When NOT to use OpenFind:**
- **You run Intel (`x86_64`) macOS, macOS 13 or earlier, Windows, or Linux** — OpenFind ships strictly for Apple silicon (`arm64`) Macs on macOS 14+.
- **You want cloud AI semantic search, cross-device cloud clipboard sync, or a large third-party plugin store** — OpenFind is intentionally local-first and self-contained.
- **You require an Apple-notarized binary with zero first-launch prompt** — public builds use OpenFind's pinned self-signed certificate (requiring a one-time `Open Anyway` click; maintainers and commercial teams can sign and notarize with their own Developer ID).

---

## Three Killer Capabilities

### 1. Find Any File — Even Text Inside Screenshots, Scanned PDFs &amp; ZIPs — Plus a Built-In File Manager
- **Instant path search at million-file scale**: Memory-mapped (`mmap`) binary index loads millions of paths without heap blowup and stays live via `FSEvents` as `git pull` or terminal scripts change files.
- **No-extract deep content & local OCR**: Search inside source code, PDFs, Word/Excel/PowerPoint, Apple iWork, and stream inside `.zip` / `.tar.gz` archives without writing temp files to disk. On-device macOS Vision OCR finds English and Chinese text in PNG, JPEG, HEIC, WebP, TIFF, BMP images and scanned PDF pages — no AI model downloads and no cloud uploads. *(Searches recognized words only; no semantic/embedding or audio/video search.)*
- **Launcher + Finder-style File Browser (`⇧⌘B`)**: Quick Search (`⌃⌥F` or double-tap `⌃`) launches apps, files, System Settings, Safari/Chrome bookmarks, authorized contacts, scientific/hex/binary calculations, and direct commands in **Terminal.app, Ghostty 1.3+, or iTerm2 3+**. Jump straight from results into the built-in tabbed File Browser with Icons/List/Columns/Gallery views, Quick Look, batch rename, ZIP compress/extract, and undo/redo.

### 2. Private Encrypted Clipboard That Reads Text from Your Screenshots
- **Built for developers who copy secrets**: Every record is encrypted with AES-GCM inside a hardened SQLite store (`PRAGMA secure_delete=ON`, `PRAGMA trusted_schema=OFF`, `0600` file permissions) and clipboard payloads never enter logs. Automatically skips 1Password, Keychain, and sensitive pasteboard types.
- **Turn screenshots into searchable text**: Copy any screenshot or image and Apple Vision extracts its text locally so you can find it later from history.
- **Faster daily pasting, zero cloud lock-in**: Opens with an immediate two-column preview, supports sequential **Paste Stack** and pinned **Snippets**, and exports portable preferences/snippets via JSON or a private sync folder while keeping clipboard history, keys, and permissions strictly on each Mac.

### 3. Keep Your Mac Awake (Even Lid-Closed), Wake External Drives &amp; Lock Your Keyboard
- **Smart Keep-Awake & Lid-Closed Mode**: Run timed, indefinite, while-app-runs, or while-downloading sessions backed by **14 automated trigger conditions** (schedule, idle time, Wi-Fi, DNS, IP, Cisco AnyConnect VPN, mounted volume, running app, CPU usage, displays, Bluetooth, audio output, USB, battery/power), low-battery auto-restore, and **Amphetamine-compatible AppleScript** *(unaffiliated with Amphetamine)*. Clamshell mode toggles `pmset disablesleep` with administrator authorization (or an optional one-time restricted rule that never stores passwords).
- **External Disk Assistant**: Displays per-folder connection and writability status with an on-demand one-time wake that never spins a background loop. *(An optional bounded continuous mode exists for spinning drives, uses extra power, and cannot fix hardware, cable, dock, driver, or firmware disconnects.)*
- **Instant Keyboard Lock (`⌥⌘K`)**: Freeze all keyboard input in one shortcut to wipe keycaps or stop pet accidents, with macOS Secure Input detection so it never reports a false lock.

---

## Quick Start (60 Seconds)

> **Prerequisites**: macOS 14.0+ (Sonoma or later) · Apple silicon (`arm64`) Mac · Xcode 16+ / Swift 6.0 only if building or running CLI from source

### Option A: Install the Signed macOS App (Recommended)

**Install with Homebrew (Apple Silicon):**

```bash
brew install --cask GravityPoet/tap/openfind
```

**Or install manually from the DMG:**

1. Download **`OpenFind.dmg`** directly from the [latest release download](https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg) (and optionally grab `OpenFind.dmg.sha256` from the [release page](https://github.com/GravityPoet/OpenFind/releases/latest) to verify integrity).
2. Verify the download checksum in the same folder:

```bash
shasum -a 256 -c OpenFind.dmg.sha256
```

Expected output:

```text
OpenFind.dmg: OK
```

3. Open `OpenFind.dmg`, drag `OpenFind.app` into **Applications**, and launch it from **Finder → Applications**. Press `⌃⌥F` to open Quick Search or `⌃⌥C` for Clipboard History.

> **First-launch Gatekeeper fix (one time)**: Official customer builds are signed with OpenFind's pinned self-signed certificate (not Apple-notarized). If macOS blocks the first launch, close the alert, open **System Settings → Privacy & Security → Security**, click **Open Anyway** next to OpenFind, and confirm **Open**. *(The button appears only after one blocked launch attempt.)*

### Option B: Run Headless CLI Search from Source

```bash
git clone https://github.com/GravityPoet/OpenFind.git && cd OpenFind
xcrun --sdk macosx swift build
xcrun --sdk macosx swift run OpenFind --search "ext:swift content:OpenFind" Sources/OpenFind/CLI
```

Expected output:

```text
/path/to/OpenFind/Sources/OpenFind/CLI/CLIRunner.swift
    ↳ /// Usage: OpenFind --search <query> [paths...] [options]
— 1 result(s) —
```

---

## Who Needs OpenFind

- **macOS Software Engineers & DevOps**: Jump into any file across multi-million-file trees, search inside `.zip`/`.tar.gz` artifacts and scanned specs without extracting, fire commands directly into Ghostty/iTerm2/Terminal (`g ...`), and keep long builds alive with the lid closed.
- **Security-Conscious Power Users**: Copy tokens, config snippets, and error screenshots all day with AES-GCM encrypted local storage and zero telemetry — replacing five separate menu-bar apps with one Swift binary.
- **Engineering Teams & Software Vendors**: Evaluate a native Swift 6 search, OCR, clipboard, and power-management engine in source form today, with a clean **Commercial Dual-License** path when you need closed-source embedding or proprietary distribution.

---

## Licensing & Commercial Terms

OpenFind uses a dual-licensing model: free and open source under **[`AGPL-3.0-only`](./LICENSE)**, with a separate written **Commercial License** available for organizations that need proprietary rights.

| Capability / Requirement | Community Edition (`AGPL-3.0-only`) | Commercial License (Written Agreement) |
| :--- | :--- | :--- |
| **Individual & Internal Use** | Free under AGPL-3.0 terms | Covered by commercial agreement |
| **Closed-Source Product Embedding** | Must release combined work under AGPL-3.0 | **Permitted** (AGPL copyleft exemption) |
| **Modified Private / Hosted Distribution** | Must provide corresponding source (AGPL §13) | **Permitted** under negotiated terms |
| **OEM, White-Label & Private Extensions** | Not permitted under AGPL-only terms | **Available** by written agreement |
| **IP & Contribution Cleanliness** | All external PRs require accepted CLA | Clean dual-license rights backed by CLA |

**[Request a Commercial License](mailto:gravitypoet&#64;icloud.com?subject=OpenFind%20Commercial%20License%20Inquiry)** (gravitypoet&#64;icloud.com · GitHub: [@GravityPoet](https://github.com/GravityPoet)) · Questions, workflows, or team evaluation? Join **[GitHub Discussions](https://github.com/GravityPoet/OpenFind/discussions)** — full policy in [COMMERCIAL_LICENSE.md](./COMMERCIAL_LICENSE.md).

- *Legal boundaries*: Only a separate written agreement signed by the project owner grants commercial or trademark rights; do not send confidential materials before an NDA or agreement is in place. See [LICENSE](./LICENSE), [CONTRIBUTING.md](./CONTRIBUTING.md), [CONTRIBUTOR_LICENSE_AGREEMENT.md](./CONTRIBUTOR_LICENSE_AGREEMENT.md), and [TRADEMARKS.md](./TRADEMARKS.md).
- *Privacy & platform boundaries*: Zero telemetry or cloud analytics. Bookmarks, contacts, clipboard history, encryption keys, and permissions remain strictly local and are excluded from configuration sync. Web search reaches your browser only when explicitly triggered, and Sparkle update checks can be disabled. Requires macOS 14+ on Apple silicon (`arm64`).

---

## Deep Reference

<details>
<summary><strong>Power Commands, Search Syntax, Terminal Integrations &amp; Shortcuts</strong></summary>

```text
# --- QUICK SEARCH (type command + space) ---
app Safari             # Apps only; settings Bluetooth searches System Settings
open Report-*.pdf      # Open files; a leading space also filters files
find Report            # Reveal in Finder
in quarterly budget    # Jump to Full Search content query
bm Swift               # Safari/Chrome bookmarks; contacts Alex searches contacts
recent TextEdit        # Pick an app to browse its recent documents
~/Documents/*.pdf      # Directory navigation and wildcards
calc (2+3)*4           # Scientific/base calculator (Return copies result)
define launch          # Local dictionary summary (Return opens Dictionary)
web OpenFind           # Pick a search engine; browser opens only on Return
system lock            # Lock Screen (requires Accessibility); screensaver / sleep
g pwd                  # Run command in your selected terminal

# --- FULL SEARCH SYNTAX ---
*.pdf briefing          # PDFs with "briefing" in the filename
type:code openfind      # Source code files matching "openfind"
regex:^Report-[0-9]+$   # Regular-expression filename match
content:"API_SECRET"    # Deep text search across files, PDFs, images & archives
in:~/Projects           # Recursive directory scope
tag:Project;Important   # Finder tag filter
size:>10mb dm:today     # Size + modified (dm:) / created (dc:) date filters
report AND NOT draft    # Boolean operators: AND / OR / NOT

# --- KEYBOARD SHORTCUTS ---
⌃⌥F                     # Quick Search (optional double-tap ⌃ in Settings → Search → Trigger)
⌃⌥C                     # Encrypted Clipboard History
⌃⌥A                     # Keep Awake toggle
⇧⌘B                     # Native Tabbed File Browser
⌥⌘K                     # Instant Keyboard Lock
⌘1…9                    # Open quick result 1–9 directly
⌘↩ / ⌥↩                # Reveal in Finder / Transfer Quick Search to Full Search
⌥⌘P                     # Toggle Full Search Preview Inspector
Tab / →  ·  ⇧Tab / ⌘←   # Enter folder or app recent docs · Go back
⌘Y / Space              # Preview in Quick Search / Native Quick Look in Full Search
```

**Permissions & Terminal Notes**: `contacts ` requests Contacts access on first use; Safari bookmarks and some recent-document lists require Full Disk Access; Lock Screen requires Accessibility access. Terminal commands default to prefix `g` (configurable to any English letter in **Settings → Search → Run in Terminal**) and integrate directly with **Terminal.app**, **Ghostty 1.3+**, and **iTerm2 3+** via native scripting (no `.command` file hacks; OpenFind never stores command history; use `g cd /target/dir && cmd` to target a directory).

</details>

<details>
<summary><strong>CLI Flags, Source Packaging &amp; Developer ID Notarization</strong></summary>

Verified flags from `CLIRunner.swift`:

```text
Usage: OpenFind --search <query> [paths...] [options]
  --content      search file contents (default: file names)
  --both         match file name or contents
  --regex        regular-expression match
  --wildcard     wildcard match (* ?)
  --word         whole-word match
  --fuzzy        fuzzy name match
  --case         case-sensitive
  --hidden       include hidden files (default)
  --no-hidden    exclude hidden files
  --packages     search inside .app / .bundle packages (default)
  --no-packages  exclude package contents
  --deep         include cache/log/system locations
  --refresh      rebuild the index before searching
  --timing       print refresh/search/flush timings to stderr
  -h, --help     show usage and exit
```

Build the customer app bundle from source or sign and notarize with your own Apple Developer ID:

```bash
# Build native arm64 customer app (ZIP + DMG)
bash Scripts/build_customer_app.sh

# Atomic local install for maintainers
bash Scripts/install_local_app.sh

# Optional: Apple Developer ID signed & notarized build
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  NOTARIZE=1 \
  NOTARY_PROFILE="openfind-notary" \
  bash Scripts/build_app.sh
```

</details>

<details>
<summary><strong>Architecture &amp; Security Controls</strong></summary>

- **Unidirectional Swift 6 / SwiftUI architecture**: Clean separation across `Views -> State -> Engine -> Models`, plus a dedicated `OpenFindBrowser` module for the Finder-style file browser.
- **Process-isolated content extraction**: Archive listing/streaming (`bsdtar`, `gzip`, `bzip2`) and structured fallbacks run in bounded helper processes (`LimitedProcess`) with strict byte and timeout caps (`15s` timeout, bounded output).
- **Hardened clipboard key handling**: Apple Developer ID builds store the AES-GCM key in the macOS Keychain; self-signed customer builds use a user-only (`0600`) local key file inside a `0700` directory so app updates do not repeatedly trigger Keychain dialogs.

</details>

---

<p align="center">
  <strong>Ready to replace 5 separate Mac apps with one fast, private tool?</strong><br />
  <a href="https://github.com/GravityPoet/OpenFind/releases/latest/download/OpenFind.dmg"><strong>Download OpenFind for macOS (Apple Silicon .dmg)</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/GravityPoet/OpenFind/discussions">GitHub Discussions</a>
  &nbsp;·&nbsp;
  <a href="mailto:gravitypoet&#64;icloud.com?subject=OpenFind%20Commercial%20License%20Inquiry">Request a Commercial License</a>
</p>
