---
issue: BERTH-25
phase: validated
type: feature
wiki: [broker]
note: Grilled by autopilot, nobody present. Every decision below tagged (autopilot assumption) waits for the user's confirmation.
created: 2026-11-30
---

## Context / Decisions

Ticket (user's words): "Add a restart adb button next to pair device".

When the adb server gets stuck (devices stay offline, pairing hangs, `adb devices` freezes), a human opens a terminal and runs `adb kill-server` then `adb start-server`. This ticket adds that as a button in the berth-bar panel.

Agents are not allowed to do this: `berth guard` denies `adb kill-server` because it cuts every agent's emulator for a moment. The button is a human action. The daemon already watches the adb server pid (BERTH-2): after the restart it shows the notice `adb unstable: server restarted <n> s ago; devices reconnect on their own, keep your lease`, so agents keep their leases.

### Button (autopilot assumption)

- Label "Restart adb", in the panel's action row, right after "Pair device…".
- Shown wherever "Pair device…" is shown: the panel with a live daemon.
- One click runs, with no confirmation dialog. The user asked for a button, and devices reconnect on their own. The daemon's notice is the visible result.
- While it runs, the button is disabled and reads "Restarting adb…". A second click cannot start a second restart.
- On failure, the panel caption shows adb's own error line, or "adb restart timed out". On success the caption is cleared: the orange adb notice line from the daemon says what happened.

### What runs (autopilot assumption)

- The SDK adb berth-bar already uses for pairing (`Config.defaultADBPath()`), never the adb on `PATH`.
- `adb kill-server`, then `adb start-server`. Bounded by 15 s for kill-server and 30 s for start-server, as the daemon's own start-server call.
- kill-server with no server running is not an error: the restart goes on to start-server.
- berth-bar runs adb itself, as pairing does. No CLI command and no daemon request: no protocol change.

### Architecture (autopilot assumption)

- New feature folder `Sources/BerthBar/Adb/`:
  - `AdbServer` protocol (`kill() async throws`, `start() async throws`) and its SDK implementation `SdkAdbServer`. Error parsing reuses `AdbOutput`.
  - `AdbRestartAction` (`@Observable`, `@MainActor`, `isRestarting` and `caption`, like `WifiDeviceActions`).
- `PanelActions` gets the button. `StatusPanel` shows the action's caption next to the other captions.
- Tests in `Tests/BerthBarTests/Adb/` with a fake `AdbServer`: order kill then start, kill failure on "no server" goes on, start failure shows the error line, timeout text, a second click while running does nothing. The panel render test shows the button.

### Proof without disturbing the user's adb (autopilot assumption)

- A real `adb kill-server` on this Mac cuts the user's own emulators and agents. Every runtime check runs against a private adb server: `ANDROID_ADB_SERVER_PORT=<free port>` set on the process, which adb honors for both commands.
- Clicking the button needs real input, so a human checks the click (CLAUDE.md, Desktop proofs).

### Out of scope

- Wi-Fi devices joined with `adb connect` on port 5555 do not come back by themselves after a restart. The row's Wi-Fi button reconnects them.
- A `berth` CLI command for the restart.

## Acceptance criteria

- [ ] The berth-bar panel shows a "Restart adb" button right after "Pair device…".
- [ ] Clicking it runs `adb kill-server` then `adb start-server` with the SDK adb, and the adb server comes back with a new pid.
- [ ] While the restart runs, the button reads "Restarting adb…" and is disabled.
- [ ] When no adb server is running, the click still starts one, with no error caption.
- [ ] When start-server fails, the panel caption shows adb's error line; when it times out, the caption reads "adb restart timed out".
- [ ] After a restart, the daemon's orange notice "adb unstable: server restarted …" appears in the panel.

## Implementation

- `Sources/BerthBar/Adb/`: `AdbServer` protocol, `SdkAdbServer` (kill-server 15 s, start-server 30 s, SDK adb), `AdbServerError` (`timedOut` = "adb restart timed out", `failed(line:)`), `AdbRestartAction` (`isRestarting`, `caption`, a second click while running starts nothing).
- `kill-server` with no server running exits 0 and prints `cannot connect to daemon at tcp:<port>: Connection refused`: `AdbOutput.reportsNoServer` treats it as not an error.
- `AdbOutput` moved from `Wifi/` to `Adb/` (Wifi, Clipboard and Adb use it). New `AdbOutput.failureLine(_:)` replaces the same guard copied in `SdkWifiAdb`, `ScrcpyDeviceClipboard` and `SdkAdbServer`.
- `PanelActions` button after "Pair device…", `StatusPanel` caption line, `adbRestart` wired through `StatusItemController` and `BerthBarDelegate`.
- Tests: `AdbRestartActionTests` (fake server), `AdbOutputTests`, 3 new render tests, `RealAdbServerTests` (skips unless `ANDROID_ADB_SERVER_PORT` is set and is not 5037).

## Review

### Round validation (autopilot)

Lenses: style ✓ · elegance ✓ · structure ✓ · correctness ✓.

Round 1: 3 minor findings, all fixed by autofix.
- structure: the adb error guard was copied in `SdkAdbServer` and `SdkWifiAdb` (a third copy in `ScrcpyDeviceClipboard` found while fixing): fixed, one `AdbOutput.failureLine`.
- structure: `reportsNoServer` lived in `Wifi/AdbOutput`: fixed, `AdbOutput` and its tests moved to `Adb/`.
- style: static `listenerPid` after the instance test: fixed.

Round 2: clean.

## Verification

- ✅ Build, `swift test` (244 tests) green after autofix.
- ✅ Real adb on a private server (`ANDROID_ADB_SERVER_PORT=5099`, re-run after autofix): `kill()` with no server does not throw; `restart()` with no server starts one (pid appears, no caption); a second `restart()` gives a different pid; 0 listeners left. Port 5037 never touched.
- ✅ Render tests: button after "Pair device…" (light, dark), "Restarting adb…" disabled state, caption "adb restart timed out".
- Not run by the agent (needs real input, CLAUDE.md Desktop proofs): the click in the popover, the new adb pid after it, the orange adb notice after a real restart. A human checks these.

## Feedback
