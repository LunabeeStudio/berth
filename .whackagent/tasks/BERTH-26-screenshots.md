---
issue: BERTH-26
phase: validated
type: feature
wiki: [cli, claude-code, architecture]
note: Split during grill. The berth-bar camera button and its folder setting moved to BERTH-27, blocked by this ticket.
created: 2026-12-08
---

## Context / Decisions

Ticket: "Make berth able to screenshot the emulator (android + ios) in an agent optimized way". It lists 7 points: whole screen, specific area, UI component ID with padding, coordinates, compression, a Claude skill or command, smart file naming. Each one is settled below.

### Scope

- This ticket adds the shared screenshot core and the `berth screenshot` CLI command for agents.
- The berth-bar button (full screen, pasteboard, screenshot folder in the right-click menu) is BERTH-27, in milestone 0.11.0, blocked by this ticket. It reuses the core built here.

### Command

- `berth screenshot <serial|udid>` is a client command, like `berth mirror`. It reads the snapshot with `autoSpawn: false`, then runs adb or simctl itself. There is no daemon request and no protocol change. It is faster than a daemon request: the image never goes through the socket.
- The slot must be a berth slot in state `leased`. There is no owner check, same as mirror. Errors reuse the mirror wording: `not a berth device`, `is <state>, claim it first`. Errors exit 1.
- Android captures with `adb -s <serial> exec-out screencap -p`, using the SDK adb (`Config.adbPath`). iOS captures with `xcrun simctl io <udid> screenshot`. Each capture is bounded by 15 s.
- The `android` CLI (0.7) was tested on a leased emulator during the grill and is not used:
  - `android screen capture` writes a full-resolution PNG in 2.3 to 3.2 s, mostly JVM startup. It has no resize, crop or JPEG. It did not restart the adb server.
  - `android screen capture -a` draws numbered boxes for `android screen resolve`. That helps tapping, not cropping.
  - `android layout` takes 5.8 s. Most of its nodes have a `center` but no `bounds`, so it cannot crop an element.
  - It is not always installed. adb and `uiautomator dump` are always there and faster.

### Agent optimized output (compression)

- By default the image is scaled down so its long edge is at most 1568 px. That is Claude's own resize threshold, so the agent sees exactly the file. A 1080×2400 Pixel becomes 706×1568, about 1,500 image tokens instead of about 3,500.
- Output stays PNG by default: UI text stays sharp, and token cost depends on pixel size, not on bytes.
- `--max-size <px>` changes the limit. `--max-size 0` keeps device resolution.
- `--jpeg` writes JPEG instead, with `--quality <1-100>` (default 80). `--quality` without `--jpeg` is a usage error.
- Crop, scale and encode use ImageIO and CoreGraphics. No new dependency.
- A capture smaller than the limit is never scaled up.

### Area and coordinates

- "Specific area" and "from coordinates" are one flag: `--rect x,y,w,h`.
- Coordinates are device pixels: the full-resolution capture, the same pixels `adb shell input tap` uses on Android. On iOS they are the pixels of the simctl screenshot.
- The crop runs on the full-resolution capture, then the `--max-size` limit applies.
- A rect that goes past the screen is clamped to it. A rect with nothing left after clamping exits 1.
- A point-with-padding mode was dropped: `--rect` covers it.

### UI component ID (Android only)

- `--id <id>` runs `adb -s <serial> exec-out uiautomator dump /dev/tty` and parses the XML.
- It matches `resource-id` exactly (`com.app:id/login`) or by the part after `:id/` (`login`). No match on `content-desc` or text.
- Several matches: the first one in dump order is used, and stderr says `berth: 3 matches for login, used the first`.
- No match: stderr says `berth: no element login on screen`, exit 1.
- `--padding <px>` (device pixels, default 0) grows the element's box, clamped to the screen. `--padding` without `--id` is a usage error.
- `--rect` and `--id` together are a usage error (exit 64).
- A dump that fails (for example when the UI never goes idle) exits 1 with adb's own line.
- iOS `--id` exits 1 with `berth: --id is Android only`. Prior art surveyed for iOS:
  - simctl: no UI tree.
  - AXe (`cameroncooke/AXe`, MIT, Homebrew): `axe describe-ui` gives identifiers and frames. It fits, but iOS `--id` was left out of this ticket.
  - idb: needs its companion daemon, too heavy.

### File naming and location

