# KTP Practice Mode - Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [Unreleased]

### Changed
- **`ktp_match_start` is checked against KTPMatchHandler's header at compile time.**
  The plugin now includes a vendored `ktp_matchhandler.inc`, as KTPHLTVRecorder and
  KTPScoreTracker do, and CI compares that copy with KTPMatchHandler's. A reordered,
  inserted or removed parameter now fails the compile; before, it built and the
  match hand-off could have stopped working with no error. No behaviour change.
- `update_hostname()` is now `append_practice_suffix()`. Its other branch, which
  wrote the base name back, could not run since 1.4.12 and is gone.

### Removed
- Compiled Python test files are no longer tracked, and `.gitignore` covers them.

## [1.4.14] - 2026-12-07

### Fixed
- **Ending practice left console `god` and `notarget` on.** Practice runs with
  `sv_cheats 1`, and the engine checks `sv_cheats` only when either cheat is
  switched on, so turning it off at exit did not undo them. Since the
  match-start auto-exit goes through the same path, a player could carry god
  mode into a match. The exit sweep now clears both on every connected player,
  next to the noclip reset.

### Requires
- **DODX with `dodx_clear_user_cheat_flags` (KTPAMXX 2.7.33).** It is a hard
  link, not behind the native filter: on an older dodx this plugin fails to
  load. **Field the dodx module on every instance first.**

### Changed
- **A `KTP_TEST_MODE` build reports `<version>+test`.** It reported the same version as
  production, so `amx_ktp_versions` could not tell a runner's test build from a fleet build.
  The Tier 2 pin (KTPInfrastructure `test_practice_mode_grenade_refill.py`) already compares
  the base version only.

## [1.4.13] - 2026-12-05

### Fixed
- **`.grenade` and the refill cut a player's grenades down to one.** Both wrote
  the count to exactly 1. They now read it first and write only when it is
  below 1 (an unreadable count, `-1`, is topped up like an empty one).
- **A refused pickup counted as a grenade given.** `dodx_give_grenade` returns
  `-1` when the pickup is refused with an empty slot, which DODX has reported
  as a real refusal since 2.7.29. `.grenade` printed "Grenade given." and the
  refill logged nothing. Only `1` and `2` (already held one) count as given
  now, so `.grenade` says it could not give one and the refill logs
  `refill FAILED`.
- **`.noclip` could need two presses.** The toggle trusted a flag that a round
  restart respawn or a console `noclip` does not change. It now reads the
  player's movetype, and falls back to the flag only if that read fails.

## [1.4.12] - 2026-12-05

### Fixed
- **Ending practice could wipe a match hostname.** `.endpractice`, the
  empty-server exit and the map-change cleanup wrote the cached base name over
  the hostname, whatever it was by then. A `.ktp` typed in the seconds before
  `.endpractice` therefore lost KTPMatchHandler's ` - KTP - PENDING` suffix
  until the match went live. These paths now strip ` - PRACTICE` only, and
  leave a hostname that does not carry it alone.

### Added
- Test-mode build: `amx_ktp_prac_test_enter` runs the `.practice` path and
  `amx_ktp_prac_test_exit [0|1|2]` runs `exit_practice_mode` with the command,
  empty-server or match-start reason, so a Tier 2 run can check that
  `hostname`, `mp_timelimit` and `sv_cheats` come back after a round trip.

## [1.4.11] - 2026-12-03

### Fixed
- **Ending practice on a map older than the normal timelimit rotated the map at
  once.** Practice holds `mp_timelimit` at 99; the exit restored the saved value
  (20 on the fleet), and a map already 30 minutes old was then over its limit.
  `.endpractice` and the empty-server exit now restore
  `max(saved, map age + ktp_prac_exit_grace)`, rounded up to a whole minute. A
  saved 0 (no timelimit) is restored as 0. The next map load re-runs the server
  config, so the raised limit does not carry over.
- **The match-start auto-exit restored `mp_timelimit` and rewrote the hostname.**
  The timelimit restore could end the map during pre-start, and the hostname
  write replaced KTPMatchHandler's ` - KTP - PENDING` suffix with the bare name
  until the match went live. That exit now leaves both alone: KTPMatchHandler has
  already written its hostname, and its go-live map config sets the match's
  `mp_timelimit` before the restart round. If that match ends without going
  live (no `ktp_match_start`, for example cancelled during pre-start or
  ready-up), practice notices within 5 seconds and applies the same
  `max(saved, map age + ktp_prac_exit_grace)` restore. Re-entering practice in
  that window settles the restore first, so 99 is never saved as the
  server's own limit.

