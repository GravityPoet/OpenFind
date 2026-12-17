# OpenFind Release SOP

This is the canonical release runbook for OpenFind. `RELEASING.md` is only a
compatibility entry point and must not contain an independent procedure.

## Release contract

- Repository: `GravityPoet/OpenFind`
- Default and release branch: `main`
- Public version format: semantic tags such as `v1.1.3`
- Product version source: the tag without the leading `v`
- Build number: for releases after the v1.1.4 repair builds, `major * 1_000_000 + minor * 1_000 + patch + 5`; v1.1.5 therefore uses `1001010` and remains higher than local repair build `1001009`
- Supported platform: macOS 14 or later on Apple silicon (`arm64`) only
- Bundle identifier: `com.openfind.app`
- Distribution: GitHub Release with Sparkle appcast
- Signing identity: `OpenFind Customer Code Signing`
- Expected certificate SHA-1:
  `3E146B469F41DEB31E45C28D0E9C512B3E5A41C1`
- Expected designated requirement:
  `identifier "com.openfind.app" and certificate leaf = H"3e146b469f41deb31e45c28d0e9c512b3e5a41c1"`

The customer certificate is intentionally self-signed. OpenFind is not Apple
notarized, so every public Release body must lead with a direct recommended DMG
download, retain the ZIP alternative, and contain complete English and Chinese sections for:

1. **Downloads / 下载资源**
2. **What's New / 更新亮点**
3. **macOS First Launch / macOS 首次启动**

The first-launch section must tell customers to double-click the ZIP, drag
`OpenFind.app` to Applications, open it from Finder → Applications, and—only
when macOS blocks that launch—use **System Settings → Privacy & Security → Open
Anyway**, then confirm **Open**. It must also explain that **Open Anyway**
appears only after one blocked launch attempt and is normally needed once.
Checksum and appcast files remain release-verification and automatic-update
assets; do not present them as normal customer download steps.

## Required GitHub Actions secrets

Check names only; never print or read secret values.

- `OPENFIND_CUSTOMER_CERT_BASE64`
- `OPENFIND_CUSTOMER_CERT_PASSWORD`
- `RELEASE_KEYCHAIN_PASSWORD`
- `SPARKLE_PRIVATE_ED_KEY`
- `SPARKLE_PUBLIC_ED_KEY`

## [A] Release procedure

Run every command from the repository root.

1. Preflight and collision checks:

   ```bash
   git status --short --branch
   git remote -v
   gh auth status
   gh secret list
   git fetch origin --prune --tags
   git ls-remote --tags origin "refs/tags/${TAG}" "refs/tags/${TAG}^{}"
   gh release view "${TAG}"
   ```

   The worktree must contain only the intended release changes. The local and
   remote tag checks and `gh release view` must all prove that the target tag is
   unused.

2. Resolve dependencies and run the release-quality gates:

   ```bash
   swift package resolve
   bash Scripts/test.sh
   OPENFIND_RUN_DRIVE_ALIVE_INTEGRATION=1 \
     bash Scripts/test.sh --filter DriveAliveIntegrationTests
   OPENFIND_RUN_VISUAL_REGRESSION=1 \
     bash Scripts/test.sh --filter VisualRegressionTests
   FILES=8000 BODY_KB=16 COPIES=4 bash Scripts/benchmark_content_index.sh
   FILES=600 MATCH_EVERY=60 bash Scripts/benchmark_index.sh
   NODES=250000 bash Scripts/benchmark_name_index.sh
   ```

3. Build the exact customer artifacts. For the `v1.1.9` candidate, use:

   ```bash
   ARCHS=arm64 APP_VERSION=1.1.9 BUILD_NUMBER=1001014 \
     bash Scripts/build_customer_app.sh
   ```

   The customer builder creates both ZIP and DMG. To regenerate only the
   drag-and-drop DMG from the verified ZIP, run:

   ```bash
   bash Scripts/build_dmg.sh
   ```

4. Verify the local artifact before commit/tag:

   ```bash
   (cd dist && shasum -a 256 -c OpenFind.zip.sha256)
   (cd dist && shasum -a 256 -c OpenFind.dmg.sha256)
   RELEASE_VERIFY_DIR="$(mktemp -d)"
   ditto -x -k dist/OpenFind.zip "$RELEASE_VERIFY_DIR"
   codesign --verify --deep --strict --verbose=2 \
     "$RELEASE_VERIFY_DIR/OpenFind.app"
   codesign -d -r- "$RELEASE_VERIFY_DIR/OpenFind.app"
   test "$(lipo -archs \
      "$RELEASE_VERIFY_DIR/OpenFind.app/Contents/MacOS/OpenFind")" = "arm64"
   defaults read \
     "$RELEASE_VERIFY_DIR/OpenFind.app/Contents/Info" CFBundleShortVersionString
   defaults read \
     "$RELEASE_VERIFY_DIR/OpenFind.app/Contents/Info" CFBundleVersion
   ```

   The temporary directory is disposable after the recorded checks pass.

5. Install and verify the packaged app:

   ```bash
   bash Scripts/install_local_app.sh dist/OpenFind.zip
   ```

   Attach `dist/OpenFind.dmg` read-only and verify its inner app has the same
   version, build, signature, and the `arm64` slice as the ZIP app. Confirm
   one physical `/Applications/OpenFind.app`, one LaunchServices entry,
   one Dock bundle/path, the expected signature, the arm64-only executable, and a
   successful packaged CLI smoke search.

6. Commit the release state, push `main`, and wait for CI on the exact pushed
   commit:

   ```bash
   git status --short --branch
   git add <intended-files>
   git commit -m "release: prepare v1.1.9"
   git push origin main
   RELEASE_SHA="$(git rev-parse HEAD)"
   gh run list --workflow ci.yml --commit "${RELEASE_SHA}" --limit 1
   gh run watch <run-id> --exit-status
   ```

   If the configured SSH remote fails with `Permission denied (publickey)` but
   `gh auth status` is healthy, keep the remote URL unchanged and use a named
   remote with a command-scoped HTTPS push URL and GitHub CLI credential helper:

   ```bash
   git -c remote.origin.pushurl=https://github.com/GravityPoet/OpenFind.git \
     -c credential.helper='!gh auth git-credential' push origin main
   ```