- Name: `<who>-<yyyyMMdd-HHmmss>[-<id>|-rect].<png|jpg>`.
- `<who>` is the lease label (ticket key such as `BERTH-26`), else the device name (`Pixel_9-2`, `iPhone_17`). Characters other than letters, digits, `-`, `_` and `.` become `_`.
- A name that already exists gets `-2`, `-3`, and so on.
- Example: `BERTH-26-20261208-081502-login.png`.
- Default folder is `$TMPDIR/berth/screenshots/`, created when missing. It never dirties a repo, and the OS cleans it.
- `-o <path>` overrides it. An existing folder, or a path ending in `/`, receives the generated name. Any other path is the file itself.
- stdout prints only the absolute path, like `claim` prints only the serial.
- `--json` prints one object instead: `path`, `format`, `width`, `height`, `deviceWidth`, `deviceHeight`, `scale` (output px per device px), `rect` (device px, after padding and clamping), `bytes`.

### Skill

- `docs/AGENTS.md` gets a `## Screenshots (berth)` section. It stays byte-identical to `claude-plugin/skills/berth/SKILL.md` (`PluginSyncTests`).
- The section says: run `berth screenshot "$SERIAL"`, then read the printed path. It covers `--rect`, `--id` (Android, Compose test tags need `testTagsAsResourceId = true`), `--max-size 0` for full resolution, and `-o` into the agent's scratchpad when reading outside the project asks for permission.
- The skill description gains the trigger words: screenshot, capture screen, crop element.
- No new skill and no slash command: agents already load the berth skill for device work.

### Architecture

- `Sources/BerthCore/Screenshot/`, shared with berth-bar (BERTH-27):
  - `ScreenCapture`: Android and iOS capture to PNG data, behind a protocol so tests use a fake.
  - `ScreenshotImage`: crop, scale and encode with ImageIO.
  - `ScreenshotName`: file name rules above.
- `Sources/berth/Commands/ScreenshotCommand.swift`.
- `Sources/berth/Screenshot/`: `ScreenshotFlow`, `ScreenshotOutput` (path or JSON), `Element/UIAutomatorDump` (Foundation `XMLParser`, resource-id to bounds).
- The leased-slot check moves out of `MirrorResolver` into a shared `LeasedSlotResolver`, used by mirror and screenshot. Mirror behavior is unchanged.
- Tests mirror the tree: name rules, crop and scale math, encode, dump parsing (sample XML), resolver, option validation, with a fake capture.

### Proof

- Runtime checks claim a real emulator and a real simulator through berth (`berth claim`, `berth claim --ios`), then release them. Never use a device berth did not lease.

## Acceptance criteria

- [ ] `berth screenshot <serial>` on a leased Android emulator prints one absolute path under `$TMPDIR/berth/screenshots/`, and the file is a PNG whose long edge is at most 1568 px.
- [ ] The same command on a leased iOS simulator UDID prints a PNG path with the same size limit.
- [ ] The file name starts with the lease label when the lease has one, else the device name, then `-<yyyyMMdd-HHmmss>`. Two captures in the same second get different names.
- [ ] `--max-size 0` gives a PNG at device resolution (1080×2400 on a Pixel 9 profile).
- [ ] `--jpeg --quality 60` writes a `.jpg` file that is smaller than the PNG of the same screen.
- [ ] `--rect 0,0,540,1200` on a 1080×2400 screen gives a 540×1200 image. A rect past the screen edge is clamped. A rect fully outside the screen exits 1.
- [ ] `--id <resource-id>` on Android gives an image of that element's bounds, grown by `--padding`. A missing id exits 1 with `berth: no element <id> on screen`.
- [ ] `--id` on an iOS simulator exits 1 with `berth: --id is Android only`.
- [ ] `--rect` together with `--id` exits 64.
- [ ] `--json` prints `path`, `format`, `width`, `height`, `deviceWidth`, `deviceHeight`, `scale`, `rect` and `bytes`.
- [ ] A serial that is not a berth slot, or a slot that is not leased, exits 1 with the same message as `berth mirror`.
- [ ] `-o <dir>` writes the generated name into that folder. `-o <file>` writes exactly that file.
- [ ] `docs/AGENTS.md` and `claude-plugin/skills/berth/SKILL.md` carry the `## Screenshots (berth)` section, and `PluginSyncTests` passes.

## Implementation

Autopilot round, 3 bricks, one implementer.

