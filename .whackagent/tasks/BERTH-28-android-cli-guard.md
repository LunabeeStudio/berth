---
issue: BERTH-28
phase: validated
type: feature
wiki: [claude-code, cli, glossary]
note:
created: 2026-12-16
---

## Context / Decisions

Agents use Google's `android` CLI next to berth. It leases nothing, so it can reach another agent's emulator. This task keeps it on the leased device and fixes the places where the two tools interfere.

Measured during the grill with `android` 1.1.16717390 on a leased emulator:

- After `android layout`, the process `com.android.cli.interact.instrumentation` stays on the device. `adb exec-out uiautomator dump /dev/tty` then prints only `Killed`, with exit status 0.
- `am force-stop com.android.cli.interact.instrumentation` takes 0.02 s and fixes the dump. It exits 0 when the package is not installed.
- A force-stop sent 0.6, 1.0, 1.4 and 1.8 s after the start of an `android layout` did not break it: the layout succeeded each time.
- `android install` and `android run` with `--device` kept the same adb server process.
- `--device=<serial>` and `--device <serial>` both work.

**Screenshot**

- `berth screenshot --id` force-stops `com.android.cli.interact.instrumentation` before every dump. A retry after a killed dump was rejected: it adds a branch, depends on the text `Killed`, and costs a failed dump.
- The result of the force-stop is ignored. If adb has a problem, the dump reports it as today.
- The change is in `AndroidUIHierarchySource`. Full and `--rect` screenshots do not dump, so they do not force-stop.

**Guard**

- A new `AndroidCLIRule` handles commands named `android`.
- Always denied, even with `--device`:
  - `emulator start`, `emulator stop` and `emulator remove`. The message points to `berth claim`, `berth release` and `berth stop-all`.
  - `device hub`. The message points to `berth mirror <serial>`.
- Denied without `--device`: `run`, `install`, `layout`, `input`, `screen capture` and `profiler`. The message says that `android` ignores `ANDROID_SERIAL` and shows `--device="$SERIAL"`.
- `ANDROID_SERIAL` never counts as a target in this rule, whether it is set in the command, exported, or in the hook environment.
- `--device` counts anywhere before a `--` separator, as `--device=X` or `--device X`. An empty `--device=` does not count. After `--`, arguments belong to the build system.
- Global options placed before the command (`--sdk=X`, `--sdk X`, `-v`) are skipped.
- `-h` and `--help` before `--` are always allowed.
- `profiler session list` is allowed: it has no `--device` option.
- `emulator create` is allowed: it adds an AVD on disk and touches no running emulator. The guard does not block `avdmanager` either.
- Everything else is allowed, including `emulator list`, `screen resolve`, `preview`, `device remote`, `sdk`, `docs` and `studio`.
- The value of `--device` is not checked, like `adb -s` today. The skill text covers AVD names.
- `berth run -- android …` without `--device` stays allowed, because the guard does not inspect `berth` commands. The leased device is online at that moment, so `android` either uses it or stops with `Multiple devices are currently online`.

**Layout of the guard rules**

- `Sources/berth/Guard/Rules/` has 9 files, so it is split by platform, as in `BerthCore`:
  - `Rules/Android/`: `AdbRule`, `EmulatorRule`, `GradleRule`, `ScrcpyRule` and the new `AndroidCLIRule`.
  - `Rules/IOS/`: `SimctlRule` and `XcodebuildRule`.
  - `Rules/`: `DeviceCommandRule` and `ProcessKillRule`.
- The six existing rules only move.

**Skill text**

- The sentence saying that the `android` CLI follows `ANDROID_SERIAL` is removed. `adb` and Gradle stay in it.
- A short part about the `android` CLI is added:
  - Pass `--device="$SERIAL"` on every device command. Never pass an AVD name, because berth runs several instances of one AVD. Never pick a serial from `adb devices`.
  - `android install` and `android run` are fine with `--device`.
  - Inside `berth run`, use `sh -c 'android run --device="$ANDROID_SERIAL" …'`.
  - Use `android preview render` for Compose previews: it needs no device.
- `claude-plugin/skills/berth/SKILL.md` and `docs/AGENTS.md` keep the same body. The guard line of `README.md` names the new rule.

**berth-bar**

- A cloud device is a serial of the form `localhost:<port>`. `PhysicalDevice` gets an `isCloud` property in `Sources/BerthBar/Wifi/`.
- Its row has no Wi-Fi button: neither "Switch to Wi-Fi" nor "Disconnect". The connection belongs to `android device remote`. Mirror, clipboard and screenshot stay.
- This case was found by reading the code. No cloud device was available to reproduce it.

Glossary: + `Cloud device` | never `remote device`, `streamed device` | code `isCloud` | remote phone reserved with `android device remote`, serial `localhost:<port>`

**Dropped**