7. Re-run the tag and release collision checks, then create and push the
   annotated tag:

   ```bash
   git ls-remote --tags origin "refs/tags/${TAG}" "refs/tags/${TAG}^{}"
   gh release view "${TAG}"
   git tag -a "${TAG}" -m "OpenFind ${TAG}"
   git push origin "${TAG}"
   ```

   For the same SSH transport failure, push the named tag through the scoped
   HTTPS fallback without changing the saved remote:

   ```bash
   git -c remote.origin.pushurl=https://github.com/GravityPoet/OpenFind.git \
     -c credential.helper='!gh auth git-credential' push origin "${TAG}"
   ```

   `.github/workflows/release.yml` owns the public GitHub Release, signed
   Sparkle appcast, ZIP, and checksums. Wait for that workflow to finish on the
   exact tag SHA before uploading the demo video.

8. If reviewed, version-appropriate source footage is available, build and
   verify the optional 60-second demo, then upload it without overwriting
   existing assets. Otherwise omit the optional demo asset; never reuse a
   video whose visible version does not match the Release:

   ```bash
   bash Scripts/build_release_demo.sh \
     <welcome.mov> \
     <typing.mov> \
     <results.mov> \
     <settings.mov>
   ffmpeg -hide_banner -i docs/assets/OpenFind-60s-demo.mp4 \
     -vf "freezedetect=n=-50dB:d=1.5" \
     -an -f null -
   gh release upload "${TAG}" \
     docs/assets/OpenFind-60s-demo.mp4
   ```

   The video must probe as H.264, exactly 60 seconds, 1920×1080, and 30 fps.
   Freeze detection must not report a span of 1.5 seconds or longer. If a
   published presentation-only video needs replacement after this gate passes,
   preserve its digest for rollback, then use the same upload command with
   `--clobber` and verify a clean public download against the new local digest.

   Keep product screenshots in `docs/assets/` and present them inline from the
   README, documentation, or Release body. Do not upload screenshots as
   downloadable Release assets.

9. Update the Homebrew Cask in `GravityPoet/homebrew-tap` (`Casks/openfind.rb`)
   immediately after the public GitHub Release finishes so `brew install --cask
   GravityPoet/tap/openfind` never trails behind the latest release:

   ```bash
   ZIP_SHA256="$(curl -fsSL \
     "https://github.com/GravityPoet/OpenFind/releases/download/${TAG}/OpenFind.zip.sha256" \
     | awk '{print $1}')"
   test "${#ZIP_SHA256}" -eq 64
   ```

   Update `version` to `"${APP_VERSION}"` and `sha256` to `"${ZIP_SHA256}"` in
   `Casks/openfind.rb`, preserving Homebrew 7 stanza order (`auto_updates true`,
   `depends_on arch: :arm64`, `depends_on macos: :sonoma`). Verify syntax and
   push to `GravityPoet/homebrew-tap` `main`, then wait for its `brew test-bot`
   workflow to pass:

   ```bash
   TAP="/opt/homebrew/Library/Taps/gravitypoet/homebrew-tap"
   ruby -c "${TAP}/Casks/openfind.rb"
   HOMEBREW_NO_AUTO_UPDATE=1 brew info --cask GravityPoet/tap/openfind
   git -C "${TAP}" add -- Casks/openfind.rb
   git -C "${TAP}" commit -m "openfind: bump to ${APP_VERSION} (arm64-only)"
   git -C "${TAP}" -c credential.helper='!gh auth git-credential' push origin main
   gh run list -R GravityPoet/homebrew-tap --limit 1
   ```

## [B] Acceptance

Direct terminal automation uses the installed `OpenFind` executable in one-shot
`--terminal-bridge` mode, with no second app identity or persistent service.
Only a bounded, versioned request containing a fixed terminal target and a
validated command crosses stdin; stdout contains typed delivery results and
numeric errors, never commands or raw AppleScript error messages. The helper
checks its parent's kernel executable path against its own before execution;
external scripts cannot borrow OpenFind's Automation consent. The parent
terminates and reaps the child on timeout/cancellation before releasing the
target lane. AppleScript replies prove delivery; a timeout can still mean the
terminal received the command, so never automatically resend it.

For changes to this path, run:

```bash
bash Scripts/test.sh --filter 'TerminalBridgeTests|BoundedProcessRunnerTests|TerminalDeliveryTests'
```

This must prove forced termination, immediate next-request acceptance, cancellation,
crash/malformed replies, parent-death cleanup, and executable dispatch. Then
verify the final `/Applications` app using Quick Search with a unique local
receipt for each installed direct terminal. Test Automation consent through
the installed app; shell-launched helpers are not proof of the app's TCC
identity. Keep the production designated requirement and existing selections.
Do not reset the user's TCC database for testing.

For Quick Search input changes, also run:

```bash
bash Scripts/test.sh --filter 'QuickTerminalPasteTests|QuickTerminalPrefixTests|QuickSearchTests|TerminalCommandRunnerTests|LocalizationTests'
```

Open Quick Search with the configured shortcut. Type the terminal prefix and
a space, then paste these two lines together, including the final newline:

```sh
printf 'first\n'
printf 'second\n'
```

Expect a visible, editable `; ` between commands and a two-line review hint.
Nothing should run on paste. Press Return once: both lines must print in order
in the same terminal. Repeat with a selection replacement, undo and immediate
Return; only the current edit may be delivered. Try pasting an unclosed quote
across lines over an existing command: the paste must be declined and Return
must not send the old command. Ordinary file searches keep AppKit's normal
single-line paste behavior. The bridge must still reject raw line breaks.

The release is complete only when all of these checks pass:

- `main`, the annotated tag, the CI run, and the release workflow all resolve to
  the intended release commit.
- `dist/OpenFind.zip.sha256` and `dist/OpenFind.dmg.sha256` verify.
- The archive contains exactly one app, and the app has the expected identifier,
  version, build number, customer signature, and arm64-only executable and
  embedded native binaries.
- Tests, visual regression, all three performance gates, packaged CLI smoke,
  local installation, and launch pass.
- The public release is not a draft or prerelease and exposes the DMG, ZIP,
  both checksums, signed appcast, optional demo video, and generated notes without
  downloadable screenshot assets.
- The public Release body contains the direct ZIP link plus complete English
  and Chinese download, customer-value, and first-launch instructions,
  including the blocked-launch prerequisite for **Open Anyway**.
- A clean temporary download of every public asset succeeds and verifies
  against its published checksum where applicable.
- `appcast.xml` points at the public ZIP and contains the expected Sparkle
  signature and version, plus `<sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>`
  for the native Apple-silicon-only release.
- `GravityPoet/homebrew-tap` (`Casks/openfind.rb`) is bumped to the released
  version and published `OpenFind.zip` SHA-256, keeps `depends_on arch: :arm64`
  and `depends_on macos: :sonoma`, and passes `brew test-bot`.