### Added
- `ktp_prac_exit_grace` cvar (minutes, default 5).
- Test-mode build: `amx_ktp_prac_test_exit_timelimit <saved> <map_age_min>
  <grace_min>` prints the value a non-match exit would restore, and
  `amx_ktp_prac_test_state` prints the practice flag, whether a match handoff
  is pending, and the saved timelimit.
- `tests/source_contract/` pins the exit-path contract, and a `tests` workflow
  runs `pytest tests/` on every PR (the compile-script test ran nowhere before).

## [1.4.10] - 2026-12-02

### Fixed
- **The refill gave back the thrown projectile's type.** `dod_grenade_explosion`
  reports the projectile's weapon id, so an Allied player who threw back a live
  stick grenade was refilled with a `weapon_stickgrenade`. The refill now picks the
  type from the player's team and class, the same rule `.grenade` uses (now a
  shared `player_grenade_type()`), and ignores `wpnid`. The failure log carries both.
- **`mp_timelimit` was round-tripped through an integer**, so `22.5` came back as
  `22` on `.endpractice` and on the empty-server exit. It is saved and restored with
  `get_cvar_float` / `set_cvar_float`; a negative value is the "never saved" sentinel.

### Changed
- **The hostname is set with `set_cvar_string`.** It used `server_cmd` +
  `server_exec()`, which ran everything queued in the command buffer from inside the
  `.practice` chat handler, and broke the quoting on a hostname containing `"`.

### Build
- `compile.sh` builds in a private `mktemp -d` directory, removed on exit, instead of
  the fixed `/tmp/ktpbuild_practice`.

## [1.4.9] - 2026-08-15

### Fixed
- Both grenade paths sent their own `AmmoX` at a hardcoded ammo slot (9 for the
  hand grenade, 11 for the stick grenade) immediately after
  `dodx_set_grenade_ammo`. That message was only ever needed because DODX also
  wrote `m_rgAmmoLast`, which suppressed the game DLL's own `AmmoX` —
  `SendAmmoUpdate` diffs the pair every frame. DODX 2.7.29 stopped writing it, so
  the DLL now emits the update itself, for the slot it actually wrote. Both
  `dodx_send_ammox` calls are removed.
- **The 9/11 constants themselves were correct** — do not read this as a fix for
  a wrong value. DoD's `W_Precache()` makes 31 unconditional
  `UTIL_PrecacheOtherWeapon` calls in a fixed order, so the ammo registry is
  invariant by construction (measured on six maps incl. `dod_anzio` and
  `dod_harrington`), and DODX 2.7.29 keeps 9/11 as its own documented fallback.
  What was wrong is **ownership**: two unsynchronised writers of one client
  counter, one of them a constant maintained by hand in a plugin while DODX
  resolves the same fact at runtime.
- Neither path checked `setammo_ret` before sending, so a failed ammo write still
  advertised a grenade on the HUD. `.grenade`'s `granted` now rests on
  `give_ret` + `setammo_ret`, which is the pair that decides whether the player
  actually got one; `sendammox_ret` never was evidence of that.

