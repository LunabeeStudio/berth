---
issue: BERTH-31
phase:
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

- [ ] With Android limit 1 and iOS limit 1, one emulator and one simulator run at the same time. A second Android claim waits even when iOS has room.
- [ ] A claim that needs room never stops a free device of the other platform.
- [ ] A config with only `maxRunning: 3` gives a limit of 3 to each platform. With neither key, each platform gets 4.
- [ ] Raising a limit while a claim waits for room boots a device for that claim, with no daemon restart.
- [ ] Lowering a limit stops free devices over it, oldest first. Leased devices keep running, and one released while over the limit stops instead of being reset.
- [ ] A changed limit is saved in `config.json`, other keys are kept, and the daemon still uses it after a restart.
- [ ] A limit under 1 is refused, and neither the file nor the running limit changes. The same holds when the file cannot be written.
- [ ] A prepare over the limit stops no free device of another AVD.
- [ ] The panel header shows one count and one stepper per platform of the pool. The minus button is disabled at 1.
- [ ] Clicking a stepper several times quickly ends on the last value shown. A refused change shows its reason in the panel.
- [ ] `berth status` and `berth top` show one count per platform of the pool.
- [ ] A snapshot from an older daemon still shows `2/5 running · 1 waiting`, without steppers.

## Implementation

## Review

## Verification

## Feedback
