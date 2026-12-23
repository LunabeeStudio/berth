# berth

Lease Android emulators to AI agents running in parallel, so they never collide on a device.
Agents keep using Google's tools (`adb`, Gradle, `android`); berth only decides **which** emulator each one gets.

```
agent ─► berth claim / run / release ─► daemon (auto-started, Unix socket)
                                          ├─ FIFO queue of waiting claims
                                          ├─ boots AVDs on demand (-read-only, headless)
                                          └─ resets on release, reclaims abandoned leases, stops idle emulators
```

Native Swift 6 binary for macOS, universal (Apple silicon and Intel), no runtime.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/LunabeeStudio/berth/main/install.sh | bash
berth prepare <AVD>                         # once per AVD: saves the clean snapshot (≈30 s)
berth status                                # starts the daemon, writes the default config
```

The script installs the latest release, SHA-256 checked, with `berth` and `berth-bar` in `~/.local/bin`, and prints the line to add to your PATH when needed. Running it again reinstalls the latest; `berth update` stays the way to update.

To pick the directory:

```bash
curl -fsSL https://raw.githubusercontent.com/LunabeeStudio/berth/main/install.sh | BERTH_INSTALL_DIR=<dir> bash
```

Without the script:

```bash
mkdir -p ~/.local/bin && curl -fsSL https://github.com/LunabeeStudio/berth/releases/latest/download/berth-macos-universal.tar.gz | tar -xz -C ~/.local/bin
```

`~/.local/bin` must be on your PATH. The archive holds `berth` and `berth-bar`.

Optional: `berth daemon install` starts the daemon at login via launchd (otherwise any command starts it). `berth bar install` does the same for `berth-bar`.

### Homebrew (Lunabee members)

```bash
brew tap lunabeestudio/tap
brew install berth                          # or: brew install lunabeestudio/tap/berth
```

The tap is private: `brew` needs your GitHub access to `LunabeeStudio/homebrew-tap`. Pick one channel. Remove `~/.local/bin/berth` and `~/.local/bin/berth-bar` before you switch to Homebrew, so the two installs do not shadow each other.

`brew upgrade berth` updates both binaries. The idle daemon picks the new version up by itself.

### From source

```bash
swift build -c release
cp .build/release/berth .build/release/berth-bar ~/.local/bin/
```

## Use

| Command | |
|---|---|
| `berth run [--avd X] [--label L] -- <cmd…>` | claim, run `cmd` with `ANDROID_SERIAL` set, release |
| `berth run --ios [--simulator "iPhone 17"] -- <cmd…>` | same for an iOS simulator: `SIMULATOR_UDID` is set instead |
| `berth claim [--avd X] [--timeout 600] [--ttl 3600] [--label L] [--json]` | prints the serial (a UDID with `--ios` / `--simulator "<name>"`); queues if none free; exit 2 on timeout |
| `berth release <serial\|lease>` | give it back (emulator is reset) |
| `berth renew <serial\|lease> [--ttl s]` | extend a lease |
| `berth status [--json]` / `berth top` | one-shot table / live TUI (`↑↓` select, `r` release, `x` stop, `q` quit) |
| `berth mirror <serial\|udid>` | open a window on a leased device so a human can act on it (login, 2FA, captcha); returns at once. Needs scrcpy (`brew install scrcpy`) for Android, Xcode 27 (DeviceHub) for iOS; both optional |
| `berth guard` | Claude Code hook: blocks device commands outside a lease (reads the hook payload on stdin) |
| `berth stop-all` | stop every emulator berth started |
| `berth update [--check]` | install the latest GitHub release over `berth` (and the `berth-bar` beside it); `--check` only reports the running and latest versions |
| `berth daemon stop` | stop the daemon (emulators keep running and are adopted on restart); needed after editing the config (except `autoUpdate`) |
| `berth bar install` / `berth bar uninstall` | start `berth-bar` now and at every login via launchd (same agent as the panel's "Launch at login" checkbox; replaces a running `berth-bar` from the same path), or stop it and remove the agent |

Paste [`docs/AGENTS.md`](docs/AGENTS.md) into your agents' `CLAUDE.md` / `AGENTS.md` (Claude Code users: see below).

If Android Studio runs next to your agents, set "Use existing manually managed server" (ADB server lifecycle management) in its settings so it never restarts the shared adb server.

## Claude Code

With `berth` on your PATH (see Install), add the plugin:

```
/plugin marketplace add LunabeeStudio/berth
/plugin install berth@berth
```

- Skill `berth`: the agent rules, loaded when a task needs a device.
- Guard hook: `berth guard` runs before every Bash call and blocks `adb` without a serial, `android` CLI device commands without `--device` (and always `android emulator start`/`stop`/`remove` and `android device hub`), emulator and `simctl` lifecycle commands, `booted`, `xcodebuild` by simulator name, Gradle connected/install tasks without `ANDROID_SERIAL`, `pkill` of emulators, and direct `scrcpy` (use `berth mirror`). It tells Claude which berth command to use instead.

The hook finds `berth` on PATH, then in `~/.local/bin` (the installer default). When only `~/.local/bin` has it, the plugin also adds that directory to the PATH of the session, so the agent can run `berth`. When `berth` is nowhere, the hook allows everything and you get one warning at session start. Disable the plugin in `/plugin` to opt out.

## Menu bar

`berth-bar` is a menu bar item showing what is running: label `<leased>/<running>` (plus `+N` when claims wait), panel with emulators and the queue. It can also launch an emulator for you and mirror a headless one.

```bash
berth-bar &                                 # no Dock icon; Quit is in the panel
```

Installed with `berth` (see Install). From a source checkout: `swift build -c release && .build/release/berth-bar &`.

The header shows one count per platform of the pool, `Android 2/4 running`, with a stepper that changes its limit. The change applies at once, with no daemon restart, and is saved in `config.json` (`maxRunningAndroid`, `maxRunningIOS`). Raising a limit boots a device for a waiting claim. Lowering it stops free devices over the limit, oldest first. A leased device keeps running, and stops when it is released if its platform is still over the limit. Against a daemon older than these limits, the header shows one shared count and no stepper.

The panel has a "Launch at login" checkbox. It writes `~/Library/LaunchAgents/com.berth.bar.plist` (label `com.berth.bar`), which keeps the path of the binary: toggle it off and on after moving `berth-bar`.

`berth bar install` writes the same plist and also starts `berth-bar` now, replacing one already running from the same path (one from another path is left alone). `berth bar uninstall` stops it and removes the plist.

Next to it, an "Auto update" checkbox writes `autoUpdate` in `config.json`. It is disabled (and shown checked) until the daemon has created that file, and while the file cannot be read.

The "Launch emulator" menu lists the Android AVDs of the pool and shows only while the daemon runs. Choosing one takes a free windowed instance of that AVD, else boots a new one with a visible window, leased to you (label `you`). It is a normal claim: it waits in the queue when the pool is full, counts toward the Android limit and `maxInstances`, and no agent is ever given it. The lease never expires and is never reclaimed, even after `berth-bar` quits. `berth stop-all` leaves it running; `berth stop <serial>` stops it. A refused launch shows its reason under the menu. Android only.

The emulator row shows a "Release" button instead of a remaining time. Release returns the emulator to the pool as free, still running with its window: any claim may take it as is, with no reset. When an agent releases it, it is reset by restart and the window comes back. A free windowed emulator is stopped by idle shutdown like any other. Closing its window stops it and berth notices.

Headless Android emulator rows, free or leased, show a Mirror button (`play.display`) that opens a scrcpy window on that emulator. scrcpy is an optional dependency (`brew install scrcpy`): `berth-bar` looks for it on `PATH`, then in `/opt/homebrew/bin` and `/usr/local/bin`, and runs it with the SDK adb. Input works only on a free emulator; a leased one is view only (the window title ends with `(view only)`), and a free mirror switches to view only when an agent claims the emulator. An emulator touched through a mirror goes to the next claim as is, with no reset. A reset or stop closes the window. There is one window per emulator: clicking again brings it to front. Quit closes the mirrors `berth-bar` opened. Without scrcpy the panel shows `scrcpy not found: brew install scrcpy`; a scrcpy that fails shows `mirror <serial> failed, see <log>`, with its output in `~/Library/Logs/berth/mirror-<serial>.log`.

iOS simulator rows, free or leased, also show the Mirror button. It opens the simulator in DeviceHub, which ships with Xcode 27 (no extra install), through the `devices://device/open?id=<udid>` URL. DeviceHub has no view-only mode, so input works on a leased simulator too: it reaches the agent's simulator. There is one DeviceHub window per simulator. `berth-bar` does not close DeviceHub on Quit. Without DeviceHub the panel shows `DeviceHub not found: needs Xcode 27`.