### ⚠️ Ordering — do not ship this before DODX 2.7.29
The fleet runs DODX 2.7.27. This plugin still *loads* there — the removal
deliberately adds no new native — but **behaviour is undefined, not merely
degraded.** 2.7.27 writes `m_rgAmmoLast` (suppressing the DLL's AmmoX) *and*
addresses `m_rgAmmo` one int low: `PDOFFSET_BASE_HANDGRENADE_2` is 289 with
`g_iLinuxPdataOffsetAdjust` defaulting to **4**, so it writes `m_rgAmmo[8]` where
slot 9 is int 294. The ammo does not land on the right slot there with or without
this change; today's manual `AmmoX(9,n)` was masking that with a HUD count the
player does not have. Stage the module first, or in the same nightly ahead of it.

Removing the call (rather than switching it to `dodx_get_grenade_ammo_index()`)
is deliberate: the new native would be an unresolved-native load failure against
2.7.27, and the DLL's emission is already both necessary and sufficient —
`m_rgAmmoLast` is by construction what the client last received, so the DLL emits
exactly when the client is wrong.

### Changed
- Requirements floor raised to KTPAMXX 2.7.29+.

### Verification owed
The premise -- that the DLL's own `AmmoX` is sufficient once DODX stops writing
`m_rgAmmoLast` -- is read out of the shipped `dod_i386.so`, not observed in game.
DODX 2.7.29 owes a live-client pass for the same reason (that a grenade throw
decrements the HUD is unverified in-game). **Verify this plugin in that same
pass**, not separately: if the DLL turns out not to emit on some path, the symptom
here is a HUD count that stops moving.

---

## [1.4.8] - 2026-08-09

### Fixed
- `.grenade` printed "Grenade given." before reading any of the three DODX
  return values, so a failed give was reported to the player as a success while
  the failure went only to the server log. The message is now gated on the
  returns, and an unambiguous failure says so.

### Known limitation — this does NOT close the invisible-grenade case
Only `give_ret == 0` is caught. `dodx_give_grenade` returns `-1` when the weapon
entity it created was removed again, which it detects by the entity's solid state
not changing across `pfnTouch` — that single signal **cannot distinguish** "the
player already holds this weapon" from "the pickup was refused". `dodx.inc` says
to treat `-1` as "entity not granted", and KTPGrenadeLoadout treats it as a
failure (`!= 1`); this plugin does not, because a false "could not give grenade"
on every call is the worse of the two errors here.

Consequence: if `-1` really does mean the pickup was refused, ammo is still
written to a player with no grenade weapon slot and `.grenade` still reports
success. Resolving it needs a DODX change (test possession before creating the
entity, and return a distinct code), not a plugin one.

Context, not a resolution: measured on the Atlanta fleet logs, 15,280
`dodx_give_grenade` non-success returns, **100% of them `-1`**, with zero
`dodx_set_grenade_ammo` failures alongside. That says `-1` is the only failure
mode the fleet produces — it does not say `-1` is harmless.
⚠️ **Attribute the corpus before reading it as reassurance: those lines are
KTPGrenadeLoadout's, not this plugin's.** Loadout is the only site that logs on
`!= 1`; both PracticeMode sites log only on `0`. Loadout's give is gated on
`currentCount == 0`, so at *that* site "the player already holds one" is
impossible — which makes its `-1`s unambiguous real failures. Properly
attributed, this corpus is the strongest evidence pointing **against** `-1` being
benign, not for it. The fleet-wide investigation stays open.

### Documentation

- **Licence is now actually shipped, and it is GPL-3.0, not GPL-2.0.** The repo is
  public and the README asserted GPL-2.0 with no licence text behind it — a grant
  nobody could read. GPL-2.0 was also wrong: every other KTP plugin that ships a
  licence is GPL-3, and this plugin builds against GPL-3 KTPAMXX headers.
  `LICENSE` (GPL-3.0) added and the README now links it.

**Minimum KTPAMXX version was stated three different ways, and the README picked
a low one.** README said 2.6.7+, the source header said 2.6.6+, and a v1.4.0 note
in the same header said "Requires KTPAMXX 2.7.4+ (DODX fallback init for first
map load)". 2.7.4 is the real floor — below it, DODX `CPlayer` is uninitialized
on the first map in extension mode and **`.noclip` silently does nothing**, which
is precisely the bug 2.7.4 fixed. README and source header both reconciled to
2.7.4+, with the consequence spelled out.

Install step 2 also offered `addons/amxmodx/plugins/` as an alternative tree.
Removed — this plugin includes `ktp_version_reporter` and calls KTP-specific DODX
natives, so it cannot load under stock AMX Mod X.

**README listed a "Version display" feature removed back in 1.3.2.** There is no
`client_putinserver` and no version-display task anywhere in the source; an
operator reading the feature list would have chased a phantom regression when
players weren't told the plugin version on connect. Line deleted.