- No rule or text about `android layout` and `android input` during instrumented tests. A Compose test class passed with the layout server running, and with a layout run during the tests. UiAutomator tests were not tried.
- Replacing scrcpy with Android Device Hub is not part of this ticket.

## Acceptance criteria

- [ ] On a leased emulator, `berth screenshot <serial> --id <id>` run right after `android layout --device=<serial>` prints an image path and exits 0.
- [ ] After that screenshot, `android layout --device=<serial>` still returns the layout.
- [ ] `berth screenshot --id` still works on a device where the `android` CLI was never used.
- [ ] `berth guard` denies `android emulator start Pixel_9`, `android emulator stop`, `android emulator remove Pixel_9` and `android device hub --device=emulator-5554`. The `device hub` message names `berth mirror`.
- [ ] `berth guard` denies each of these without `--device`: `android run app.apk`, `android install app.apk`, `android layout`, `android input tap text=OK`, `android screen capture -o a.png`, `android profiler heapdump capture`. The message names `--device`.
- [ ] The same six commands are allowed with `--device="$SERIAL"` and with `--device "$SERIAL"`.
- [ ] `android layout` stays denied with `ANDROID_SERIAL` set in front of it, exported earlier on the line, or present in the hook environment.
- [ ] `android --sdk=/sdk layout` is denied, and so is `android run app.apk -- --device=x`.
- [ ] `berth guard` allows `android emulator list`, `android emulator create medium_phone`, `android screen resolve --screenshot a.png --string "#1"`, `android preview render`, `android device remote list`, `android profiler session list`, `android layout --help` and `android docs search x`.
- [ ] The existing guard tests pass unchanged after the rules move to `Rules/Android/` and `Rules/IOS/`.
- [ ] `SKILL.md` and `docs/AGENTS.md` no longer say that `android` follows `ANDROID_SERIAL`. Both describe `--device="$SERIAL"` and `android preview render`, and `PluginSyncTests` passes.
- [ ] In the berth-bar panel render, a device with serial `localhost:44767` shows no "Switch to Wi-Fi" and no "Disconnect" button, and keeps mirror, clipboard and screenshot. USB and Wi-Fi devices keep their buttons.

## Implementation

Coded in session, 4 bricks.

- `Sources/berth/Guard/Rules/Android/AndroidCLIRule.swift` is the new rule, registered in `DeviceCommandGuard.defaultRules`. The six existing rules moved to `Rules/Android/` and `Rules/IOS/` without edits.
- `AndroidUIHierarchySource.xml()` force-stops the layout server first, with a 5 s timeout, and ignores the result.
- `PhysicalDevice.isCloud` sits next to `isWifi`. `WifiEligibility.showsSwitchToWifiButton` excludes cloud devices. "Disconnect" was already hidden, because `isWifi` is false for `localhost`.
- The `android` CLI part is a section of the Android chapter in `SKILL.md` and `docs/AGENTS.md`. The guard line of `README.md` names the new rule.
- Tests: `AndroidCLIRuleTests` is new. The Wi-Fi, dump and panel render tests cover the rest. `StubCommandRunner` now records every call.
- Build: `swift build`, no warning. Tests: `swift test`, 4 bundles pass (112, 192, 131 and 282 tests).

At close, the ticket moved to milestone 0.10.1 and the plugin versions went from 0.11.0 to 0.10.1, on the user's request.

## Review

### validation, round 1

- Build and tests: green, no warning. No project tool is configured.
- Lenses: style, elegance, structure and correctness all ran. No topic is configured.
- 🟡 [structure] `PhysicalDevice+Wifi.swift`: `isCloud` repeated the `host:port` parse of `isIPAddressWithPort`. Fixed: both use `hostBeforePort`.
- After the fix, build and tests are green and the verifier is clean. No finding was withdrawn or disputed.

## Verification

Round 1, on the leased `emulator-5556` (Pixel_10_Pro) with `android` 1.1.16717390:

- With the layout server package uninstalled, `berth screenshot emulator-5556 --id com.android.settings:id/app_bar` exits 0.
- After `android layout --device=emulator-5556`, the server runs. Installed berth 0.10.0 exits 1 with `berth: Killed`. The built berth prints the image path, exits 0, and the server is stopped.
- `android layout --device=emulator-5556` then returns the layout again.
- Every guard criterion was sent as a hook payload to the built `berth guard`: 15 denied with exit 2, 20 allowed with exit 0, no mismatch.
- `live-devices.png` and `live-devices-dark.png` show `localhost:44767` with mirror, clipboard and screenshot, and no Wi-Fi button. USB and Wi-Fi rows keep theirs.
- `DeviceCommandGuardTests` passes unchanged, and so does `PluginSyncTests`.

Validation round, after the `hostBeforePort` fix: `live-devices.png` and `live-devices-dark.png` are byte-identical to round 1.

## Feedback