It never starts the daemon: while the daemon is down the panel says so, and it reconnects on its own once the daemon runs.

## How it behaves

- **Boot**: `emulator -avd X -read-only -no-window -snapshot berth-clean -no-snapshot-save` on the next free even port;
  `-read-only` lets one AVD run several times. From the prepared snapshot an emulator is ready in a few seconds;
  without one it cold boots.
- **Reset on release**: restart from the clean snapshot (the emulator refuses `snapshot load` under `-read-only`,
  and a read-only instance drops every write on exit). Takes ~5 s.
- **Stale snapshot**: an emulator or system image update can make the emulator refuse the clean snapshot and cold boot
  instead. berth checks every boot, and rebuilds the snapshot (about a minute) once no one uses the AVD; claims for that
  AVD wait meanwhile. If the rebuild fails, `berth status`, `berth top`, `berth claim` and `berth-bar` show the reason and
  the command to run, `berth prepare <AVD>`. berth does not retry on its own until that command succeeds or the daemon restarts.
- **Queue**: strict FIFO, except a waiter for a busy AVD never blocks a waiter that can use a free one.
  When the limit of a platform is reached, an idle device of another model of that platform is stopped to make room.
- **Abandoned leases**: the owner is the nearest non-shell ancestor of `berth claim` (for Claude Code: the `claude`
  process). The lease is reclaimed when that process exits, when the TTL expires, or when the claiming client
  disconnects before receiving its grant. A waiting claim leaves the queue when its client disconnects.