**Required-natives list was missing half of what the plugin hard-calls.** README
named three DODX symbols; the plugin also calls `dodx_set_grenade_ammo()`,
`dodx_send_ammox()`, and `dod_get_user_class()`. None sit behind the native
filter — only `ktp_is_match_active()` does — so a DODX build missing any of them
is a load failure, not a degraded mode. All six now listed, in README and
`CLAUDE.md`. `CLAUDE.md` also still carried the old 2.6.7+ floor; reconciled to
2.7.4+.

**Install instructions bypassed `compile.sh`.** The README's bare `amxxpc` line
skips `build_info.inc` generation, leaving `KTP_BUILD_SHA` at its `"unknown"`
fallback — so `amx_ktp_versions` can no longer say what is deployed. Replaced
with `bash compile.sh` and the reason.

**`amx_ktp_prac_test_enable` was called an "rcon".** It is registered at level
`-1` with no `cmd_access` check in the handler, and AMXX does not enforce
`register_concmd` flags at client-command dispatch — so in a `KTP_TEST_MODE`
build any connected client can toggle the practice flag from console. Blast
radius is small (test builds are never staged to production), but the permission
claim was wrong. Corrected in `compile.sh` and the repo skill; the dated 1.4.4
entries are left as shipped history.

**Other doc corrections:**
- Base hostname is cached 1s after `plugin_cfg`, not "at plugin init" — the
  timing is the subject of two shipped fixes (1.1.3 and the 1.4.5 boot race).
- `.endpractice` noted as unrestricted, matching the annotation `.practice`
  already carried. Any connected player can end the session for everyone.
- `.grenade`'s British/Mills Bomb class-range rule (Allies classes 21-25) added
  to How It Works — a user-visible 1.4.5 fix the section never absorbed.
- Dropped the broken `LICENSE` relative link (no such file in the repo).
- Removed the release-link footer: it pointed at ten tags that do not exist —
  `git tag` is empty — so every link 404'd on a public repo.
- `.gitignore` carried a section header claiming the Claude context is ignored
  "because it contains production credentials", with no pattern beneath it.
  `CLAUDE.md` is deliberately tracked and public. The comment asserted a
  protection that is not in force, which is how a credential gets published by
  someone who trusts it. Replaced with an explicit keep-it-credential-free note.
- Fixed double-encoded em dashes (`â€"`) throughout the README and the source
  header — they render as mojibake on GitHub.

Note for a future release: the 1.4.5 entry below describes the `mp_timelimit`
restore guard as "guarded on nonzero". The code guards on a `-1` sentinel
(`g_iPreviousTimelimit >= 0`), so a saved value of `0` restores correctly —
which "nonzero" would refuse to do. The dated entry is left alone; the current
behavior is recorded here.

### Changed
- Dropped the local `DODW_HANDGRENADE` / `DODW_STICKGRENADE` / `DODW_MILLS_BOMB`
  defines. `dodconst.inc` is already included and declares all three with the
  same values (13/14/36, verified against the enum ordinals). The `AMMOSLOT_*`
  defines stay — those are DODX `weaponData` internals with no include.

---
## [1.4.7] - 2026-08-09

### Fixed
- Auto-exit on match start no longer announces "(server empty)". Both auto-exit
  paths called `exit_practice_mode(0)`, and the announce block read `id == 0` as
  "empty", so every match-triggered exit logged the wrong reason.
- `strip_hostname_suffixes()` matched 17 hostname suffixes against
  KTPMatchHandler's 33. A hostname carrying any of the missing ones (all the OT,
  DRAFT OT, MATCH and 12MAN variants) kept its suffix, so practice mode restored
  a hostname that still read as a live match.

### Changed
- `exit_practice_mode()` takes a `PracExitReason` with **no default value**, so a
  new auto-exit trigger cannot silently inherit another path's message.
- The announce block branches on the reason rather than on `id`; `id` only names
  the actor. Branching on `id` first left `PRAC_EXIT_COMMAND` untested, so a
  console or rcon `.endpractice` would have re-entered the same misreport.
- The suffix array is now KTPMatchHandler's, verbatim and in the same order —
  order is load-bearing (`" - KTP OT - PAUSED"` must precede the generic
  `" - PAUSED"` tail, or the strip lands mid-string). A future drift now shows up
  as a plain diff between the two arrays.

## [1.4.6] - 2026-07-08

Fix wave from the 2026-07-06 Wave-2 code assessment (KTPPracticeMode section).

