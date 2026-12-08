---
issue: BERTH-27
phase:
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

## Review

## Verification

## Feedback
