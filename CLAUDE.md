# KTPPracticeMode - Claude Code Context

**REQUIRED: Before writing or modifying any code in this repo, invoke the `plugin-dev` skill** (`.claude/skills/plugin-dev/SKILL.md`). It carries the optional-dependency contract, the auto-exit/grenade-native traps, and the deploy workflow; do not edit the .sma without it loaded.

**A design that ships as a document is NOT done** — every proposal in a docs-only PR becomes a
tracked board item in the same act (operator ruling 2026-09-14). See `DESIGN_DOCS_ARE_NOT_DONE.md`.

## Compile Command
To compile this plugin, use:
```bash
wsl bash -c "cd '/mnt/n/Nein_/KTP Git Projects/KTPPracticeMode' && bash compile.sh"
```

This will:
1. Compile `KTPPracticeMode.sma` using KTPAMXX compiler
2. Output to `compiled/KTPPracticeMode.amxx`
3. Auto-stage to `N:\Nein_\KTP Git Projects\KTP DoD Server\serverfiles\dod\addons\ktpamx\plugins\` (set `KTP_NO_STAGE=1` to skip; `KTP_STAGING_DIR` overrides the path)

`KTP_TEST_MODE=1` builds the test-mode variant into `compiled/test/` for Tier 2 only; never stage it to the fleet.

## Project Structure
- `KTPPracticeMode.sma` - Main plugin source
- `compile.sh` - WSL compile script
- `compiled/` - Compiled .amxx output (gitignored)
- `include/ktp_matchhandler.inc` - Vendored forward signatures; `compile.sh` prefers a sibling `KTPMatchHandler` checkout (or `KTPMATCHHANDLER_ROOT`) and warns when the two differ; `tests.yml` fails on a non-comment difference from KTPMatchHandler's `main`
- `scripts/check_matchhandler_header.py` - that comparison, with its self-test beside it
- `tests/` - pytest: `compile_script/` guards `compile.sh`'s temp build dir; `source_contract/` pins the exit-path, grenade/noclip and match-forward contracts. Run by `.github/workflows/tests.yml`

## Commands
| Command | Description |
|---------|-------------|
| `.practice` / `.prac` | Enter practice mode (anyone, when no match active) |
| `.endpractice` / `.endprac` | Exit practice mode |
| `.noclip` / `.nc` | Toggle noclip (only during practice mode) |
| `.grenade` / `.nade` | Get a grenade (only during practice mode) |

## Features
- **Infinite grenades**: Refills grenade after explosion via `dod_grenade_explosion` forward
- **Grenade spawn**: `.grenade` command for classes without default grenades
- **Extended timelimit**: Sets mp_timelimit to 99 minutes
- **Noclip**: `.noclip` command available to all players during practice
- **HUD indicator**: Green "KTP PRACTICE MODE" text at top of screen
- **Chat reminders**: Periodic command reminder every 3 minutes
- **Auto-exit**: Exits when server empties OR when match starts. The match-start exit leaves `mp_timelimit` and the hostname to KTPMatchHandler, unless that match ends without `ktp_match_start` firing, in which case practice restores the limit itself; the other exits restore `mp_timelimit` as max(saved, map age + `ktp_prac_exit_grace`), so a long practice cannot end the map on exit
- **Dynamic hostname**: Appends " - PRACTICE" to server name
- **Map change handling**: Properly cleans up and announces on new map

## Dependencies
- **KTPAMXX 2.7.29+** with DODX module. Two separate floors, and only the older
  one fails loudly: below 2.7.4 DODX `CPlayer` is uninitialized on the first map
  load in extension mode and `.noclip` silently does nothing; below 2.7.29 DODX
  writes `m_rgAmmoLast` and suppresses the DLL's own `AmmoX`, so the grenade HUD
  count stops moving (1.4.9 removed the manual `dodx_send_ammox` that covered
  for that). Behaviour on an older module is **undefined, not merely degraded** —
  2.7.27 also addresses `m_rgAmmo` one int low, so its ammo writes miss the right
  slot regardless. **Stage the module before this plugin.**
  - `dod_grenade_explosion` forward
  - `dodx_give_grenade()` native
  - `dodx_set_grenade_ammo()` / `dodx_get_grenade_ammo()` natives
  - `dodx_set_user_noclip()` / `dodx_get_user_movetype()` natives
  - `dodx_clear_user_cheat_flags()` native (KTPAMXX 2.7.33 dodx; hard-linked
    since 1.4.14, so an older dodx fails to load the plugin)
  - `dod_get_user_class()` native
- **KTPMatchHandler** (optional) - For `ktp_is_match_active()` native. Since
  1.4.6 a native filter makes this truly optional: without KTPMatchHandler the
  plugin loads fine, logs once per map load, and treats the server as match-free.

## Match State Detection
Uses `ktp_is_match_active()` native from KTPMatchHandler to detect active matches.
Practice mode is blocked when a match is in progress (including pre-start phase).
Without KTPMatchHandler loaded, detection is off and practice mode is always allowed.

## Server Deployment

A new build is staged as `KTPPracticeMode.amxx.new` in each instance's plugins dir
(`~/dod-{port}/serverfiles/dod/addons/ktpamx/plugins/`) and swaps in at the nightly restart —
the only activation path; extension mode never reloads plugins on map change. Stage a wave with
`KTPInfrastructure/scripts/stage-wave.py`, never by writing the `.amxx` directly. Live build
md5s are recorded outside this repo, not here.

## Key Files to Update on Version Bump
1. `KTPPracticeMode.sma` - `#define PLUGIN_VERSION` (and the in-file header changelog)
2. `CHANGELOG.md` - Add new version section
3. `README.md` - Update version in header