### Fixed
- **Plugin failed to load without KTPMatchHandler** — `ktp_is_match_active()` was a bare native, so a server running KTPPracticeMode without KTPMatchHandler got a load failure, while README/CLAUDE.md called the dependency "optional". A native filter (`plugin_natives` + `set_native_filter`) now lets the plugin load standalone: when the native is unresolved, match detection treats the server as match-free (there is no match handler, so there is no match) and everything else works normally. Logged once per map load: `KTPMatchHandler not loaded - match detection off`. The docs are now true.
- **Noclip tracking flags survived map changes** — the map-change cleanup path never cleared `g_bPlayerNoclip[]` (Pawn globals persist across map changes in extension mode), so a slot that had noclip on when the map changed started the next practice session with an inverted toggle: the first `.noclip` set the flag false while enabling nothing, the second claimed ENABLED while the engine state said otherwise. The cleanup block now clears the array; the engine movetype needs nothing — it died with the old map.
- **Exit sweep missed console-`noclip` users** — `sv_cheats` is 1 during practice, so players can enable noclip via the console, invisible to `g_bPlayerNoclip[]`. The exit sweep now resets noclip for every *alive* player instead of only tracked ones — safe as a blanket because setting an alive walking player to `MOVETYPE_WALK` is a no-op, and gated on alive because forcing WALK on a dead/observing player would be wrong (verified against the DODX native: it writes `movetype` unconditionally).

### Changed
- **Auto-exit no longer removes its own repeating task from inside its own callback** — `task_check_players` → `exit_practice_mode` → `remove_task(TASK_CHECK_PLAYERS)` was a self-removal, the exact trigger for the KTPAMXX CTask `m_ActiveCount` double-decrement (silently stalls ALL `set_task` timers). The platform fix shipped in KTPAMXX 2.7.20 fleet-wide, so this is belt-and-suspenders: the removal is now deferred 0.1s to a one-shot task, guarded so a `.practice` re-enable inside the window doesn't kill the fresh monitor task.

### Accepted limitations (documented, not fixed)
- **Match-start auto-exit briefly clobbers the PENDING hostname suffix** — when a match starts during practice, the exit path's hostname restore can overwrite KTPMatchHandler's `- PENDING` suffix for up to ~5s until MatchHandler's next hostname update self-heals it. Cosmetic and transient; coordinating hostname ownership between the two plugins would be disproportionate.
- **A thrown-back enemy grenade refills as the enemy's type** — the explosion refill hands back whatever `wpnid` exploded, so picking up and returning an enemy grenade "refills" the enemy's grenade type. Cosmetic; the feared `dodx_give_grenade` invalid-type abort is unreachable from this path (input domain is only the three real grenade ids), and inferring the thrower's "native" type would be a redesign for no gameplay gain.

## [1.4.5] - 2026-07-06