- Emulators berth did not start are never handed out or touched.
- **iOS simulators**: add `{"simulator": "iPhone 17", "maxInstances": 2}` to the pool (never added automatically).
  At daemon start berth creates the missing `berth-<simulator>-<k>` devices with `xcrun simctl create` and only ever
  boots, erases or shuts down devices named `berth-…`; your own simulators are never touched. Every lease starts from
  `simctl erase` + a headless `simctl boot`, and a release does the same again. The serial is the device UDID:
  `berth run --ios -- sh -c 'xcodebuild -destination "id=$SIMULATOR_UDID" test'`. Simulators share the queue with emulators, but have their own limit, `maxRunningIOS`;
  `berth claim` without `--ios` never returns one, and `berth prepare` is Android-only.

## Config

`~/Library/Application Support/berth/config.json`, created on first run with every AVD in the pool:

```json
{
  "sdkRoot": "/Users/me/Library/Android/sdk",
  "maxRunningAndroid": 4,
  "maxRunningIOS": 4,
  "idleShutdownSeconds": 900,
  "defaultTTLSeconds": 3600,
  "bootTimeoutSeconds": 300,
  "snapshotName": "berth-clean",
  "autoUpdate": true,
  "pool": [
    { "avd": "Pixel_9", "maxInstances": 2 },
    { "simulator": "iPhone 17", "maxInstances": 2 }
  ]
}
```

`maxRunningAndroid` and `maxRunningIOS` are how many emulators and simulators run at once. A missing one takes the value of
`maxRunning`, the older limit shared by both, else 4: a pool with both platforms and only `maxRunning: 4` can run 4 emulators
and 4 simulators. `maxInstances` still limits each pool entry. Change the limits from the `berth-bar` panel, or edit the file and
run `berth daemon stop`: the daemon reads it again at its next start.

## Updates

`berth update` downloads the latest release from GitHub, checks its SHA-256, and replaces `berth` and the `berth-bar` beside it
(the install directory must be writable). With `autoUpdate` true (the default, also when the key is absent) the daemon does the
same about a minute after it starts and then every 24 h, and logs the outcome in `daemon.log`. After the binary changes on disk the
daemon restarts itself in place once no lease, waiting claim or booting emulator is left; emulators and leases are kept.
Untick "Auto update" in the `berth-bar` panel or set `"autoUpdate": false` to opt out; both edit the same key. The daemon reads the key before each check, so changing it needs no restart. Local `dev` builds never update. A running `berth-bar` keeps the old version until you relaunch it.

Under Homebrew, `berth update` and auto update are off: `berth update` exits 1 with `installed by Homebrew, run brew upgrade berth`, the daemon never checks, and the "Auto update" checkbox is greyed out. Run `brew upgrade berth`; the launchd agents (`berth daemon install`, Launch at login) point at Homebrew's version-independent `opt` path, so they survive it.

Logs: `~/Library/Logs/berth/` (`daemon.log`, one file per emulator). `BERTH_HOME` relocates config, state,
socket and logs (keep it short: Unix socket paths are limited to 104 bytes).

## Develop

```bash
swift build && swift test       # broker logic is tested against a fake backend, no emulator needed
```

To try a berth-bar change, `scripts/dev/run-bar.sh` builds `berth-bar` from the checkout and runs it in the foreground, next to the installed one and on the same daemon (`BERTH_HOME` picks another). Ctrl-C quits it and closes its mirrors. Both items look the same in the menu bar. Launch at login and Auto update are shared: toggling them in the dev bar changes the installed one's too (`berth bar install` points the login item back at the installed binary).

At Lunabee, `./dev` runs the same from a dashboard: `./dev test`, `./dev macos` for `run-bar.sh`, `./dev stop`, which leaves the installed berth-bar alone, and `./dev release`. It needs `uv` and access to our private `lb-cli` repository; nothing else here depends on it.

Layout: `BerthCore` (model, wire protocol, client, process helpers), `BerthDaemon` (broker actor, NIO server,
`DeviceBackend`, `AndroidBackend`, `IOSSimulatorBackend` over `simctl`, `DeviceRouter`), `berth` (CLI + TUI). A SwiftUI menu-bar app can reuse `BerthCore`'s client and `watch` stream.

## License

MIT, see [LICENSE](LICENSE).
