---
issue: BERTH-27
phase: validated
type: feature
wiki: [architecture]
note: Split from BERTH-26 during its grill. Builds on the BerthCore/Screenshot core from BERTH-26, which must land first.
created: 2026-12-08
---

## Context / Decisions

Source: split from BERTH-26 ("Make berth able to screenshot the emulator (android + ios) in an agent optimized way"). The user asked for a full-screen capture from berth-bar too, for emulators and physical devices. BERTH-26 builds the shared core (`BerthCore/Screenshot`: `ScreenCapture`, `ScreenshotImage`, `ScreenshotName`) and the CLI. This ticket adds the berth-bar side on top of it.

### Button

- A camera button column comes after the Clipboard column. The panel grows from 680 to 710 pt.
- The button shows on:
  - Android slots `free` or `leased`, windowed slots included;
  - Android device rows in state `device`: phones, Wi-Fi devices and unmanaged emulators;
  - iOS simulator slots `free` or `leased`.
- USB iPhones get no button: capture needs the developer disk image and a third-party tool.
- Leased slots get the button too. A screenshot only reads the screen and never disturbs the agent holding it.
- An open scrcpy or DeviceHub window changes nothing: `screencap` and `simctl io` read the device directly.
- Tooltip: `Screenshot to <folder> and clipboard`, with the home folder shortened to `~` (`Screenshot to ~/Downloads and clipboard`).

### Capture

- One click captures the full screen at device resolution as PNG. No crop, no scaling: the picture is for a human.
- Android uses the SDK adb (`Config.defaultADBPath()`), the same adb berth-bar uses for pairing and clipboard. iOS uses `simctl io <udid> screenshot`.
- The PNG is saved to the screenshot folder, then put on the Mac pasteboard as an image that Slack, Mail and Preview can paste.
- The file name follows `ScreenshotName` from BERTH-26, always with the device name, never the lease label: `Pixel_9-2-20261208-081502.png`. A windowed slot's label is `you`, which says nothing.
- Only one capture per serial runs at a time. A second click while it runs does nothing.
- Captions follow the clipboard pattern:
  - `Capturing <serial>…` while it runs;
  - `Saved <name>.png, copied` on success;
  - adb's or simctl's own error line on failure;
  - `Screenshot folder missing: <path>` when the folder is gone. The image is still copied to the pasteboard.

### Screenshot folder

- The right-click menu gets an item after "Launch at Login": `Screenshot Folder: ~/Downloads…`. The title shows the current folder, home shortened to `~`. The menu is built on each right click, so the title is always current.
- The item opens an `NSOpenPanel` that picks folders only, starting in the current folder. Cancel changes nothing.
- The choice is stored in `config.json` as `screenshotFolder`, through `editRawJSON`, like `setAutoUpdate`. A missing key means `~/Downloads`.

### Architecture

- `Sources/BerthBar/Screenshot/`:
  - `ScreenshotEligibility`: which rows show the button.
  - `ScreenshotActions`: `@Observable`, `@MainActor`, caption and in-flight serials, like `ClipboardActions`.
  - `ScreenshotFolderSetting`: reads and writes `screenshotFolder`, and gives the `~` display form.
- `Sources/BerthBar/Panel/ScreenshotButton.swift`, next to `ClipboardButton`. `PanelColumns` gets the new column.
- `StatusMenu.make` gets the folder item. `StatusItemController` runs the `NSOpenPanel`.
- `MacPasteboard` gains an image write. Tests use the existing fake, so they never touch the real pasteboard.
- `Config` gets `screenshotFolder` and `setScreenshotFolder(_:at:)`.
- Tests in `Tests/BerthBarTests/Screenshot/` with a fake `ScreenCapture`: eligibility per row kind and state, caption on success and failure, missing folder still copies, second click ignored, file name uses the device name. The panel render test shows the camera column.

### Proof

- Panel content is proven by the render tests (`BERTH_PANEL_PNG_DIR`), not on screen (CLAUDE.md, Desktop proofs).
- A human checks the click on the button and the folder panel: both need real input, and `NSOpenPanel` takes focus.

## Acceptance criteria

- [ ] The panel shows a camera button after the Clipboard button on Android slots `free` or `leased` (windowed too), Android device rows in state `device`, and iOS simulator slots `free` or `leased`.
- [ ] USB iPhone rows show no camera button.
- [ ] The tooltip reads `Screenshot to ~/Downloads and clipboard` when no folder is set.
- [ ] Clicking it saves a PNG at device resolution named `<device name>-<yyyyMMdd-HHmmss>.png` in the screenshot folder, and pasting in Preview (File > New from Clipboard) shows the same picture.
- [ ] While the capture runs, the caption reads `Capturing <serial>…`. On success it reads `Saved <name>.png, copied`.
- [ ] When the capture fails, the caption shows adb's or simctl's error line.
- [ ] When the screenshot folder no longer exists, the caption reads `Screenshot folder missing: <path>`, and the picture is still on the pasteboard.
- [ ] The right-click menu shows `Screenshot Folder: ~/Downloads…` right after "Launch at Login".
- [ ] Choosing another folder in that item's panel writes `screenshotFolder` to `config.json`. The next right click and the tooltip show the new folder, and the next capture lands there.
- [ ] The panel render test shows the camera column, and the panel is 710 pt wide.