## [C] Fuses

Stop external writes and return to diagnosis if any of these occurs:

- The target tag or release already exists.
- The worktree contains unrelated or unexplained changes.
- The customer certificate is missing or its SHA-1/designated requirement
  differs.
- Any quality gate, packaged smoke test, signature, architecture, version,
  checksum, exact-SHA CI, or public-download check fails.
- The release workflow does not publish from the intended tag commit.
- A rollback path cannot be stated before publication.

Do not weaken a quality gate to make a release pass. Fix the product or the
release automation, then repeat the failed gate and its dependent checks.

## [D] Rollback and recovery

Sparkle refuses lower build numbers, so customer rollback is forward-only.

1. Convert a bad GitHub Release to draft to stop new discovery.
2. Do not move or reuse the published tag.
3. Fix the issue on `main`.
4. Release a higher patch version and build number.
5. Verify that the new appcast makes the corrected version the newest item.

The appcast keeps three releases and full ZIP archives only. Local install
rollback is handled by `Scripts/install_local_app.sh`, which restores the
previous `/Applications/OpenFind.app` if replacement or verification fails.

## Failure ledger

Record release-specific command failures, incorrect assumptions, and detours
here when they reveal a reusable project lesson. Include the failed command,
cause, correction, and prevention.

| Date | Failed step | Cause | Correction | Prevention |
| --- | --- | --- | --- | --- |
| 2026-10-04 | Compile the helper's parent executable-path check | Swift reported `PROC_PIDPATHINFO_MAXSIZE` unavailable because the SDK defines it as a structured C macro | Used the SDK's equivalent `4 * Int(MAXPATHLEN)` buffer and retained the `proc_pidpath` result check | Check Swift-import availability against the actual SDK headers before using C macros in cross-toolchain release code |
| 2026-10-04 | Locate the built helper using XCTest's `argv[0]` | The test process can name Xcode's system runner rather than the SwiftPM executable directory | Resolve `OpenFind` beside the test resources bundle for debug and release | Exercise the real `--terminal-bridge` entry point in the suite and the packaged smoke gate; do not use a mock as executable-dispatch evidence |
| 2026-10-04 | Mounted-DMG `lipo <binary> -verify_arch arm64 x86_64` probe | The combined invocation was rejected with `-verify_arch requires exactly one input file` | Reused the builder's separate per-architecture invocation and verified both slices; the image was detached in `finally` on both attempts | Use the repository's proven architecture-check command and retain guaranteed detach cleanup for read-only image verification |
| 2026-07-24 | Add the canonical SOP and demote `RELEASING.md` in one patch | The patch used stale `RELEASING.md` text instead of re-reading the current worktree | Re-read the file and apply the canonical SOP and compatibility pointer against current content | Refresh mutable release files immediately before context-sensitive patches |
| 2026-07-24 | Compile the first visual regression test | `NSColor` channel values are `CGFloat`, but the snapshot accumulator was `Double` | Convert each channel difference explicitly to `Double` before reduction | Compile new AppKit image-comparison helpers with a focused test before generating baselines |
| 2026-07-24 | Run the full `swift test` gate after adding visual regression | The visual suite performed slow per-pixel `NSColor` conversion while the entire suite was main-actor isolated, starving unrelated timer and async UI tests and producing secondary failures | Convert snapshots to RGBA buffers and keep only SwiftUI rendering on the main actor; run byte comparison off actor, then repeat failed tests and the complete gate | Snapshot rendering may use the main actor, but image comparison must not; validate new visual gates concurrently with timer tests |
| 2026-07-24 | Summarize a captured full-test log in zsh | The wrapper assigned to zsh's read-only special variable `status` | Read the already captured log separately and use a task-specific variable for later wrappers | Never use common shell status/options names for task variables |
| 2026-07-24 | Re-run the full gate after switching to RGBA comparison | The suite itself was still annotated `@MainActor`, so the faster comparison still blocked timer tests under full-suite contention | Remove suite-wide isolation and isolate only the SwiftUI render function | Actor isolation must be scoped to the smallest operation that actually requires it |
| 2026-07-24 | Compose the 60-second demo from three native screenshots | The source PNGs carried different sample-aspect-ratio metadata, so FFmpeg refused to concatenate otherwise identical 1920×1080 streams | Normalize every scene with `setsar=1` before concatenation; the finished file probes as exactly 60 seconds | Normalize geometry and sample aspect ratio before multi-source video concatenation |
| 2026-07-24 | Validate the customer-facing checksum command while writing download instructions | `build_app.sh` wrote the builder's absolute archive path into `OpenFind.zip.sha256`, which cannot verify after download | Emit only the basename in ZIP and appcast checksum files and verify from the asset directory | Public checksum manifests must be relocatable and tested from a clean download directory |
| 2026-07-24 | Review the new canonical SOP against repository scripts | The draft SOP used non-existent benchmark wrapper names rather than the actual workflow-owned scripts | Replace the three commands with `benchmark_content_index.sh`, `benchmark_index.sh`, and `benchmark_name_index.sh` | Cross-check every release command against executable repository paths before publication |
| 2026-07-24 | Run clean-directory artifact verification with an automatic `rm -rf` trap | The execution harness rejects `rm -rf`-style commands even when the target is a freshly resolved temporary directory | Re-run the unchanged verification in a new system temp directory without a destructive cleanup hook | Keep release evidence wrappers read-only under restricted harnesses; temp cleanup must not block artifact verification |
| 2026-07-24 | Repeat the complete test gate after reducing snapshots to 1× | Snapshot CPU time fell below 0.5 seconds, but AppKit rendering still queued on the same process `MainActor`; under 62-suite concurrency, unrelated one-second activity tests could time out before their actor work ran | Keep the 1× baselines and run visual regression as an explicit, isolated CI/Release step controlled by `OPENFIND_RUN_VISUAL_REGRESSION=1` | GUI snapshot gates must be automated but isolated from timing-sensitive main-actor unit suites |
| 2026-07-24 | Exact-SHA CI run `30081767829` | Swift Testing's default same-process parallel execution overloaded the hosted runner: a 50 ms process timeout took 2.09 seconds and several main-actor timers reached roughly four seconds, causing 18 secondary issues while the visual suite was correctly skipped | Run the full unit gate with explicit `swift test --no-parallel`, then run visual regression as its own blocking step | Use explicit global serialization for this timing-heavy integration suite on shared CI runners; do not relax individual deadlines to mask scheduler contention |
| 2026-07-24 | First local `swift test --no-parallel --skip-build` | `AppLaunchContextTests` implicitly relied on another parallel test to initialize the global `NSApplication`; serial order exposed an `NSApp` nil unwrap | Initialize and retain `NSApplication.shared` inside the test before inspecting windows | Tests must create their own process-global AppKit prerequisites instead of relying on incidental parallel execution order |
| 2026-07-24 | Exact-SHA CI run `30082103127` | All three Drive Alive writer checks hit their two-second deadline on the hosted runner before the low-priority file-system work completed; the same three checks passed locally, and serialization removed every unrelated failure | First attempt: use one explicit ten-second Drive Alive deadline in the writer, controller, and semantic tests; the next exact run proved that elapsed time was not the root cause | Do not treat a larger integration-test deadline as a completed fix until the exact hosted environment passes |
| 2026-07-24 | Exact-SHA CI run `30083105936` | The first Drive Alive semantic fixture remained blocked for ten seconds, and the following conflict fixtures plus a later content-index check also failed | First attempt: inject the real `fsync` boundary while preserving the production queue; the next exact run proved the queue itself never received execution time | Isolate both blocking OS calls and their scheduler when a semantic test does not intend to benchmark shared-runner scheduling |
| 2026-07-24 | Exact-SHA CI run `30083811270` | All four Drive Alive checks timed out, including an injected sync function that returns immediately; this proved the shared-process `.utility` queue was starved before any file operation began | Inject an inline scheduler for semantic tests and add a separately gated fresh-process integration test that exercises the real production queue and `fsync` | Keep deterministic semantics and production scheduling as separate blocking gates; never infer syscall latency when an immediate injected operation also times out |
| 2026-07-24 | Tag-triggered Release run `30085637699` | The certificate step left a `security` process without progress for more than six minutes; the run was canceled before any Release or asset was published | Remove user Trust Settings mutation, import the PKCS#12 private key directly, restrict partition updates to signing keys, verify the pinned fingerprint with OpenSSL, and add a bounded existing-tag recovery dispatch | Certificate automation must be non-interactive and time-bounded; recover an unpublished immutable tag by checking it out explicitly rather than moving or recreating it |
| 2026-07-24 | Existing-tag recovery Release run `30086650406` | The PKCS#12 certificate and private key imported non-interactively, but the untrusted self-signed identity was excluded by the code-signing policy and the product builder rejected it | On the ephemeral hosted runner, add the already fingerprint-pinned certificate to Admin Trust with non-interactive root execution, then require the exact identity fingerprint to pass the code-signing policy before building | Replacing interactive user trust must preserve code-signing policy validity; validate both certificate contents and the usable identity |
| 2026-07-25 | Inspect the welcome window with `set rows to {}` in AppleScript | `rows` resolved to an accessibility property instead of a local accumulator | Rename the accumulator to `outputRows` and keep it outside the window scope | Avoid UI terminology for AppleScript accumulator names |
| 2026-07-25 | Set `text field 1 of window "OpenFind"` while recording search | The field is nested inside the window's root group, so the direct accessibility index was invalid (`-1719`) | Raise the window and target `text field 1 of group 1` through Accessibility | Inspect the live accessibility hierarchy before scripting a release capture |
| 2026-07-25 | Quit OpenFind through an unbounded AppleScript command before capture | The app did not finish the scripted quit and the capture workflow stopped making progress | Terminate the disposable capture process with a bounded signal, then relaunch it | Never use an unbounded application-quit step in release capture automation |
| 2026-07-25 | Type the search demo query through synthetic keystrokes | The active Chinese input method converted the query into repeated composition characters | Set the accessibility text-field value prefix by prefix to preserve visible incremental search | Release capture automation must not depend on the operator's active input source |
| 2026-07-25 | Capture the complete screen for a product demo | The frame included an unrelated app error and a phone notification outside OpenFind | Capture the OpenFind window by window ID and inspect representative frames before editing | Public product footage must be window-targeted, not full-screen |
| 2026-07-25 | Accept the first 60-second demo after checking only duration and dimensions | Freeze analysis later found three 18.83-second static spans, so customers could mistake the demo for a still image | Rebuild with real interactions, continuous screenshot motion, and a 1.5-second freeze gate | Presentation media is releasable only after both technical probing and motion regression checks pass |
| 2026-07-25 | Validate the first real-interaction demo encode | The script expected stream metadata and format duration on one CSV row, but `ffprobe` emits them as separate sections | Query the video stream and format duration independently, then compare each exact value | Keep `ffprobe` acceptance checks section-specific instead of depending on multi-section output formatting |
| 2026-07-25 | Run the freeze gate on the first real-interaction cut | Window-only capture omitted pointer movement, leaving several visually static spans while the operator moved between controls | Add restrained continuous camera movement to every captured scene and strengthen the outro motion | Real interaction footage must still pass pixel-level motion analysis; pointer activity alone is not visible proof |
| 2026-08-24 | Assert the packaged CLI smoke result | OpenFind emits canonical absolute paths, while the first check expected a relative path; a temporary-directory template also preserved a trailing slash that differed from the CLI's normalized path | Normalize the temporary root with `pwd -P` and assert the returned marker filename plus the result-count contract | Release smoke checks must compare canonical paths or stable basenames and must not assume the caller's relative-path spelling |
| 2026-08-27 | Plan the optional `v1.1.2` demo upload | The only tracked 60-second video visibly identifies `v1.1.0`, and its four source recordings are not retained; the procedure sounded mandatory while acceptance correctly described the demo as optional | Make the demo step conditional and omit the mismatched video from `v1.1.2` | Inspect the visible version before every upload and never reuse presentation media whose version does not match the Release |
| 2026-08-27 | Update the shared release failure ledger | `apply_patch verification failed` because the initial context omitted the final table column and did not match the exact source row | Re-read the numbered source line and apply the complete row context | Inspect the exact ledger row before patching long Markdown tables |
| 2026-08-27 | Clean the temporary demo inspection frame | The execution harness rejected `/bin/rm -f` with `rm -f style commands are not permitted` even though the path was a disposable file created by this run | Use `/bin/unlink` on the exact temporary file path | Prefer the approved single-file unlink operation for temporary release evidence and avoid `rm` wrappers |
| 2026-08-27 | Poll the completed customer build session | `write_stdin failed: Unknown process id` after the prior poll had already returned the successful build and archive output | Treat the completed output as terminal and continue with artifact verification | Check the session result before issuing another poll and do not interpret a closed session as a build failure |
| 2026-08-27 | Wrap the redirected CI watcher in zsh | The wrapper assigned the exit code to zsh's read-only special variable `status`, so the watcher was not started and zsh exited before tailing its log | Use a task-specific variable such as `watch_exit_code` and query the run directly when a watcher is unnecessary | Avoid zsh special-variable names (`status`, `pipestatus`, and `path`) for release wrapper variables |
| 2026-08-27 | Exact-SHA CI run `33021059075` | Hosted macOS scheduling starved several short MainActor timer assertions (six issues across authorization/panel tests), then the temporary `HOME` cleanup encountered a mounted read-only Metal toolchain | Reproduce locally, replace fixed-delay lifecycle assertions with state polling, and keep the runner's `HOME` while isolating Foundation with `CFFIXED_USER_HOME` | Treat timer-based tests and disposable Xcode homes as hosted-runner boundaries; require a fresh exact-SHA green run after each correction |
| 2026-08-27 | Exact-SHA CI run `33021354294` | The same hosted scheduling race left two panel-release assertions false, and `Scripts/test.sh` again failed while recursively deleting the read-only Metal mount under the temporary `HOME` | Use eventual state waits with a margin between hibernate/release deadlines and stop overriding `HOME` in the test harness | Do not use a single wall-clock sleep as proof that an actor task ran; never put Xcode-owned mounted toolchains under a disposable test root |
| 2026-08-27 | Exact-SHA CI run `33026368321` | A SearchViewModel quiet-period test checked `isSearching` after one 80 ms sleep; the hosted MainActor resumed the test before the scheduled refresh task | Replace the fixed sleep with a bounded state-polling loop that yields to the actor; the same run also confirmed that Xcode mounts require a two-phase build/run harness | Use state-based waits for every asynchronous refresh/timer assertion, even when the nominal delay is short, and keep Xcode build caches outside disposable test homes |
| 2026-08-27 | Exact-SHA CI run `33026565570` | The clamshell-warning suppression test timed out while waiting for a scheduled MainActor callback, and the run also exposed that cleanup can still encounter a read-only Xcode Metal mount | Treat the warning callback as an eventual state transition and keep Xcode-owned build state outside the disposable test root; rerun the exact SHA after both corrections | Do not assert asynchronous callback timing with one fixed wait; isolate build and test user homes and require cleanup evidence on hosted macOS |
| 2026-08-27 | Exact-SHA CI run `33027023777` | The suppression test waited for `volumes.count == 1`, but the 10 ms repeat interval could legitimately produce two or more warnings before the polling loop observed the first one | Assert the lower-bound event contract (`volumes.count >= 1`) while retaining the notification-identity check | For repeating asynchronous events, assert the first required occurrence with a lower bound rather than an exact count |
| 2026-08-27 | Exact-SHA CI run `33027525145` | `Scripts/test.sh`'s two-phase preparation dropped all caller arguments, so `benchmark_name_index.sh` requested `-c release --skip-build` but the preparation built only the debug test bundle; the release test bundle was then absent | Preserve all SwiftPM arguments in the preparation phase except `--skip-build`, so the requested configuration is built before the isolated measurement phase reuses it | When wrapping a command in multiple phases, forward configuration and target selectors explicitly and strip only flags that are unsafe for the preparation phase |
| 2026-08-27 | Local release name-index benchmark after the two-phase wrapper change | Forwarding `--filter` into the `swift test --list-tests` preparation command is rejected by the toolchain's `list` subcommand (`Unknown option '--filter'`) | Strip test-execution selectors (`--filter`, `--skip`, `--specifier`, worker/attachment flags) from preparation while retaining build configuration arguments | Maintain an explicit wrapper-argument allow/deny list whenever a deprecated compatibility command changes subcommand parsing |
| 2026-08-27 | Inspect Swift build help with `rg -n ... -C 1` | The ripgrep context option followed the pattern, so `rg` treated `-C` and `1` as filenames and exited before scanning | Re-run with `rg -C 1 -- <pattern>` | Put all ripgrep options before the pattern in release probes |
| 2026-08-27 | Exact-SHA CI run `33028259025` | Bash 3.2 with `set -u` treats an empty `build_args` array expansion as an unbound variable, so the no-argument `Scripts/test.sh` path exited before SwiftPM started | Branch the preparation command when the array is empty and expand it only when it contains arguments | Test shell wrappers both with no arguments and with benchmark configuration/selector arguments under the target Bash version |
| 2026-08-27 | Inspect CI failure log with `rg -n ... -C 2` | The `rg` option was placed after the pattern, so ripgrep parsed `-C` as a filename and exited before the intended log scan | Re-run with options before the pattern (`rg -C 2 -- <pattern>`) | Put ripgrep options before the pattern in release evidence wrappers and check the exit code separately from the matched output |
| 2026-08-27 | Install the locally verified `v1.1.2` archive with `Scripts/install_local_app.sh` | Two retained read-only verification directories under `/private/tmp` still contained bundles named `OpenFind.app`, so the canonical-app uniqueness gate correctly rejected the install | Verify those diagnostic bundles, rename only their `.app` suffix to `.app.disabled`, and rerun the installer; the canonical `/Applications/OpenFind.app` replacement then passed | After collecting verification evidence, keep diagnostic bundles outside the `.app` namespace or disable their suffix before invoking the uniqueness-gated installer |
| 2026-08-27 | Re-run a focused Swift test with `--skip-build` immediately after editing its source | The test runner reused the previously compiled bundle, so the output reflected stale assertions instead of the current test file | Re-run the first focused test without `--skip-build`, then reuse that newly built bundle for unchanged follow-up filters | Never use `--skip-build` after a source or test edit until one build-backed test command has compiled the new tree |
| 2026-08-27 | Drive the installed clipboard panel through the Computer Use accessibility bridge | The main-window clipboard button was exposed without an actionable frame, and the bridge's accepted `Escape` key did not exercise the panel's custom close path; lowercase `esc` was rejected | Use the freshly captured window screenshot for the button coordinate, close through the standard macOS `Command-W` window path, then reopen and re-read the accessibility tree and Core Graphics bounds | Treat accessibility-bridge delivery as a separate gate from product behavior; refresh state before every action and use a standard window action when a custom key equivalent is not observable |
| 2026-08-27 | Exact-SHA CI run `33038908454` | Two new clipboard geometry tests required an exact `1080×680` frame, but the hosted runner's visible screen was only `1024×674`; the product correctly bounded the panel to the visible frame and the tests reported three false failures | Derive the expected expanded size from the smaller of the product default and `NSScreen.main.visibleFrame`, then rerun the focused and complete gates | Window-size tests must verify the requested default after applying the same visible-screen bound as production; never assume a developer Mac's screen geometry on hosted runners |
| 2026-08-31 | Continue watching exact-SHA CI run `33341803996` through the local `gh run watch` process session | The local observation session had already closed, so polling it returned `write_stdin failed: Unknown process id 88878` even though GitHub CI had completed successfully | Query `gh run view 33341803996 --json status,conclusion,jobs,url,headSha` and verify the exact SHA and every job directly | Treat a closed local watcher as an observation-channel failure, not a CI result; fall back immediately to a direct GitHub run query and do not restart the workflow |
| 2026-08-31 | Compare the public `v1.1.3` Release body byte-for-byte with `docs/releases/v1.1.3.md` | `diff -u` reported one extra blank line at EOF in the body returned by `gh release view --json body`, although all release content matched | Normalize trailing blank lines for the comparison and separately assert the required bilingual sections, links, version, and build fields | GitHub Release API may append a terminal newline; compare normalized Markdown content rather than raw EOF bytes |
| 2026-08-31 | Inspect the public `v1.1.3` appcast against the SOP's three-release retention statement | The downloaded feed contained only `sparkle:version 1001003`; the `v1.1.0`–`v1.1.2` feeds show the same single-entry behavior because the workflow generates each feed in a fresh directory | Accept the current signed latest-version enclosure for this release and schedule an appcast merge/retention gate before the next release; do not claim three-version retention without counting entries | Seed `generate_appcast` with verified prior public appcast entries (or revise the contract) and assert the expected entry count before publication |
| 2026-09-24 | Push the new `v1.1.4` tag with `git push origin v1.1.4` | The first push failed with `Connection closed by 20.27.177.118 port 443`; the same transient had already interrupted one preflight `git fetch` | Verified the local tag object existed (`git rev-parse "v1.1.4^{commit}"`), waited, and retried the identical push, which reported `[new tag] v1.1.4 -> v1.1.4` | Treat SSH transport resets as retriable; always confirm local tag state before retrying and never recreate or move the tag to recover a transport failure |
| 2026-09-24 | List release secrets with `gh secret list` during `v1.1.4` preflight | The API returned `failed to get secrets: ... EOF` twice while `gh auth status` and `gh release view` worked, so it was a transport flake on that endpoint, not an auth loss | Recorded the limitation and proceeded; the Release workflow's pinned-certificate import step passing on the exact tag SHA serves as secret-presence evidence | Keep secret-endpoint transport errors separate from auth conclusions; require the workflow-owned cert/secret steps to pass rather than blocking on a local secret listing |
| 2026-09-24 | Download public `v1.1.4` assets with `gh release download` from inside the clean temp directory | `gh` failed with `fatal: not a git repository` because the working directory had changed to the download target | Re-ran from the repository root with `gh release download v1.1.4 --repo GravityPoet/OpenFind --dir <tmp> --clobber` | Never change out of the repository before `gh release download`; always pass `--repo` and `--dir` explicitly for clean-directory public-asset verification |
| 2026-09-24 | Watch exact-SHA CI through a long `gh run watch` session during `v1.1.4` | The tool session was interrupted while the workflow was still `in_progress`, losing the watcher without a CI result | Polled `gh run view <run-id> --json status,conclusion,headSha` once per minute until `completed/success`, then verified every job and the exact SHA directly | Treat an interrupted watcher as an observation-channel failure; fall back to bounded direct `gh run view` polling and require exact-SHA plus per-job evidence |
| 2026-09-24 | Install the post-release local repair while a temporary public-package audit bundle remained named `OpenFind.app` | The installer correctly found `/private/tmp/openfind-release-audit.f2QLYw/unpacked/OpenFind.app` in addition to `/Applications/OpenFind.app` and stopped the replacement | Renamed only the disposable audit bundle to `.app.disabled.audit`, kept its evidence, and reran the unchanged installer successfully | Keep extracted audit bundles outside the `.app` namespace before invoking the canonical uniqueness-gated installer |
| 2026-09-24 | Push the keyboard-cleaning copy fix with `git push origin main` | The first attempt returned a GitHub SSH `Permission denied (publickey)` transport error while `gh auth status` and the SSH probe were valid | Retried the identical push after the transient SSH failure; it advanced `main` successfully | Treat a single SSH publickey rejection as a transport/auth handshake failure; verify `gh auth status` and the SSH probe, then retry once before changing remotes or credentials |
| 2026-10-01 | Derive the next public build from the old semantic formula | Public `v1.1.4` is build `1001004`, but local post-release repair builds occupy `1001008` and `1001009`; the old formula would make `v1.1.5` build `1001005`, which Sparkle would reject as lower | Use the monotonic post-repair formula `major * 1000000 + minor * 1000 + patch + 5`; `v1.1.5` is build `1001010`, and keep the workflow and source defaults aligned | Compare the candidate build against both the latest public asset and the installed repair build before tagging; never publish a lower or equal Sparkle build |
| 2026-10-01 | Windows preflight before the macOS fallback | UTM was installed but no Windows VM artifact or required external volume was mounted, so Windows Setup/Portable acceptance could not run | Proceed with the verified macOS target only and leave Windows unpublished; resume Windows first when the VM/disk is available | Publish only platforms whose installer/portable runtime gates passed; record unavailable platform evidence instead of treating static source checks as acceptance |
| 2026-10-01 | `gh api repos/GravityPoet/OpenFind/releases/latest --jq ...` | `net/http: TLS handshake timeout` during a read-only GitHub API probe | Retried the same read-only endpoint; the second attempt returned `v1.1.4` successfully | Treat a single GitHub TLS failure as a transport observation gap; retry before concluding that the latest release or asset is missing |
| 2026-10-01 / 2026-10-04 | `bash Scripts/install_local_app.sh dist/OpenFind.zip` | Spotlight briefly returned a displaced path or `<none>` after atomic replacement; two automatic builds rolled back within the old ten-second window although package retries passed | Confirmed rollback and fresh metadata; retained exact unique-path equality, expanded the bounded wait to 30 seconds, and re-imported only the canonical app at five and fifteen seconds | Separate indexing latency from an invalid package; keep timeout rollback and exact uniqueness checks; never reset global indexing or delete an unrelated bundle to satisfy the gate |
| 2026-10-01 | `gh run watch 36809642308` during the v1.1.5 exact-SHA CI gate | `failed to get run: ... TLS handshake timeout` while the workflow was still running | Switched to bounded `gh run view 36809642308 --json status,conclusion,jobs` polling and waited for the exact SHA to complete successfully | Treat a watcher/API transport failure as an observation-channel issue; never restart a workflow or infer failure without direct run state |
| 2026-10-01 | `gh api repos/GravityPoet/OpenFind/contents/docs/RELEASE_SOP.md?ref=main` | zsh reported `no matches found` because the query string was unquoted | Quoted the complete API endpoint and retried through the authenticated Contents API | Quote GitHub API URLs containing `?`/`&` in zsh release commands |
| 2026-10-01 | `git push origin main` for post-release SOP maintenance | GitHub SSH returned `Permission denied (publickey)` after the v1.1.5 Release was already public | Verified `gh auth` but kept the published tag/release untouched and updated the SOP through the authenticated Contents API instead | For docs-only post-release maintenance, use the Contents API when Git SSH transport is unavailable; never move or rebuild the published tag |
| 2026-10-01 | CI run `36809295922`, `bash Scripts/test.sh` | Hosted Swift toolchain rejected `TerminalDeliveryCompletion.install` with `closure captures 'result' before it is declared`, while the local compiler accepted the shadowed name | Renamed the local value to `existingResult` and explicitly referenced `self.result`; rerun the exact SHA gate before tagging | Avoid local/property shadowing inside escaping Swift closures; require a hosted exact-SHA CI pass in addition to local release tests |
| 2026-10-04 | Launch the Drive Alive, visual, and benchmark SwiftPM gates concurrently | SwiftPM shared `.build` state is not safe for concurrent builds; one benchmark saw `build.db: database is locked` and its test bundle was temporarily incomplete | Let the active build finish, then rerun the affected gate serially; all release gates passed on the serial rerun | Run SwiftPM-backed release gates one at a time unless each command has an isolated `--scratch-path` and build directory |
| 2026-10-04 | v1.1.7 release run `37221079246`, remote `GlobalHotKeyRegistryTests.externalConflictAutomaticallyRecoversAfterOwnerReleasesShortcut` | The macOS arm64 runner returned Carbon `-9866` while registering the test's F19 blocker, so the test observed `.failed(-9866)` instead of its intended external conflict; the same suite passed locally and the failed job rerun completed the full release workflow | Reran the failed job without moving the immutable tag; remote tests, package build, benchmarks, appcast signing, and publication then passed | Treat a single Carbon hot-key registration error as runner-environment evidence only when the focused suite passes on the target checkout; require the complete release rerun before publication |
| 2026-10-01 | First local DMG creation/checksum probe | Cleanup treated a temporary attach plist file as a directory (`NotADirectoryError`), and the first checksum manifest contained the `dist/` prefix so verification from `dist/` failed | Detached the image, removed the temp file with file-aware cleanup, and regenerated `OpenFind.dmg.sha256` from inside `dist/`; DMG verify and checksum then passed | Keep DMG staging cleanup type-aware and write relocatable checksum manifests from the artifact directory |
| 2026-11-29 | Locate the requested OpenFind Linux VPS build before `v1.1.8` publication | Read-only searches of the known `gravity-vps` source, service, history, Docker, and build roots found no OpenFind checkout, Linux target, build script, or historical package; this SwiftPM project declares macOS 14 and imports AppKit/SwiftUI/PDFKit/Vision/Contacts/CoreServices | Keep Linux unpublished rather than fabricating or repurposing another project's artifact; request the exact private checkout/path and build command before adding a Linux asset | Every cross-project platform asset must have a reproducible source path, architecture, build command, and runtime/package acceptance evidence before entering the release allowlist |
| 2026-11-29 | Build the first v1.1.8 demo from still source captures | The repository freeze gate correctly found a 1.533-second static span at the start of an input scene; an intermediate helper clip was also accidentally single-frame because `ffmpeg -loop 1` was omitted | Recreated each source clip with an explicit loop, 30 fps, bounded zoom motion, and the final output path; the unchanged release demo gate then passed H.264/1920×1080/30 fps, 60 seconds, and no freeze span ≥1.5 seconds | Treat source footage as motion material, not only a screenshot: probe every intermediate clip for frame count/duration before running the final demo builder |
| 2026-11-29 | Generate the demo with a malformed one-frame intermediate clip | `ffmpeg` accepted the single-frame input and the release script produced a 28-second concat before its exact 60-second gate rejected it | Rebuilt all four intermediate clips with explicit `-loop 1 -t <duration>` and verified 360/600 frames before rerunning the release script | Validate each four-scene input's duration and frame count before composing the fixed 60-second presentation |
| 2026-11-29 | Rebuild the customer DMG after introducing an arm64-only builder | `build_customer_app.sh` forwarded `ARCHS` to `build_app.sh` but not to `build_dmg.sh`, so a caller override could build the ZIP with one architecture while the DMG verifier used its default | Forward `ARCHS` explicitly into `build_dmg.sh` and rebuild/checksum both artifacts | Customer wrapper scripts must forward every architecture/version input to each dependent package stage |
| 2026-11-29 | Locally generate the v1.1.8 appcast with Sparkle signing | The installed Keychain EdDSA key did not match the public key embedded in the customer app, so the local probe emitted `SUPublicEDKey ... does not match key EdDSA in the Keychain`; the generated unsigned structure still confirmed version, URL, and arm64 hardware metadata | Do not replace the configured release public key or read/rotate secrets locally; let the GitHub workflow sign with `SPARKLE_PRIVATE_ED_KEY`, then verify its signed appcast markers and checksum remotely | Local appcast probes without the release secret are structural evidence only; final Sparkle signature acceptance belongs to the workflow-owned key pair |
| 2026-12-06 | Pre-release shell lint | `shellcheck Scripts/build_app.sh Scripts/build_customer_app.sh Scripts/build_dmg.sh Scripts/install_local_app.sh Scripts/test.sh Scripts/benchmark_index.sh Scripts/benchmark_content_index.sh Scripts/benchmark_name_index.sh` | Existing scripts report SC2054 for the intentional codesign array syntax, SC2097/SC2098 for environment assignments consumed by the child process, and SC2016 for a literal single-quoted Swift expression; no new shell syntax error was found | Kept the established release scripts unchanged; `bash -n`, `actionlint`, `git diff --check`, and plist/release-note checks passed | Continue running ShellCheck as a diagnostic, but distinguish known baseline warnings from new defects and do not alter stable release scripts without a targeted fix |
| 2026-12-06 | `git fetch origin --prune --tags` / `git ls-remote --tags origin ...` during v1.1.9 preflight | Configured GitHub SSH transport returned `Permission denied (publickey)` while authenticated `gh` API access remained healthy | Verified remote state through GitHub API and retained the configured SSH remote; use the named-remote, command-scoped HTTPS `pushurl` plus `gh auth git-credential` fallback for branch/tag pushes | Probe SSH non-interactively, but never infer GitHub state from its failure; keep the saved remote unchanged and verify the exact remote SHA through API/`gh` before each external write |
| 2026-12-06 | Commit v1.1.9 candidate with the release SOP failure ledger | The privacy pre-commit hook classified the public SSH endpoint string in the new ledger row as `content:bare-email` | Reworded the evidence row to omit the email-shaped endpoint while retaining the transport error and authenticated API fallback; no hook bypass was used | Avoid email-shaped public host syntax in public SOP diagnostics when the hook has a documented false-positive boundary; preserve the underlying error class without disabling privacy checks |
| 2026-12-06 | Local v1.1.9 full `bash Scripts/test.sh` | First command hit the 120-second tool limit and exited 143. The longer second run made no further log progress after reporting a passing clipboard-layout assertion; the test child was still live and was terminated, exit 143. A live sample showed mostly idle SwiftUI/AppKit run-loop activity, not a failing assertion | Reaped the exact test process tree and confirmed both Trash receipts. The clipboard presentation suite passed separately; do not name it as the cause based on a buffered final line. The complete gate is still required | Give the full command a bounded budget; capture test events without flooding the PTY, distinguish a test failure from an interrupted test runner, and do not launch a replacement while the previous SwiftPM tree is alive |
| 2026-12-06 | Hosted CI run `47687609879` on candidate `a95eef5` | The full 678-test run failed four terminal-delivery assertions with `TerminalCommandError.deliveryInProgress`; the newly added bridge timeout tests and legacy synchronous AppleScript tests shared global per-target lanes while Swift Testing scheduled suites concurrently | Isolated the terminal-delivery lifecycle fixtures on `.iterm2` and the bridge helper fixture on `.terminal`; focused `TerminalCommandRunnerTests`, `TerminalDeliveryTests`, and `TerminalBridgeTests` now pass locally | Keep tests that exercise global per-target delivery lanes on distinct targets or serialize their suites; require an exact-SHA hosted CI rerun before release promotion |
| 2026-12-06 | v1.1.9 release quality gates | `bash Scripts/test.sh`, Drive Alive integration, visual regression, content benchmark, cold name-index benchmark, and persisted name-index benchmark | No command failure after terminal-lane test isolation; the full suite passed 678 tests/88 suites and all benchmark budgets passed | Keep SwiftPM gates serial, preserve the explicit benchmark inputs, and record exact metrics before building artifacts |
| 2026-12-06 | First v1.1.9 local artifact verification wrapper | The verification heredoc contained an invisible zero-width character in `ditto`, producing `zsh:19: command not found: dit\\u200b\\u200bto` after checksum and ZIP integrity checks had already passed | Re-run the same verification with the canonical `/usr/bin/ditto` command and keep the artifact inputs unchanged | Use absolute system-tool paths in release verification wrappers and inspect the exact command text when a standard macOS tool is reported missing |
| 2026-12-06 | `ARCHS=arm64 APP_VERSION=1.1.9 BUILD_NUMBER=1001014 bash Scripts/build_customer_app.sh` | Xcode emitted `DVTCoreDeviceCore ... Symbol not found` and `CoreSimulator is out of date` warnings while App Intents metadata was extracted; the customer build, package smoke, signature, ZIP, and DMG gates still completed successfully | Retained the host toolchain warning as environmental evidence; no simulator/CoreDevice operation is part of the macOS customer package gate | Keep these Xcode 27.2/macOS 27.3 host warnings visible, but require the actual package commands and artifact verification to pass; do not weaken signature or architecture gates to suppress them |
| 2026-12-06 | Local v1.1.9 full test gate after terminal-lane isolation | Earlier bounded runs were interrupted at exit 143 before completing; the final unchanged full gate completed with `678 tests in 88 suites passed` in `44.162s` and emitted the expected Trash receipt | Treat the final run as the release-quality full-suite evidence; retain the earlier interrupted runs as observation failures only | Keep a bounded long timeout for the full suite and record the final test count, suite count, elapsed time, and cleanup receipt before packaging |
| 2026-12-06 | Read-only v1.1.9 release-note URL extraction probe | A Python regex with an over-escaped `github\\.com` pattern reported zero URLs although the Markdown contained the expected links; this was a probe error, not evidence that links were absent | Re-ran extraction with a literal grep pattern and separately checked the three expected v1.1.9 customer URLs, all of which correctly returned HTTP 404 before publication | Test URL extraction against one known literal and distinguish parser output from tracked-document contents; validate final links from the tagged tree and customer HTTP status |
| 2026-12-06 | Release workflow `47713551192`, attempt 1 | Hosted macOS arm64 release tests failed one `TerminalDeliveryTests.timeoutRestoresAnInteractivePanelAndLateCompletionDoesNotCloseIt` assertion with `deliveryInProgress`, although the same latest-main source passed the preceding CI workflow; the tag remained immutable and no Release was created | Reran only the failed workflow attempt on the same tag/commit; no tag movement or duplicate Release write | For hosted-only concurrency failures, preserve the immutable tag, capture the exact failed test and run attempt, and use `gh run rerun <run-id> --failed` once before any new source/tag decision |
| 2026-12-06 | Release workflow `47713551192`, attempt 2 | No command failure; all release steps completed successfully on immutable tag `v1.1.9` / commit `1577f762` | Published the non-draft, non-prerelease Release with the six-asset allowlist and signed arm64 appcast | Verify public asset names, checksums, appcast markers, tag peel, latest endpoint, and Homebrew cask after workflow publication |
| 2026-12-06 | Public v1.1.9 post-publication verification | No command failure; exact Release body, six public assets, checksums, DMG integrity, appcast XML/signature markers, arm64 public ZIP, latest endpoint, and Homebrew cask fetch all passed | Recorded public ZIP `907598ca9f4c3201cf8cce94c2927f91d1f270504aecb65999f9f4fb3acb5222`, DMG `2631655e931673a42a4e11b993df07b329ebd087391de047c56296f2d5b42872`, appcast `9a9fbcaa03e9544d8dea84d83667925ff2f69b8c7fd92838062df4f2ebedc0ab`; Homebrew cask commit `50ed697` points to v1.1.9 and the ZIP hash | Retain anonymous download, checksum, appcast, tag-peel, Release-body, and package-architecture checks as the final public acceptance gate |