- Brick 1, screenshot core in `Sources/BerthCore/Screenshot/`:
  - `Capture/`: `ScreenCapture`, `AndroidScreenCapture`, `SimulatorScreenCapture`, `ScreenCaptureError`. Each capture is bounded by 15 s.
  - `Image/`: `ScreenshotImage`, `ScreenshotRect`, `ScreenshotFormat`, `ScreenshotResult`, `ScreenshotImageError`.
  - `Naming/ScreenshotName`.
  - `ShellResult` gains `stdoutData` and `firstOutputLine`. `Shell.Run` and `Shell.system` are the injection point for fakes.
- Brick 2, the `berth screenshot` command:
  - `Sources/berth/Device/LeasedSlotResolver` (with `LeasedSlot`, `LeasedSlotError`) is now shared with mirror. Mirror's wording is unchanged.
  - `Sources/berth/Commands/ScreenshotCommand.swift`.
  - `Sources/berth/Screenshot/`: options, flow, destination, output, and `Element/` (uiautomator dump parser and its source).
- Brick 3, docs: `## Screenshots (berth)` in `docs/AGENTS.md` and the berth skill body. The skill description gains the trigger words.
- Tests: Core and CLI suites mirror the tree.
- Build ✅, no new warnings. `swift test` ✅: berthTests 104, BerthCoreTests 128, BerthDaemonTests 192, BerthBarTests 244.
- Notes:
  - A full resource-id tag keeps only the part after `:id/` in the file name.
  - Name collision is checked just before the write, not with an exclusive create. Two writers in the same second can race.
  - The dump runs before the capture, so a missing id never captures.

## Review

### validation (autopilot)

- Lenses: style ✓, elegance ✓, structure ✓, correctness ✓. No focus topics. No validation-stage tools.
- Round 1 found 11 minor findings and no correctness bug. Every acceptance criterion and decision was checked in the code.
  - Fixed: `CommandRunner` and `SystemCommandRunner` moved from BerthBar to BerthCore and are injected into capture and dump. `Shell.Run` is removed.
  - Fixed: the test snapshot helper is built on Core `.mock`. One shared `ScreenshotImage.mockPNG` fixture replaces two copies.
  - Fixed: `Sources/berth/Screenshot/` is split into `Options/`, `Output/` and `Element/`.
  - Fixed: member order, one type per file, a private extension, explicit types, `.init`, and `let` on `ScreenshotRect`.
  - Fixed: `ScreenshotFlow` computes one immutable `Crop` with an exhaustive switch.
  - Withdrawn: "one fake across test targets". Package.swift has no shared test-support target, so each test target keeps its own small fake.
- Round 2 found one new minor finding: two leading blank lines in a test file. It is fixed, and the PM checked the file start.
- Verdict: clean.
- After autofix, build and the 4 test targets are green, with no new warnings. The runtime smoke on a leased emulator is green (default, `--id` with padding and JSON, missing id, rect with JPEG).

## Verification

Runtime check (autopilot, `verify.mode: always`, CLI). Devices were leased through the installed berth 0.9.0 daemon, with label BERTH-26, and the worktree's debug `berth` was run against them. Both were released.

- Android emulator-5554 (Pixel_9, 1080×2424):
  - The default command printed `$TMPDIR/berth/screenshots/BERTH-26-20261208-084800.png`, a PNG of 699×1568.
  - Three captures in the same second got `-2` and `-3`.
  - `--max-size 0` gave 1080×2424. `--jpeg --quality 60` gave a `.jpg` of 132 KB against a 1.6 MB PNG.
  - `--rect 0,0,540,1200` gave 540×1200. A rect past the edge was clamped. A rect fully outside the screen exited 1.
  - `--id date` gave 200×51 at the real bounds. `--padding 20` gave 240×91. A missing id exited 1 with `berth: no element launcher_nope on screen`.
  - `--rect` with `--id` exited 64. `--json` printed all 9 fields. `-o <dir>`, `-o <dir>/` and `-o <file>` wrote where expected.
  - A bogus serial and a slot that is not leased exited 1 with mirror's messages.
  - One PNG was opened and showed the real launcher.
- iOS simulator, iPhone 17 (1206×2622): the default PNG was 721×1568, `--max-size 0` gave 1206×2622, and `--id` exited 1 with `berth: --id is Android only`.
- Not proved on a device: the several-matches notice and a failing dump. Unit tests cover both.

## Feedback
