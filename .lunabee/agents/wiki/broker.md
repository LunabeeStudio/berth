# Broker

`actor Broker` (BerthDaemon/Broker.swift) = all scheduling state. Injected `now` + `ownerAlive` closures → deterministic tests (`Tests/BerthDaemonTests`, FakeBackend).

## Slot lifecycle
`booting → free → leased → resetting → free … → stopping → removed` · prepare: `preparing → removed`
- Slot keyed by serial; `generation` int guards async completions (stale task for removed/recreated slot ignored).
- Async work (boot, reset, shutdown) runs in unstructured Task, re-enters actor via `bootFinished` / `resetFinished` / `removeSlot`.
- **Instance number (BERTH-10)**: `Slot.instance` = lowest positive int no other slot of same model holds (`lowestFreeInstance`), set in `boot` / `discardOrphan` (reuses replaced stopping slot's number). Kept for slot life (reset, lease, release); stopping slot holds it until `removeSlot` → gap reused by next boot. `displayName` = `<model> - <n>`, shown by `berth status`/`top`, berth-bar row, scrcpy title. Display + identity only: pool matching, claims, `bootFailures` still on `model`. Persisted, optional (old `state.json` → nil → `restore` numbers it: saved numbers first, then nil slots by serial; old daemon snapshot → name falls back to `model`).

## Running limits (BERTH-31)
- One limit per platform: `Config.limits` (`RunningLimits{android, ios}`). Android and iOS never compete for room, never evict each other. `maxInstances` still applies on top.
- `config.json` keys `maxRunningAndroid` / `maxRunningIOS`; absent → old shared `maxRunning` → 4. Flat keys, not an object: older berth-bar / daemon must still decode the file. Old key never removed.
- Live: `Request.setLimit(platform, limit)` → saved with raw JSON edit first, then applied + `schedule()`. Save fails or limit < 1 → `.failure`, nothing changed. Hand edit of the file still needs a daemon restart.
- Lowered: never touches a lease. Free slots over limit stop, oldest first, **before** grants (else a waiter takes the freed slot and count never drops). Leased slot released over limit → `beginStop`, not reset.
- `excess(on:)` ignores `stopping` + `preparing`: a prepare runs over the limit on purpose, must not stop free slots.
- Snapshot: `limits` nil from old daemon → clients show old shared count. `maxRunning` = sum, kept for old clients.
- Changed only from berth-bar panel, no CLI command: agents run `berth`, must not raise user's limit.

## Scheduling (`schedule()`, after every mutation)
0. `stopFreeSlotsOverLimit`.
1. `grantFreeSlots` — FIFO; each waiter takes oldest free matching slot (`model` nil = any model of request platform; `ClaimRequest.resolvedPlatform`, nil = android for old clients).
2. `provisionForWaiters` — leftover waiters each claim one upcoming slot (booting/resetting) that is not slow, else boot new (if platform under its limit and model under `maxInstances`), else wait on slow upcoming slot, else count pending stop, else **evict** oldest free slot of same platform (free here = nobody wants it).
   - **Slow slot (BERTH-1)**: booting/resetting ≥ `slowTransition` (60 s). Pool room → waiter boots replacement instead of waiting. Max one replacement *booting* at a time per slow slot (`replacedSlowSlots`: slow serial → `ReplacementMark`); replacement fails or gets granted → next pass may boot another. Replacement not slow while its mark lives. No room → waiter waits on slow slot; never evicts, never stops it. Slow slot ends its reset → free as usual. Reap tick (5 s) re-runs it, no own timer.
3. `publishPositions` — `.queued(position)` only on change.
Waiter for busy AVD never blocks waiter fitting free one. Android waiter never takes iOS slot, and reverse.

## Claim validation
Model must be pool entry of request platform, else "not in the pool". Pool has no entry of platform → fail. Backend `unavailableReason(model:)` (iOS devices not created) → fail at once; any-platform claim fails only when every model unavailable; `candidateModels` skips unavailable.

## Leases
- `Lease{id 8 hex, owner, label, grantedAt, expiresAt, acknowledged}`.
- Owner = `Owner{pid, startTime, name}`; start time compare defeats PID reuse.
- Reclaimed (→ reset) when: owner dead, TTL expired, client disconnected before `ack`.
- `release`/`renew`/`stop` accept serial or lease id.
Pool is live: `config` is `var`; prepare appends entry, `backend.poolChanged(pool)` updates `DeviceRouter` (config in `Mutex`). Running limits live too (above). Other settings fixed at start.

## Prepare (BERTH-16)
`Request.prepare(PrepareRequest{avd, settle})`, connection = request lifetime (like claim). Daemon-side because only it can keep claims off the AVD.
- Refusals, in order: iOS entry · `unknown AVD '<avd>'` (`AVDCatalog.list`) · AVD running outside berth (live serial not a slot, `avdName` match) → `already running as <serial>` · instance not free → `<avd> is in use: <serial> leased by <owner>` / `<serial> <state>`.
- Free instances of AVD → `beginStop`; prepare awaits their `shutdownTasks`.
- Slot `.preparing` (serial = `nextSerial` over slots ∪ live): no limit check (user decision), but counts toward Android limit → claim boots still respect limit. `hasInstanceRoom` false for model with preparing slot → its claims queue, granted after.
- Success → slot removed, not in pool → `Config.appendPoolEntry` (`maxInstances: 2`, raw JSON edit, `editRawJSON` shared with `setAutoUpdate`) + live pool → `.ok("saved snapshot …")`. Failure → `.failure`, pool unchanged.
- Disconnect, `stop`, `stopAll` → cancel task (emulator shut down by preparer) → `.failure("prepare of <avd> cancelled")` (lost on closed sink).
- `restore()`: persisted `.preparing` → `.booting` → stopped, never adopted.
- `SlotState` unknown raw value decodes `.booting` (future states safe for clients ≥ this one).

## Stale snapshot rebuild
SDK update (emulator or system image) → emulator refuses `berth-clean`, cold boots, no error. Seen: 511 silent refusals in one machine's logs. Refusal is persistent per emulator version, never intermittent → safe to auto rebuild.
- Detect: after each successful boot/reset, `backend.snapshotLoad(serial:)` ([[android-backend]]). `.refused` → `snapshotIssues[avd]` `.stale`; `.loaded` → issue cleared; nil → no change.
- `SnapshotIssue{avd, status: stale|rebuilding|failed, reason}` in `StateSnapshot.snapshotIssues` (in memory only, re-detected after daemon restart). `notice` = one text for all surfaces: `berth status`/`top` header, claim stderr (`.ok`), `daemon.log`, berth-bar panel; menu bar triangle only for `.failed`.
- Claim that hit the stale boot keeps its device. Its release → `beginStop`, not reset (reset = cold boot for nothing).
- `rebuildStaleSnapshots()` in `schedule()`, between grant and provision: all instances free/stopping, and no Android waiter the AVD cannot serve. Status `.rebuilding` set synchronously → `hasInstanceRoom` false, so no boot slips in during async checks. Then same `startPrepare` as `berth prepare`, `client: nil`.
- After rebuild, no Android waiter + room → one verification boot. `unverifiedRebuilds`: refused again → `.failed`, never second rebuild (no loop).
- `.failed` (save/boot error, AVD running outside berth, no port, cancelled by `stop`/`stop-all`) → no auto retry; manual `berth prepare` success or a boot that loads clears it. Resets go back to normal cold boot.

## Windowed slots (#19)
Two notions. `Slot.windowed` = boot mode (window, kept for slot life). `Lease.manual` = lease granted to windowed claim from `berth-bar` (user's own). Both persisted, old `state.json` → false. `Slot.isManuallyLeased` = leased + manual.
- Claim `windowed: true`: needs model, Android pool entry, else failure "windowed launch needs an Android pool AVD".
- Matching: windowed request → windowed slot only (reuses free windowed of its model). Headless request → prefers headless, may take free windowed, never upcoming (booting/resetting) windowed. Windowed waiter of model has priority on free windowed slot.
- In limits (Android limit, `maxInstances`). Windowed waiter w/o instance room → takes own model's in-flight stop, else stops oldest free slot of own model, else waits — never eats other model's pending stop.
- Manual lease: `expiresAt = .distantFuture`; reap never reclaims (dead owner, expiry); `renew` refused; unacked on disconnect → kept; `stopAll` skips; `isIdle` ignores (self-update not blocked). Explicit `stop` stops it.
- `release` manual → slot `free` at once, **no reset**: same emulator, window + state kept, any claim takes it as is.
- Agent lease on windowed slot = normal lease (TTL, owner reclaim); release/reclaim → reset by restart, relaunched windowed (`reset(…, windowed:)`).
- Free windowed = normal free slot: idle stop, eviction, `stopAll`. Launcher left mid-boot → slot just ends free. Vanish → stopped as usual.

## Reap (every 5 s)
- `listing()` from backend (Android: one `adb devices -l`) → live serials + physical devices; free/leased slot missing 3 ticks (or pid dead + missing) → stop. Devices published in snapshot, never slots ([[architecture]]); failed poll keeps last list. Unmanaged emulators (listed, no slot) join `devices` with AVD name, cached per serial (BERTH-17); `restore()` computes them after adoption.
- Dead owners / expired leases → reset; dead-owner waiters → failure.
- Free > `idleShutdownSeconds` → stop.

## adb restart watch (BERTH-2)
Other adb clients (Android Studio, Gradle ddmlib) kill the shared adb server → every emulator offline a while → agents release + reclaim healthy devices. Broker only observes, never restarts server.
- Each reap, first (before `liveSerials`, no stale samples after suspension): injected sampler → adb server pid ([[android-backend]]). Only when pool has Android entries; default sampler `{ nil }` (tests, iOS-only).
- `AdbRestartDetector`: restart = pid ≠ last non-nil pid. First pid = baseline. nil sample (no server listening) skipped → kill + restart counts once.
- Restart → `daemon.log` `adb server restarted (pid A → B)`, `adbRestartedAt` set, `.ok(notice)` to every Android waiter.
- Claim arriving while unstable → `.ok(notice)` too. `.ok` reused, no new `Event` case: old clients ignore it.
- Unstable = `AdbInstability.isUnstable`: 0 ≤ age < 60 s. Snapshot carries `adbRestartedAt` only while unstable (optional, decodeIfPresent). Clients re-check with own live `now` (`adbNotice(now:)`), so text ages + expires between 5 s snapshots.
- Notice: `adb unstable: server restarted <n> s ago; devices reconnect on their own, keep your lease`. Shown by `berth status`/`top` ([[cli]]), claim stderr, berth-bar panel line + menu bar `exclamationmark.triangle`.
- Not changed: vanished-slot reap (3 missed ticks) during instability.
- Restart button (BERTH-25): berth-bar "Restart adb" (human only; `berth guard` still denies `adb kill-server` for agents) runs `kill-server` then `start-server` itself ([[architecture]]). The broker sees the new pid and shows the notice above.

## Failure handling
- **Restore with unknown listing (BERTH-18)**: `restore()` retries `listing()` 3× (`listingRetryDelay`, 500 ms, bind stays under client 5 s spawn wait; tests `.zero`). Known → adopt listed slots. Still nil → adopt saved slots whose pid is still an emulator (`DeviceBackend.isEmulatorProcess`: name `qemu-system*`/`emulator*`, started before slot `stateSince` for free/leased/resetting, before restore start otherwise — rejects recycled pids; default `false`) or no pid (reap vanish detection drops wrong ones), never take nil as empty, never persist `[]` for it. Every dropped saved slot logs `<serial>: not adopted (<reason>)`.
- Boot fail ×3 for model → model "broken" 10 min, its waiters failed (any-waiters of same platform failed only if all its models broken or unavailable). Messages name device kind (AVD / simulator).
- **Orphan race**: stop (`stop-all`, eviction) while boot/reset in flight → task later brings device up for dead slot. `discardOrphan` installs fresh-generation `.stopping` slot + `startShutdown` → serial held until shut down, never one newer slot owns.
- Reset fail → stop slot (next boot equally clean, see [[android-backend]]).
- `stopAll` fails all waiters + stops every slot except leased windowed.