## Implementation

Autopilot round, 2 bricks, one implementer. Stacked on BERTH-26, whose branch this one is rebased on.

- Brick 1, logic:
  - `Sources/BerthBar/Screenshot/`:
    - `ScreenshotTarget` holds platform, serial, model and instance, and picks the BerthCore capture.
    - `ScreenshotEligibility`, `ScreenshotActions`, `ScreenshotFolderSetting`, `ScreenshotSaveError`.
  - `Config.screenshotFolder` and `setScreenshotFolder(_:at:)`.
  - `MacPasteboard.replaceContents(withPNG:)`. The system version writes `.png` and `.tiff`.
- Brick 2, UI:
  - `Panel/ScreenshotButton` and the `PanelColumns.screenshot` column on `EmulatorRow` and `DeviceRow`. `IOSDeviceRow` gets a spacer, and the panel is 710 pt wide.
  - The caption shows in the panel.
  - `StatusMenu` has the folder item after "Launch at Login". `StatusItemController` runs the `NSOpenPanel` and refreshes the setting on right click and when the popover opens.
- File name: the device name, never the lease label. A slot uses its model and instance. A device row uses its model, else its serial.
- Decisions made by autopilot:
  - The missing-folder caption shows the path with home shortened to `~` (`Screenshot folder missing: ~/Shots`), like the tooltip and the menu. (autopilot assumption)
  - When the folder exists but the write fails, the caption reads `Cannot save to <path>: <reason>`, and the image is still copied. (autopilot assumption)
  - The `NSOpenPanel` calls `NSApp.activate()` first. berth-bar is an accessory app, so the panel would otherwise open behind other windows.
- Build ✅, no new warnings. `swift test` ✅: BerthBarTests 276, the other targets green.
- Opt-in real-device test: `BERTH_SCREENSHOT_SERIAL=<serial> [BERTH_SCREENSHOT_PLATFORM=ios] swift test --filter RealDeviceScreenshotTests`.

## Review

### validation (autopilot)

- Lenses: style ✓, elegance ✓, structure ✓, correctness ✓. No focus topics. No validation-stage tools.
- Every acceptance criterion and decision was checked in the code. Both autopilot assumptions agree with the spec.
- Round 1 found 2 minor findings:
  - Fixed: with no `config.json`, the folder choice was dropped silently. `ScreenshotFolderSetting.isAvailable` now behaves like `AutoUpdateSetting`. The menu item is disabled when the config cannot be read, and the menu sets `autoenablesItems = false` so the disabled state holds. The other items keep their behavior, as checked.
  - Fixed: the static `folder(for:home:)` now comes before the instance methods.
- Round 2 was clean.
- After autofix, build and the 4 test targets are green (BerthBar 279), with no new warnings. The render tests are green. The capture path is untouched, so the real-device proof still holds.

## Verification

Runtime check (autopilot, `verify.mode: always`). Desktop proof rules were followed: no click, key, focus or AX action, and no screencapture.

- Panel render tests (`BERTH_PANEL_PNG_DIR`, 27 tests):
  - The camera button shows on Android slots that are free, leased or windowed, on the simulator slot, and on the device row in state `device`.
  - It does not show on a booting slot, an offline device or the USB iPhone.
  - The panel is 710 pt wide, in aqua and in dark. The failure caption renders under the buttons.
- Menu (`StatusMenuTests`): the order is `… Launch at Login, Screenshot Folder: ~/Downloads…, - , Quit berth-bar`, and the action is wired.
- Real capture through `ScreenshotActions`, with devices leased through berth and released after:
  - emulator-5556 gave `Saved Proof-1-20261208-090654.png, copied`, 1080×2424, which is the device size from `wm size`.
  - The iPhone 17 simulator gave 1206×2622.
  - The fake pasteboard got bytes identical to the saved file.
- Human only:
  - Clicking the camera button.
  - Pasting in Preview (File > New from Clipboard), which proves the real `NSPasteboard` image write.
  - The `NSOpenPanel` folder choice from the right-click menu.
  - The tooltip text. It is built from the unit-tested `displayPath`, but no render shows it.

## Feedback
