---
name: berth
description: Use whenever a task needs an Android emulator or iOS simulator - running adb, emulator, Gradle connected or instrumented tests or install tasks, xcrun simctl, xcodebuild test, UI tests, or a screenshot, capture screen or crop element on a device, or a human must act on it (login, sign-in, 2FA, captcha, showing the emulator or simulator window). Explains how to claim and release devices with berth so parallel agents do not collide.
---

## Android emulators (berth)

Emulators are shared with other agents running in parallel. Never use an emulator you did not claim,
never start or kill emulators yourself, and never run `adb` without a target serial.

Preferred — claim, run, release in one command (the emulator is released even if the command fails):

```bash
berth run --label "<ticket key or short task name>" --timeout 110 -- ./gradlew connectedDebugAndroidTest
```

`ANDROID_SERIAL` is set for the command, so `adb` and Gradle target the claimed emulator. The `android` CLI ignores it: see below.

For several steps on the same emulator:

```bash
SERIAL=$(berth claim --label "<ticket key or short task name>" --timeout 110)   # exit 2 = none free yet, retry
./gradlew assembleDebug
adb -s "$SERIAL" install -r app/build/outputs/apk/debug/app-debug.apk
ANDROID_SERIAL="$SERIAL" ./gradlew connectedDebugAndroidTest
berth release "$SERIAL"                                          # always release when done
```

- `--label` names your lease in `berth status` and the menu bar. Working on a ticket: use its key exactly as the board writes it (`RM-57`, not `rm57`). Otherwise a short task name.
- Shell commands time out after ~2 min: keep `--timeout 110` and retry on exit code 2, or run the claim in the background.
- Install with `adb -s "$SERIAL" install -r`, never with Gradle `install…` tasks: ddmlib can restart the shared adb server and drop every agent's emulator.
- A released emulator is wiped back to a clean snapshot; nothing you install survives.
- Leases expire after 1 h (`berth renew "$SERIAL"` to extend) and are reclaimed when your session ends.
- `berth status` shows who holds what and the waiting queue.
- Tell the user: if Android Studio runs next to agents, set ADB server lifecycle management → "Use existing manually managed server" so it never restarts the shared adb server.

### `android` CLI

Google's `android` CLI never reads `ANDROID_SERIAL`. Pass the leased serial on every device command (`run`, `install`, `layout`, `input`, `screen capture`, `profiler`):

```bash
android run --device="$SERIAL" app/build/outputs/apk/debug/app-debug.apk
android layout --device="$SERIAL"
berth run --label "<ticket key or short task name>" --timeout 110 -- sh -c 'android run --device="$ANDROID_SERIAL" app/build/outputs/apk/debug/app-debug.apk'
```

- Never pass an AVD name to `--device`: berth runs several instances of one AVD. Never pick a serial from `adb devices`: it can be another agent's emulator.
- `android install` and `android run` are fine with `--device`.
- Never run `android emulator start`, `stop` or `remove`, nor `android device hub`: the guard blocks them. Use `berth claim`, `berth release` and `berth mirror`.
- Compose previews: use `android preview render`, it needs no device.

## iOS simulators (berth)

Simulators are shared with other agents running in parallel. Never boot, erase or shut down a simulator yourself; use only the one berth leases you.

Preferred:

```bash
berth run --ios --label "<ticket key or short task name>" --timeout 110 -- sh -c 'xcodebuild -scheme App -destination "id=$SIMULATOR_UDID" test'
```

For several steps on the same simulator:

```bash
UDID=$(berth claim --ios --label "<ticket key or short task name>" --timeout 110)   # exit 2 = none free, retry
xcrun simctl install "$UDID" App.app
xcrun simctl launch "$UDID" com.example.app
berth release "$UDID"                                                # always release
```

- A released simulator is erased; nothing you install survives.
- `berth claim` without `--ios` still returns an Android emulator.

## Screenshots (berth)

Screenshot the device you claimed, sized for an agent: scaled to 1568 px on the long edge, saved under `$TMPDIR/berth/screenshots/`. The command prints only the file path; read it.

```bash
berth screenshot "$SERIAL"                                       # use the UDID for a simulator
berth screenshot "$SERIAL" --rect 0,300,1080,600                 # x,y,w,h in device pixels, the ones `adb shell input tap` uses
berth screenshot "$SERIAL" --id login --padding 24               # Android: crop to a resource-id (com.app:id/login or login), plus 24 px
```

- `--max-size 0` keeps device resolution; `--jpeg --quality 60` writes a smaller JPEG.
- `-o <dir>/` or `-o <file>` chooses where it goes: use your scratchpad when reading outside the project asks for permission.
- `--json` prints path, sizes, scale and the cropped rect instead of only the path.
- `--id` is Android only and matches `resource-id` exactly; Compose test tags need `testTagsAsResourceId = true`.
- A rect past the screen is clamped; one fully outside it fails.
- The device must be leased to you: `berth claim` first.

## When a human must act on the device

Login, sign-in, 2FA, captcha, or anything you cannot automate: ask the user to do it on the device.

```bash
SERIAL=$(berth claim --label "<ticket key or short task name>" --timeout 110)   # not `berth run`: it releases the device when its command ends
berth mirror "$SERIAL"                                           # opens a window on the user's screen; use the UDID for a simulator
```

- Tell the user exactly what to do in that window, then wait for their reply in chat before you continue.
- Do not release the device meanwhile; `berth renew "$SERIAL"` if the wait is long.
- Works for Android (needs scrcpy) and iOS (needs Xcode 27).
- Never run `scrcpy` yourself: the guard blocks it.