Fix wave from the 2026-07-05 full-stack review (Part 2 #16 + #18 + minors).

### Fixed
- **British players got the US frag from `.grenade` (#16)** — the v1.4.0 "British team" fix branched on `team == 3`, which never occurs: DoD has only teams 1/2, and British play on the Allies side as classes 21–25. The branch was dead code, so British maps always handed `DODW_HANDGRENADE`. Now uses the class-range rule from KTPGrenadeLoadout (`class >= 21 && class <= 25` on Allies → Mills Bomb). The AmmoX slot mapping was already correct (Mills shares the hand-grenade ammo slot, matching the loadout plugin's proven behavior); auto-refill was never affected (it refills whatever `wpnid` exploded).
- **`mp_timelimit` leaked out of practice mode on map-change exit (#18)** — the map-change cleanup path restored `sv_cheats` but not `mp_timelimit`, so the 99-minute practice value stayed in force on the new map until something else set it. Pawn globals persist across map changes in extension mode, so the saved pre-practice value is still valid in that cleanup block and is now restored (guarded on nonzero). Caveat: the global does not survive a full server restart mid-practice — the nightly restart re-execs configs, which covers that case.
- **Hostname race in the first second after server boot** — `.practice` before the base-hostname cache fills (plugin_cfg + 1.0s) appended `" - PRACTICE"` to an empty string. `update_hostname()` now reads the cvar fresh when the cache is unpopulated.

### Changed
- **Map-change hostname restore reuses the shared cache-refresh task** instead of carrying its own duplicate read+strip of the hostname cvar.
- **In-file header changelog synced** — was stale at 1.4.0; entries for 1.4.2–1.4.4 reconstructed.

## [1.4.4] - 2026-07-04

### Added
- **Test-mode build variant (`KTP_TEST_MODE=1 bash compile.sh`)** — compiles a Tier 2 test build to `compiled/test/` (never staged to production) with two additions gated on `KTP_TEST_MODE`: an `amx_ktp_prac_test_enable <0|1>` rcon that forces the practice-mode flag without a connected player (flag only — no hostname/cvar/task side effects), and an entry-state diagnostic in `dod_grenade_explosion` (the gated reincarnation of the 1.4.1 line that 1.4.3 removed from production). Drives the new `tests/integration/test_practice_mode_grenade_refill.py` contract tests in KTPInfrastructure. Production binary carries none of it — same logic as 1.4.3 aside from the version string.

---

## [1.4.3] - 2026-07-03

### Fixed
- **`dod_grenade_explosion` diagnostic logged every grenade in every real match** — the entry log sat *before* the practice-mode gate (its comment claimed "only during practice"), writing a line per explosion during live matches. The 2026-07-03 NYC frame-spike investigation caught these exact lines on stall frames (AMXX logging was synchronous game-thread disk I/O until KTPAMXX 2.7.19). Entry log removed; the refill-result log now fires only when a refill step actually fails.

## [1.4.2] - 2026-04-25

### Added
- **Adopted `ktp_version_reporter` shared include** — plugin now registers with the fleet-wide `amx_ktp_versions` rcon command (ADMIN_RCON). Output reports name, version, build SHA, and build time alongside other KTP plugins. See KTPMatchHandler 0.10.116 for the canary release introducing the include.
- **`compile.sh` build-info generation** — git short SHA + UTC build time written to `build_info.inc` and baked into the .amxx so the rcon command can report what's actually deployed.

---

## [1.4.1] - 2026-04-20

### Added
- **Diagnostic logging in grenade paths** — `dod_grenade_explosion` now logs entry state (player id, wpnid, practice/connected/alive flags) and the return values of `dodx_give_grenade()`, `dodx_set_grenade_ammo()`, `dodx_send_ammox()`. `cmd_grenade` gets the same diagnostics for parity.
- Low-volume (only fires during active practice mode) and kept permanent. Purpose is to narrow the 2026-04-17 ATL2 regression where auto-refill silently stopped working after a map change.

---

## [1.4.0] - 2026-04-04

### Fixed
- **`.grenade` not spawning grenades** — DoD removes the weapon entity when the last grenade is thrown. Setting pdata ammo alone creates "invisible" grenades the player can't select. Now always calls `dodx_give_grenade()` to recreate the weapon slot, then `dodx_set_grenade_ammo()` + `dodx_send_ammox()` to set ammo and sync HUD.
- **Infinite grenade refill on explosion** — Same root cause. `dod_grenade_explosion` handler now gives weapon entity + sets ammo + syncs HUD on every explosion.
- **`.noclip` not working** — DODX `CPlayer` array was uninitialized in extension mode on first map load because `g_pFirstEdict` was NULL (SV_ActivateServer hook registered after server already activated). Fixed in KTPAMXX 2.7.4 DODX module with fallback init.

### Changed
- Requires KTPAMXX 2.7.4+ (DODX fallback init for first map load)

---

## [1.3.2] - 2026-03-24

### Fixed
- **`client_death` now clears noclip engine state** — Previously only cleared the tracking flag but did not call `dodx_set_user_noclip(0)`. Players who died in noclip respawned still flying, and `exit_practice_mode` skipped them because the flag was already false.
- **Hostname restore race on map change** — The 0.5s restore task fired before server configs loaded, potentially restoring an empty or stale hostname. Now fires at 1.5s and reads the hostname fresh from the cvar after configs have run.
- **British team support in `.grenade`** — Team 3 (British) was unhandled, getting "must be on a team" error. Now gives Mills Bomb (DODW_MILLS_BOMB) for British players.
- **Repeating task accumulation guard** — Added `remove_task` before each `set_task("b")` call in `cmd_practice` to prevent duplicate tasks on edge-case double-activation.
- **`g_szBaseHostname` buffer increased from 64 to 128** — Prevents silent truncation of long hostnames, matches the downstream `hostname[128]` buffer.

### Changed
- **Version display removed** — No longer sends plugin info to players on connect. Dead `TASK_VERSION_BASE`, `task_version_display`, `client_putinserver` version logic all removed.
- **`strip_hostname_suffixes` unused `maxlen` parameter removed** — Function only shortens strings in-place, never needs a max length.

---

## [1.3.1] - 2026-03-13

### Fixed
- **`set_task` used raw player ID as task ID** — Version display task now uses `TASK_VERSION_BASE` offset with cleanup on `client_disconnected`.

---

## [1.3.0] - 2026-01-24

### Removed
- **Engine hostname broadcast** - Removed feature that caused forced player respawn and menu closures
  - Hostname now updates via simple cvar change (like KTPMatchHandler)
  - New connections see updated hostname immediately
  - Existing players see update on map change/reconnect
  - No gameplay disruption

---

## [1.1.3] - 2026-01-23

### Fixed
- **Hostname caching timing** - `plugin_cfg()` also runs before server configs
  - Now uses 1-second delayed task like KTPMatchHandler

---

## [1.1.2] - 2026-01-23

### Added
- **Grenade spawn command** - `.grenade` / `.nade` to manually get a grenade
  - For classes without default grenades (sniper, MG, etc.)
  - Gives team-appropriate grenade (Allies: hand grenade, Axis: stick grenade)

---

## [1.1.0] - 2026-01-23

### Changed
- **Match detection** - Now uses `ktp_is_match_active()` native from KTPMatchHandler
  - Detects match at PRE-START phase (when .ktp/.12man/etc initiated)
  - Previously only checked for live matches

---

## [1.0.9] - 2026-01-23

### Added
- **Auto-exit on match start** - Practice mode automatically ends when match enters pre-start phase

---

## [1.0.8] - 2026-01-23

### Added
- **HUD indicator** - Green "KTP PRACTICE MODE" text at top center of screen
- **Chat reminders** - Periodic reminder every 3 minutes with available commands

---

## [1.0.4] - 2026-01-23

### Fixed
- **Map change cleanup** - Practice mode now properly ends on map change
  - Uses localinfo (`_ktp_prac`) to persist state across map changes
  - Announces practice mode end to players on new map

---

## [1.0.2] - 2026-01-23

### Fixed
- **Infinite grenades** - Now working correctly
  - Changed from `grenade_throw` to `dod_grenade_explosion` forward
  - Uses `dodx_give_grenade()` native to give weapon back

---

## [1.0.1] - 2026-01-23

### Changed
- Use `dodx_set_user_noclip()` native instead of fun module's `set_user_noclip()`
  - Enables full extension mode compatibility (no Metamod required)

### Removed
- `engine`, `fun`, `dodfun` include dependencies
  - Plugin now only requires `amxmodx`, `amxmisc`, `dodx`, `dodconst`

---

## [1.0.0] - 2026-01-22

### Added
- **Practice mode activation** - `.practice` / `.prac` commands
  - Blocked during active matches (checks KTPMatchHandler state)
  - Sets mp_timelimit to 99 minutes
  - Enables sv_cheats for noclip support
- **Infinite grenades** - Automatic refill on throw
  - Hooks `grenade_throw` forward from DODX
  - 0.1s delay ensures throw is processed first
  - Auto-detects grenade type by team/class
- **Noclip command** - `.noclip` / `.nc` toggle
  - Only available during practice mode
  - Resets on death or disconnect
- **Auto-exit on empty server** - 5-second polling interval
  - Excludes bots and HLTV from player count
- **Dynamic hostname** - Appends " - PRACTICE" suffix
  - Strips existing suffixes on plugin init
  - Restores base hostname on exit
- **Practice mode exit** - `.endpractice` / `.endprac` commands
  - Restores original mp_timelimit
  - Sets sv_cheats to 0
  - Disables noclip for all players

### Technical
- Uses DODX natives: `dodx_set_grenade_ammo()`, `dodx_get_grenade_ammo()`
- Uses DODX forward: `grenade_throw()`
- Match state detection via `_ktp_mid` localinfo

---
