---
issue: BERTH-31
phase: validated
type: feature
wiki: "[[broker]], [[architecture]], [[cli]]"
note:
created: 2026-12-23
---

## Context / Decisions

User request (2026-12-23), verbatim: "Expose the max parallel emulators so we can live edit it" and "split ios and android counter".

Today `maxRunning` in `config.json` is one limit shared by Android emulators and iOS simulators. The daemon reads it only at start. The header of the panel and of `berth status` shows one count for both: `2/5 running · 1 waiting`.

- **One ticket for both lines.** They change the same setting and the same header. (autopilot assumption)
- **Each platform has its own limit.** `config.json` gets `maxRunningAndroid` and `maxRunningIOS`. A simulator never takes the room of an emulator, and the reverse. Eviction to make room stays inside one platform.
- **Old configs keep working.** When a new key is absent, it takes the value of `maxRunning`, and 4 when that is absent too. The old key is never removed from the file. A mixed pool with `maxRunning: 4` can therefore run 4 emulators plus 4 simulators until the user lowers one. Splitting 4 in two would have cut the capacity of each platform instead. (autopilot assumption · product intent)
- **Edited in the `berth-bar` panel.** The header shows one count per platform with a stepper beside it. No CLI command: agents run `berth`, and they must not raise the limit the user chose. A command is easy to add later and hard to remove. (autopilot assumption · product intent)
- **Live means now.** The panel sends a new daemon request. The daemon saves the value in `config.json`, applies it, and publishes the new state, with no restart. A save that fails changes nothing and shows the error. Editing `config.json` by hand still needs a daemon restart, as today. (autopilot assumption)
- **Lowering never interrupts anyone.** Free devices over the limit stop at once, oldest first. A leased device keeps its lease. When it is released while its platform is over the limit, it stops instead of being reset. (autopilot assumption)
- **A prepare still ignores the limit** (BERTH-16 decision). It never causes a free device to stop.
- **Minimum 1**, no maximum. `maxInstances` per pool entry still applies on top. (autopilot assumption)
- **The header lists only the platforms of the pool**: `Android 2/4 · iOS 1/2 running · 1 waiting`. The menu bar label stays `<leased>/<running>`: there is no room for two counts there. (autopilot assumption)
- **Mixed versions keep working.** The snapshot still carries `maxRunning` (now the sum) for an older `berth-bar`. With an older daemon, the new panel shows the old single count and no stepper.
- **Architecture.** `RunningLimits` is a value type in `BerthCore`. The scheduling stays in `Broker`. The panel part is a `Limits/` folder in `BerthBar`, like `Adb/` or `Launch/`.
- Glossary: + Running limit: how many devices of one platform berth runs at once. Never: pool size, max emulators. Code: `RunningLimits`. (autopilot assumption, to confirm before it is written)

## Acceptance criteria

- [x] With Android limit 1 and iOS limit 1, one emulator and one simulator run at the same time. A second Android claim waits even when iOS has room.
- [x] A claim that needs room never stops a free device of the other platform.
- [x] A config with only `maxRunning: 3` gives a limit of 3 to each platform. With neither key, each platform gets 4.
- [x] Raising a limit while a claim waits for room boots a device for that claim, with no daemon restart.
- [x] Lowering a limit stops free devices over it, oldest first. Leased devices keep running, and one released while over the limit stops instead of being reset.
- [x] A changed limit is saved in `config.json`, other keys are kept, and the daemon still uses it after a restart.
- [x] A limit under 1 is refused, and neither the file nor the running limit changes. The same holds when the file cannot be written.
- [x] A prepare over the limit stops no free device of another AVD.
- [x] The panel header shows one count and one stepper per platform of the pool. The minus button is disabled at 1.
- [ ] Clicking a stepper several times quickly ends on the last value shown. A refused change shows its reason in the panel. (logic and error line tested, a real click needs a human)
- [x] `berth status` and `berth top` show one count per platform of the pool.
- [x] A snapshot from an older daemon still shows `2/5 running · 1 waiting`, without steppers.

## Implementation

1. Limits per platform in config and snapshot: `Config`, `RunningLimits`, `StateSnapshot`
2. Scheduling per platform, stop of free devices over the limit: `Broker`
3. Live change request, saved in `config.json`: `Request.setLimit`, `Broker.setLimit`
4. Count per platform in `berth status`, `berth top` and the panel: `StateSnapshot+Summary`
5. Steppers in the panel header: `BerthBar/Limits`

Build green with no warning. 760 tests pass.

## Review

### Validation (autopilot), 2026-12-23

Lenses: style, elegance, structure, correctness. Verdict clean after 3 rounds. 9 minor findings, all confirmed and fixed:
- fixed: the sum of two huge limits crashed the daemon, and `limit + 1` crashed the panel.
- fixed: a waiting iOS claim held back the rebuild of a stale Android snapshot and its check boot.
- fixed: the release message named the limit when the device stopped for another reason.
- fixed: a click made while a request failed was lost.
- fixed: the stepper could show the old value for a moment after a change.
- fixed: README paragraph order, unused test parameter, two wiki lines.

## Verification

- ✅ Real daemon and CLI with a stub SDK (no real emulator: the machine was full), own `BERTH_HOME`: old `maxRunning` read, a claim waits at the limit, raising boots it with no restart, the file keeps its other keys, lowering keeps leases, release over the limit stops the device, 0 and an unwritable folder are refused, free devices stop, limits survive a daemon restart.
- ✅ iOS and mixed pools: broker tests with a fake backend.
- ✅ Panel header, minus disabled at 1, error line, older daemon: render tests, images checked.
- Not run by an agent: a real click on a stepper (popover rule in CLAUDE.md), real emulators and simulators.

## Feedback
