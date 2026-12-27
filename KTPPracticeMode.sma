/* KTP Practice Mode v1.4.14
 * Server practice mode with infinite grenades, extended timelimit, and noclip
 *
 * AUTHOR: Nein_
 * VERSION: 1.4.14
 * DATE: 2026-12-07
 *
 * ========== FEATURES ==========
 * - Infinite grenades (refill on explosion)
 * - Extended timelimit (99 minutes)
 * - Noclip command for all players
 * - Grenade spawn command for classes without default grenades
 * - Auto-exit when all players leave
 * - Dynamic hostname (adds " - PRACTICE" suffix)
 * - Blocked during active matches (checks KTPMatchHandler state)
 *
 * ========== COMMANDS ==========
 * - .practice / .prac - Enter practice mode (anyone, when no match active)
 * - .endpractice / .endprac - Exit practice mode
 * - .noclip / .nc - Toggle noclip (only during practice mode)
 * - .grenade / .nade - Get a grenade (only during practice mode)
 *
 * ========== REQUIREMENTS ==========
 * - KTPAMXX 2.7.29+ with DODX module (grenade natives, dod_grenade_explosion
 *   forward). 2.7.29 is the floor since 1.4.9 — older DODX suppresses the DLL's
 *   own AmmoX, and this plugin no longer sends a replacement. Behaviour against
 *   an older module is UNDEFINED, not merely degraded — 2.7.27 also addresses
 *   m_rgAmmo one int low, so its ammo writes land on the wrong slot anyway.
 *   Since 1.4.14 it also needs dodx_clear_user_cheat_flags (KTPAMXX 2.7.33
 *   dodx); an older dodx fails to load this plugin.
 * - KTPMatchHandler (optional) - match detection; without it the plugin loads
 *   fine and treats "match active" as false (standalone practice server)
 *
 * ========== CVARS ==========
 * - ktp_prac_exit_grace (default 5) - minutes the map keeps after practice
 *   ends, when the saved mp_timelimit is already shorter than the map's age
 *
 * ========== CHANGELOG ==========
 *
 * v1.4.14 (2026-12-07) - Exit clears god mode and notarget
 *     * FIXED: console god and notarget set during practice (sv_cheats 1)
 *       survived .endpractice and the auto-exits, including into a match.
 *       The exit sweep now clears both on every connected player.
 *
 * v1.4.13 (2026-12-05) - Grenade count, give result and noclip toggle
 *     * FIXED: .grenade and the refill wrote the grenade count to exactly 1,
 *       so a player holding more lost the extras. They now write only when
 *       the count is below 1.
 *     * FIXED: dodx_give_grenade -1 (pickup refused, empty slot) counted as
 *       granted. Only 1 and 2 count now; -1 is logged by both paths.
 *     * FIXED: .noclip toggled a tracked flag that a respawn or console
 *       noclip does not change, so it could take two presses. It now reads
 *       the player's movetype.
 *
 * v1.4.12 (2026-12-05) - Practice removes only its own hostname suffix
 *     * FIXED: .endpractice, the empty-server exit and the map-change cleanup
 *       wrote the cached base name over whatever the hostname was, so a match
 *       suffix written in the meantime (" - KTP - PENDING") was wiped. They
 *       now strip " - PRACTICE" and leave any other hostname alone.
 *     * ADDED (test-mode build only): amx_ktp_prac_test_enter and
 *       amx_ktp_prac_test_exit [reason] run the real enter and exit paths.
 *
 * v1.4.11 (2026-12-03) - Practice exit no longer ends the map or wipes a match hostname
 *     * FIXED: restoring the saved mp_timelimit on a map older than it rotated
 *       the map at once. A non-match exit now restores
 *       max(saved, map age + ktp_prac_exit_grace); a saved 0 stays 0.
 *     * FIXED: the match-start auto-exit restored mp_timelimit and rewrote the
 *       hostname, wiping KTPMatchHandler's " - KTP - PENDING". That exit now
 *       leaves both to KTPMatchHandler, whose go-live map config sets the limit.
 *       If that match ends without ever going live (no ktp_match_start), the
 *       same max(saved, map age + grace) restore runs then.
 *
 * v1.4.10 (2026-12-02) - Own-team refill, float timelimit, hostname via cvar
 *     * FIXED: the refill gave back the thrown projectile's type, so throwing
 *       back an enemy grenade left the player holding the enemy's grenade. It
 *       now uses the player's team and class, as .grenade does.
 *     * FIXED: mp_timelimit was saved and restored as an integer, so 22.5 came
 *       back as 22. Saved as a float; -1.0 is the "never saved" sentinel.
 *     * CHANGED: the hostname is set with set_cvar_string instead of
 *       server_cmd + server_exec, which flushed the whole command buffer from
 *       inside a chat handler and broke on a hostname containing a quote.
 *
 * v1.4.9 (2026-08-15) - Drop the manual AmmoX; the DLL emits its own
 *     * FIXED: the manual AmmoX was only ever needed because DODX wrote
 *       m_rgAmmoLast, which suppressed the DLL's own AmmoX -- SendAmmoUpdate
 *       diffs the pair every frame. DODX 2.7.29 stopped writing it, so the DLL
 *       now emits for the slot it actually wrote and the extra message is a
 *       second, unsynchronised writer of the same client counter.
 *     * The 9/11 constants themselves were RIGHT -- DoD precaches all weapons
 *       in a fixed order, so they are invariant, and 2.7.29 keeps them as its
 *       own fallback. Removing the message is about ownership, not a bad value.
 *     * FIXED: the refill and .grenade paths sent that message without checking
 *       setammo_ret, so a failed write still advertised a grenade to the HUD.
 *       .grenade's "granted" now rests on give + setammo only, which is the pair
 *       that actually decides whether the player got one.
 *     * ORDERING: must not ship before DODX 2.7.29 is live on the fleet.
 *
 * v1.4.8 (2026-08-09) - .grenade stops reporting a success it did not verify
 *     * FIXED: .grenade printed "Grenade given." before any of the three dodx
 *       return values were read, so a failed give read as a success.
 *     * KNOWN LIMIT: only give_ret == 0 is caught. dodx_give_grenade's -1 is
 *       ambiguous -- the native infers pickup from a solid-state change and
 *       cannot distinguish "already holds one" from "pickup refused" -- so the
 *       invisible-grenade case can still report success. Closing that needs a
 *       DODX change, not a plugin one.
 *     * CLEANUP: dropped the local DODW_* defines; dodconst.inc is included and
 *       already declares them with the same values.
 *
 * v1.4.7 (2026-08-09) - Correct auto-exit reason + hostname suffix parity
 *     * FIXED: match-triggered auto-exit announced "(server empty)" -- both
 *       auto-exit paths called exit_practice_mode(0) and the announce block
 *       inferred the reason from id == 0
 *     * FIXED: 17 of KTPMatchHandler's 33 hostname suffixes were missing, so
 *       exiting practice left OT/DRAFT OT/MATCH/12MAN suffixes in place
 *     * CHANGED: exit_practice_mode takes a PracExitReason with no default
 *
 * v1.4.6 (2026-07-08) - Truly-optional MatchHandler + noclip hygiene
 *   * FIXED: plugin failed to load when KTPMatchHandler was absent (bare
 *     native). Native filter now lets it load standalone; match detection
 *     reports "no match" in that mode (logged once per map load).
 *   * FIXED: noclip tracking flags survived map changes, so the next .noclip
 *     for that slot toggled inverted. Cleared in map-change cleanup.
 *   * FIXED: exit sweep now resets noclip for every alive player, catching
 *     players who used console `noclip` (sv_cheats is 1 during practice).
 *   * CHANGED: auto-exit defers its repeating-task removal by 0.1s instead
 *     of removing from inside the task's own callback (KTPAMXX CTask
 *     double-decrement insurance; the platform bug is fixed in 2.7.20).
 *
 * v1.4.5 (2026-07-06) - British grenade fix + timelimit leak + hostname hygiene
 *   * FIXED: .grenade gave British players the US frag — the v1.4.0 "British
 *     team" fix branched on team==3, which never occurs (DoD teams are 1/2;
 *     British = Allies classes 21-25). Now uses the class-range rule from
 *     KTPGrenadeLoadout.
 *   * FIXED: mp_timelimit leaked (stayed 99) when practice mode ended via
 *     map change — that cleanup path restored sv_cheats only.
 *   * FIXED: .practice within ~1s of a fresh server boot appended
 *     " - PRACTICE" to an empty hostname cache; update_hostname reads fresh
 *     when the cache is unpopulated.
 *   * CHANGED: map-change hostname restore reuses the shared cache-refresh
 *     task instead of duplicating the read+strip.
 *
 * v1.4.4 (2026-07-04) - KTP_TEST_MODE build variant (Tier 2 refill contract
 *   tests: amx_ktp_prac_test_enable rcon + gated entry diagnostic; production
 *   binary logic identical to 1.4.3)
 *
 * v1.4.3 (2026-07-03) - Removed ungated dod_grenade_explosion debug log
 *   (fired every grenade in live matches; refill log now failure-only)
 *
 * v1.4.2 (2026-04-25) - Adopted ktp_version_reporter shared include
 *
 * v1.4.1 (2026-04-20) - Grenade refill diagnostic logging
 *   + ADDED: log_amx in dod_grenade_explosion — entry state (id/wpnid/practice/
 *     connected/alive) + native return values (give/setammo/sendammox/ammoSlot).
 *   + ADDED: log_amx in cmd_grenade — parity diagnostics.
 *   * Purpose: narrow the 2026-04-17 ATL2 regression where auto-refill stopped
 *     working post map-change. Forward vs natives pinpointed from log output.
 *   * Low volume — only fires during practice mode. Kept permanent, not gated.
 *
 * v1.4.0 (2026-04-04) - Fix .grenade, explosion refill, and .noclip
 *   * FIXED: .grenade and explosion refill broken — game removes weapon entity
 *     when last grenade is thrown. Now always calls dodx_give_grenade to recreate
 *     the weapon slot, then dodx_set_grenade_ammo + dodx_send_ammox to set ammo.
 *   * FIXED: .noclip broken due to DODX CPlayer not initialized in extension mode.
 *     Root cause was g_pFirstEdict NULL on first map (SV_ActivateServer hook missed).
 *     Fixed in KTPAMXX 2.7.4 DODX module.
 *   * CHANGED: Requires KTPAMXX 2.7.4+ (DODX fallback init for first map load)
 *
 * v1.3.3 (2026-04-03) - Intermediate fix attempt (superseded by v1.4.0)
 *
 * v1.3.2 (2026-03-24) - Bug fixes + cleanup
 *   * FIXED: client_death noclip engine state not cleared (players respawned flying)
 *   * FIXED: Hostname restore race on map change (reads fresh at 1.5s)
 *   * FIXED: British team unhandled in .grenade (now gives Mills Bomb)
 *   * FIXED: Repeating task accumulation guard added
 *   * CHANGED: g_szBaseHostname buffer 64->128, version display removed
 *
 * v1.3.0 (2026-01-23) - Removed Hostname Broadcast
 *   * REMOVED: Engine hostname broadcast feature (caused forced respawn + menus)
 *   * Hostname now updates via simple cvar change (like KTPMatchHandler)
 *   * New connections see updated hostname immediately
 *   * Existing players see update on map change/reconnect
 *   * No gameplay disruption
 *
 * v1.1.3 (2026-01-23) - Hostname Caching Fix (Real)
 *   * FIXED: plugin_cfg() also runs before server configs
 *   * CHANGED: Use 1-second delayed task like KTPMatchHandler does
 *
 * v1.1.2 (2026-01-23) - Grenade Spawn Command
 *   + ADDED: .grenade / .nade command to manually spawn a grenade
 *   * For classes without default grenades (sniper, MG, etc.) or if grenade is lost
 *   * Gives team-appropriate grenade (Allies: hand grenade, Axis: stick grenade)
 *
 * v1.1.0 (2026-01-23) - Pre-Start Detection via Native
 *   * CHANGED: Now uses ktp_is_match_active() native from KTPMatchHandler
 *   * Detects match at PRE-START phase (when .ktp/.12man/etc initiated)
 *
 * v1.0.9 (2026-01-23) - Auto-Exit on Match Start
 *   + ADDED: Automatically ends practice mode when match enters pre-start phase
 *
 * v1.0.8 (2026-01-23) - HUD Indicator and Chat Reminders
 *   + ADDED: Green "PRACTICE" HUD text at top center of screen
 *   + ADDED: Chat reminder every 3 minutes with available commands
 *
 * v1.0.4 (2026-01-23) - Map Change Cleanup Fix
 *   * FIXED: Practice mode now properly ends on map change with announcement
 *   * ADDED: Uses localinfo (_ktp_prac) to persist state across map changes
 *
 * v1.0.2 (2026-01-23) - Grenade Refill Fix
 *   * FIXED: Infinite grenades now working
 *   * CHANGED: Use dod_grenade_explosion forward
 *
 * v1.0.1 (2026-01-23) - Extension Mode Compatibility
 *   * CHANGED: Use dodx_set_user_noclip instead of fun module
 *
 * v1.0.0 (2026-01-22) - Initial Release
 *   + ADDED: Practice mode with infinite grenades
 *   + ADDED: Noclip toggle command
 *   + ADDED: Auto-exit when server empties
 *   + ADDED: Dynamic hostname updates
 *   + ADDED: Match state detection (blocks during active matches)
 *
 */

#include <amxmodx>
#include <amxmisc>
#include <dodx>
#include <dodconst>
#include <ktp_version_reporter>

// KTPMatchHandler's MATCH_TYPE_* values. Before the include: its forwards carry this tag,
// so a handler here whose signature drifts fails the compile.
enum MatchType {
    MATCH_TYPE_COMPETITIVE = 0,
    MATCH_TYPE_SCRIM = 1,
    MATCH_TYPE_12MAN = 2,
    MATCH_TYPE_DRAFT = 3,
    MATCH_TYPE_KTP_OT = 4,
    MATCH_TYPE_DRAFT_OT = 5
};
#include <ktp_matchhandler>

// Native from KTPMatchHandler - returns 1 if match is live, pending, or in prestart.
// Optional: the native filter below lets the plugin load without KTPMatchHandler.
native ktp_is_match_active();

#define PLUGIN_NAME    "KTP Practice Mode"
// No default on exit_practice_mode's reason param: a new auto-exit trigger
// must state one, or it inherits whatever the last author assumed.
enum PracExitReason { PRAC_EXIT_COMMAND, PRAC_EXIT_EMPTY, PRAC_EXIT_MATCH };

// A test build says so in amx_ktp_versions; the Tier 2 pin compares the base only.
#if defined KTP_TEST_MODE
#define PLUGIN_VERSION "1.4.14+test"
#else
#define PLUGIN_VERSION "1.4.14"
#endif
#define PLUGIN_AUTHOR  "Nein_"

#define PRAC_MOVETYPE_NOCLIP 8

// Practice mode state
new bool:g_bPracticeMode = false;
new bool:g_bMatchHandlerPresent = true;  // false = ktp_is_match_active unresolved at load
new g_szBaseHostname[128];
new Float:g_fPreviousTimelimit = -1.0;  // negative = never saved; 0 is a legitimate saved value (no timelimit)
new g_pCvarExitGrace;
// Practice exited for a match that has not gone live yet; the timelimit is still 99.
new bool:g_bAwaitingMatchLive = false;

// Noclip tracking
new bool:g_bPlayerNoclip[33];

// Player count check task
#define TASK_CHECK_PLAYERS 1000
#define PLAYER_CHECK_INTERVAL 5.0

// HUD update task
#define TASK_HUD_UPDATE 3000
#define HUD_UPDATE_INTERVAL 1.0

// Chat reminder task
#define TASK_CHAT_REMINDER 4000
#define CHAT_REMINDER_INTERVAL 180.0  // 3 minutes

// One-shot that stops the player-check task shortly after practice exit
#define TASK_STOP_PLAYER_CHECK 5000

// One-shot, re-armed while the handed-off match is still pending
#define TASK_WATCH_HANDOFF 6000
#define HANDOFF_CHECK_INTERVAL 5.0


// HUD sync object
new g_hudSync;

public plugin_natives() {
    set_native_filter("native_filter");
}

// Lets the plugin load without KTPMatchHandler (standalone practice server).
// trap 0 = load-time resolution failure; PLUGIN_HANDLED loads anyway.
// trap 1 = a filtered native was actually called; PLUGIN_HANDLED makes it
// return 0 — same "no match active" answer the wrapper gives, so a stray
// direct call can't throw.
public native_filter(const name[], index, trap) {
    if (equal(name, "ktp_is_match_active")) {
        if (!trap)
            g_bMatchHandlerPresent = false;
        return PLUGIN_HANDLED;
    }
    return PLUGIN_CONTINUE;
}

// All match checks go through here — never call the native when it's absent
is_match_active() {
    return g_bMatchHandlerPresent ? ktp_is_match_active() : 0;
}

// A limit below the map's age ends the map the moment it is set. 0 means no
// timelimit, so it has nothing to overrun and is returned as is.
Float:exit_timelimit(Float:saved, Float:mapAgeMin, Float:graceMin) {
    if (saved <= 0.0)
        return saved;
    if (graceMin < 0.0)
        graceMin = 0.0;
    new Float:shortest = mapAgeMin + graceMin;
    if (saved >= shortest)
        return saved;
    return float(floatround(shortest, floatround_ceil));
}

public plugin_init() {
    register_plugin(PLUGIN_NAME, PLUGIN_VERSION, PLUGIN_AUTHOR);
    KTP_RegisterVersion(PLUGIN_NAME, PLUGIN_VERSION);

    if (!g_bMatchHandlerPresent) {
        log_amx("[KTPPracticeMode] KTPMatchHandler not loaded - match detection off, treating server as match-free");
    }

    g_pCvarExitGrace = register_cvar("ktp_prac_exit_grace", "5");

    // A map load re-runs the server config, which resets mp_timelimit.
    g_bAwaitingMatchLive = false;

    // Create HUD sync object for practice mode indicator
    g_hudSync = CreateHudSyncObj();

    // Practice mode commands
    register_clcmd("say .practice", "cmd_practice");
    register_clcmd("say_team .practice", "cmd_practice");
    register_clcmd("say .prac", "cmd_practice");
    register_clcmd("say_team .prac", "cmd_practice");

    register_clcmd("say .endpractice", "cmd_endpractice");
    register_clcmd("say_team .endpractice", "cmd_endpractice");
    register_clcmd("say .endprac", "cmd_endpractice");
    register_clcmd("say_team .endprac", "cmd_endpractice");

    // Noclip command
    register_clcmd("say .noclip", "cmd_noclip");
    register_clcmd("say_team .noclip", "cmd_noclip");
    register_clcmd("say .nc", "cmd_noclip");
    register_clcmd("say_team .nc", "cmd_noclip");

    // Grenade command (manual spawn)
    register_clcmd("say .grenade", "cmd_grenade");
    register_clcmd("say_team .grenade", "cmd_grenade");
    register_clcmd("say .nade", "cmd_grenade");
    register_clcmd("say_team .nade", "cmd_grenade");

#if defined KTP_TEST_MODE
    // TEST-MODE ONLY: force the practice-mode flag without a connected
    // player (production enable is the .practice chat command). Sets ONLY
    // g_bPracticeMode — no hostname/cvar/task side effects — so Tier 2 can
    // exercise the dod_grenade_explosion refill gates in isolation.
    register_concmd("amx_ktp_prac_test_enable", "cmd_test_prac_enable", ADMIN_RCON,
        "<0|1> — TEST-MODE ONLY: force the practice-mode flag");
    register_concmd("amx_ktp_prac_test_exit_timelimit", "cmd_test_exit_timelimit", ADMIN_RCON,
        "<saved> <map_age_min> <grace_min> — TEST-MODE ONLY: print the timelimit a non-match exit restores");
    register_concmd("amx_ktp_prac_test_state", "cmd_test_state", ADMIN_RCON,
        "— TEST-MODE ONLY: print practice, handoff and saved-timelimit state");
    register_concmd("amx_ktp_prac_test_enter", "cmd_test_enter", ADMIN_RCON,
        "— TEST-MODE ONLY: enter practice through the .practice path");
    register_concmd("amx_ktp_prac_test_exit", "cmd_test_exit", ADMIN_RCON,
        "[0=command|1=empty|2=match] — TEST-MODE ONLY: exit practice through exit_practice_mode");
#endif

    // Check if practice mode was active before map change
    new pracState[8];
    get_localinfo("_ktp_prac", pracState, charsmax(pracState));
    if (pracState[0] == '1') {
        // Practice mode was active - clean up and announce
        set_localinfo("_ktp_prac", "");

        g_bPracticeMode = false;
        set_cvar_num("sv_cheats", 0);

        // Noclip tracking flags persist across map changes too — a stale
        // flag makes the next .noclip for that slot toggle inverted. The
        // engine movetype is already gone with the old map, so clearing
        // the array is the whole fix.
        for (new i = 1; i < sizeof(g_bPlayerNoclip); i++) {
            g_bPlayerNoclip[i] = false;
        }

        // Restore mp_timelimit too — this path restored sv_cheats but left
        // the 99-minute practice timelimit in force on the new map. Pawn
        // globals persist across map changes in extension mode, so the
        // saved value is still valid here (it does NOT survive a full
        // server restart, but the nightly restart re-execs configs anyway).
        // Negative sentinel = never saved; 0 is a legitimate value to restore.
        if (g_fPreviousTimelimit >= 0.0) {
            set_cvar_float("mp_timelimit", g_fPreviousTimelimit);
            log_amx("[KTPPracticeMode] mp_timelimit restored to %.2f (map-change exit)", g_fPreviousTimelimit);
        }

        // Schedule hostname restoration AFTER plugin_cfg + server configs have run (1.5s)
        // This ensures g_szBaseHostname is populated correctly before we restore
        set_task(1.5, "task_restore_hostname_after_mapchange");

        // Delayed announcement so players see it after connecting
        set_task(5.0, "task_announce_practice_ended");

        log_amx("[KTPPracticeMode] Practice mode ended due to map change (cleanup on new map)");
    }
}

public plugin_cfg() {
    // Schedule delayed hostname refresh - server configs run AFTER plugin_cfg
    set_task(1.0, "task_refresh_hostname_after_config");
}

// Delayed hostname refresh after server configs have run
public task_refresh_hostname_after_config() {
    get_cvar_string("hostname", g_szBaseHostname, charsmax(g_szBaseHostname));
    strip_hostname_suffixes(g_szBaseHostname);
    log_amx("[KTPPracticeMode] Hostname cached (delayed): %s", g_szBaseHostname);
}

public task_restore_hostname_after_mapchange() {
    // Configs have run by the 1.5s delay, so the cache refresh sees the new map's name.
    task_refresh_hostname_after_config();
    remove_practice_suffix();
}

#if defined KTP_TEST_MODE
public cmd_test_prac_enable(id, level, cid) {
    // register_concmd's level is not enforced at client dispatch — without this
    // guard any connected client could toggle the flag from console.
    if (!cmd_access(id, level, cid, 2))
        return PLUGIN_HANDLED;

    new buf[4];
    read_argv(1, buf, charsmax(buf));
    g_bPracticeMode = str_to_num(buf) != 0;
    log_amx("[KTPPracticeMode] TEST: practice-mode flag forced to %d", g_bPracticeMode);
    return PLUGIN_HANDLED;
}

public cmd_test_exit_timelimit(id, level, cid) {
    if (!cmd_access(id, level, cid, 4))
        return PLUGIN_HANDLED;

    new buf[16];
    read_argv(1, buf, charsmax(buf));
    new Float:saved = str_to_float(buf);
    read_argv(2, buf, charsmax(buf));
    new Float:age = str_to_float(buf);
    read_argv(3, buf, charsmax(buf));
    new Float:grace = str_to_float(buf);

    console_print(id, "[KTPPracticeMode] TEST exit_timelimit=%.2f", exit_timelimit(saved, age, grace));
    return PLUGIN_HANDLED;
}

public cmd_test_state(id, level, cid) {
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED;

    console_print(id, "[KTPPracticeMode] TEST state practice=%d awaiting_match_live=%d saved_timelimit=%.2f",
        g_bPracticeMode, g_bAwaitingMatchLive, g_fPreviousTimelimit);
    return PLUGIN_HANDLED;
}

public cmd_test_enter(id, level, cid) {
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED;

    console_print(id, "[KTPPracticeMode] TEST enter entered=%d", enter_practice_mode(id));
    return PLUGIN_HANDLED;
}

public cmd_test_exit(id, level, cid) {
    if (!cmd_access(id, level, cid, 1))
        return PLUGIN_HANDLED;

    if (!g_bPracticeMode) {
        console_print(id, "[KTPPracticeMode] TEST exit skipped=not_in_practice");
        return PLUGIN_HANDLED;
    }

    new buf[4];
    read_argv(1, buf, charsmax(buf));
    new r = str_to_num(buf);
    new PracExitReason:reason = (r == 2) ? PRAC_EXIT_MATCH : (r == 1) ? PRAC_EXIT_EMPTY : PRAC_EXIT_COMMAND;
    exit_practice_mode(id, reason);
    console_print(id, "[KTPPracticeMode] TEST exit reason=%d", _:reason);
    return PLUGIN_HANDLED;
}
#endif

// Forward: Grenade exploded - give the grenade weapon back if in practice mode
public dod_grenade_explosion(id, Float:pos[3], wpnid) {
#if defined KTP_TEST_MODE
    // Entry-state diagnostic (compiled out of production — the 1.4.3
    // ungated version of this line fired every grenade in live matches).
    log_amx("[KTPPracticeMode] TEST explosion_entry: id=%d wpnid=%d practice=%d connected=%d alive=%d",
        id, wpnid, g_bPracticeMode, is_user_connected(id), is_user_alive(id));
#endif
    if (!g_bPracticeMode)
        return;

    if (!is_user_connected(id) || !is_user_alive(id))
        return;

    // Refill the player's own grenade type, not wpnid: a thrown-back enemy
    // grenade would otherwise hand the player the enemy's grenade.
    new refill = player_grenade_type(id);
    if (!refill)
        return;

    // Give weapon entity (in case slot was removed) then set ammo. The HUD
    // follows on its own -- dodx_set_grenade_ammo writes m_rgAmmo alone, so the
    // DLL's SendAmmoUpdate emits AmmoX for the slot it actually wrote.
    new give_ret = dodx_give_grenade(id, refill);
    new setammo_ret = top_up_grenade(id, refill);

    // Log only when a refill step fails
    if (!grenade_given(give_ret) || !setammo_ret) {
        log_amx("[KTPPracticeMode] refill FAILED: id=%d wpnid=%d refill=%d give=%d setammo=%d",
            id, wpnid, refill, give_ret, setammo_ret);
    }
}

public cmd_practice(id) {
    enter_practice_mode(id);
    return PLUGIN_HANDLED;
}

// id 0 is the server console (the test-mode command); replies go to its console.
prac_reply(id, const msg[]) {
    if (id)
        client_print(id, print_chat, msg);
    else
        server_print(msg);
}

bool:enter_practice_mode(id) {
    // Check if match is active (prestart, pending, or live)
    if (is_match_active()) {
        prac_reply(id, "[KTP] Cannot enter practice mode - match in progress.");
        return false;
    }

    if (g_bPracticeMode) {
        prac_reply(id, "[KTP] Practice mode is already active. Use .endpractice to exit.");
        return false;
    }

    // A cancelled handoff not yet noticed: restore first, or the 99 below is
    // saved as the server's own limit.
    if (g_bAwaitingMatchLive) {
        remove_task(TASK_WATCH_HANDOFF);
        finish_match_handoff("practice re-entered");
    }

    // Enter practice mode
    g_bPracticeMode = true;

    // Set localinfo so we can detect practice mode across map changes
    set_localinfo("_ktp_prac", "1");

    append_practice_suffix();

    // Save current timelimit
    g_fPreviousTimelimit = get_cvar_float("mp_timelimit");

    // Set practice mode cvars
    set_cvar_num("mp_timelimit", 99);
    set_cvar_num("sv_cheats", 1);  // Required for noclip

    // Start player count monitoring (remove first to prevent accumulation on edge cases)
    remove_task(TASK_CHECK_PLAYERS);
    set_task(PLAYER_CHECK_INTERVAL, "task_check_players", TASK_CHECK_PLAYERS, _, _, "b");

    // Start HUD indicator
    remove_task(TASK_HUD_UPDATE);
    set_task(HUD_UPDATE_INTERVAL, "task_update_hud", TASK_HUD_UPDATE, _, _, "b");

    // Start chat reminder (every 3 minutes)
    remove_task(TASK_CHAT_REMINDER);
    set_task(CHAT_REMINDER_INTERVAL, "task_chat_reminder", TASK_CHAT_REMINDER, _, _, "b");

    // Announce
    new name[32];
    if (id)
        get_user_name(id, name, charsmax(name));
    else
        copy(name, charsmax(name), "console");
    client_print(0, print_chat, "[KTP] Practice mode ENABLED by %s", name);
    client_print(0, print_chat, "[KTP] Infinite grenades. Commands: .grenade, .noclip, .endpractice");

    log_amx("[KTPPracticeMode] Practice mode enabled by %s", name);

    // Show HUD immediately
    task_update_hud();

    return true;
}

public cmd_endpractice(id) {
    if (!g_bPracticeMode) {
        client_print(id, print_chat, "[KTP] Practice mode is not active.");
        return PLUGIN_HANDLED;
    }

    exit_practice_mode(id, PRAC_EXIT_COMMAND);
    return PLUGIN_HANDLED;
}

public cmd_noclip(id) {
    if (!g_bPracticeMode) {
        client_print(id, print_chat, "[KTP] Noclip is only available during practice mode.");
        return PLUGIN_HANDLED;
    }

    if (!is_user_alive(id)) {
        client_print(id, print_chat, "[KTP] You must be alive to use noclip.");
        return PLUGIN_HANDLED;
    }

    // A respawn or console noclip changes movetype without touching the flag.
    new movetype = dodx_get_user_movetype(id);
    g_bPlayerNoclip[id] = (movetype == -1) ? !g_bPlayerNoclip[id] : (movetype != PRAC_MOVETYPE_NOCLIP);

    if (g_bPlayerNoclip[id]) {
        dodx_set_user_noclip(id, 1);
        client_print(id, print_chat, "[KTP] Noclip ENABLED. Use .noclip again to disable.");
    } else {
        dodx_set_user_noclip(id, 0);
        client_print(id, print_chat, "[KTP] Noclip DISABLED.");
    }

    return PLUGIN_HANDLED;
}

public cmd_grenade(id) {
    if (!g_bPracticeMode) {
        client_print(id, print_chat, "[KTP] .grenade is only available during practice mode.");
        return PLUGIN_HANDLED;
    }

    if (!is_user_alive(id)) {
        client_print(id, print_chat, "[KTP] You must be alive to get a grenade.");
        return PLUGIN_HANDLED;
    }

    new team = get_user_team(id);
    new wpnid = player_grenade_type(id);
    if (!wpnid) {
        client_print(id, print_chat, "[KTP] You must be on a team to get a grenade.");
        return PLUGIN_HANDLED;
    }

    // Give weapon entity (creates pickup if slot was removed after throwing last
    // grenade) then set ammo. The HUD follows on its own -- dodx_set_grenade_ammo
    // writes m_rgAmmo alone, so the DLL's SendAmmoUpdate emits for that slot.
    new give_ret = dodx_give_grenade(id, wpnid);
    new setammo_ret = top_up_grenade(id, wpnid);

    new bool:granted = (grenade_given(give_ret) && setammo_ret != 0);
    client_print(id, print_chat, granted
        ? "[KTP] Grenade given."
        : "[KTP] Could not give grenade - reported to the server log.");

    log_amx("[KTPPracticeMode] cmd_grenade: id=%d team=%d wpnid=%d give=%d setammo=%d granted=%d",
        id, team, wpnid, give_ret, setammo_ret, granted);

    return PLUGIN_HANDLED;
}

// Task: Check if server is empty or match started - auto-exit practice mode
public task_check_players() {
    if (!g_bPracticeMode)
        return;

    // Check if a match has been initiated
    if (is_match_active()) {
        client_print(0, print_chat, "[KTP] Practice mode DISABLED - Match starting.");
        log_amx("[KTPPracticeMode] Match initiated - auto-exiting practice mode");
        exit_practice_mode(0, PRAC_EXIT_MATCH);
        return;
    }

    // Check if server is empty
    new playerCount = 0;
    for (new i = 1; i <= get_maxplayers(); i++) {
        if (is_user_connected(i) && !is_user_bot(i) && !is_user_hltv(i)) {
            playerCount++;
        }
    }

    if (playerCount == 0) {
        log_amx("[KTPPracticeMode] Server empty - auto-exiting practice mode");
        exit_practice_mode(0, PRAC_EXIT_EMPTY);
    }
}

exit_practice_mode(id, PracExitReason:reason) {
    g_bPracticeMode = false;

    // Clear localinfo state
    set_localinfo("_ktp_prac", "");

    // Stop practice mode tasks. TASK_CHECK_PLAYERS may be the caller (auto-exit
    // runs inside it) — removing a repeating task from its own callback trips
    // the KTPAMXX CTask double-decrement (fixed in 2.7.20; deferring the
    // removal 0.1s is cheap insurance). The other two are never the caller.
    remove_task(TASK_STOP_PLAYER_CHECK);
    set_task(0.1, "task_stop_player_check", TASK_STOP_PLAYER_CHECK);
    remove_task(TASK_HUD_UPDATE);
    remove_task(TASK_CHAT_REMINDER);

    // Clear HUD for all players
    ClearSyncHud(0, g_hudSync);

    // A match start hands mp_timelimit to KTPMatchHandler: its go-live map config
    // sets the real limit, and restoring here could end the map during pre-start.
    // If the match never goes live, task_watch_handoff restores it instead.
    if (reason == PRAC_EXIT_MATCH) {
        if (g_fPreviousTimelimit >= 0.0) {
            g_bAwaitingMatchLive = true;
            remove_task(TASK_WATCH_HANDOFF);
            set_task(HANDOFF_CHECK_INTERVAL, "task_watch_handoff", TASK_WATCH_HANDOFF);
        }
    } else {
        restore_timelimit();
    }
    set_cvar_num("sv_cheats", 0);

    // Reset noclip for every alive player, not just tracked ones — sv_cheats
    // is 1 during practice, so console `noclip` users exist outside
    // g_bPlayerNoclip[]. Safe as a blanket: setting an alive walker back to
    // MOVETYPE_WALK is a no-op. Alive-only — forcing WALK on a dead or
    // observing player would be wrong.
    for (new i = 1; i <= get_maxplayers(); i++) {
        if (is_user_connected(i) && is_user_alive(i)) {
            dodx_set_user_noclip(i, 0);
        }
        // Turning sv_cheats off does not undo console god/notarget.
        if (is_user_connected(i)) {
            dodx_clear_user_cheat_flags(i);
        }
        g_bPlayerNoclip[i] = false;
    }

    // KTPMatchHandler has already written its match suffix by the time we see the match.
    if (reason != PRAC_EXIT_MATCH)
        remove_practice_suffix();

    // Announce
    // Branch on the reason, not on id -- id only names the actor. Branching on
    // id first is how the "(server empty)" misreport happened, and a console or
    // rcon .endpractice (id == 0) would walk straight back into it.
    if (reason == PRAC_EXIT_MATCH) {
        // caller already announced "Match starting" in chat
        log_amx("[KTPPracticeMode] Practice mode disabled (match starting)");
    } else if (reason == PRAC_EXIT_EMPTY) {
        client_print(0, print_chat, "[KTP] Practice mode DISABLED (server empty)");
        log_amx("[KTPPracticeMode] Practice mode disabled (server empty)");
    } else if (id > 0) {
        new name[32];
        get_user_name(id, name, charsmax(name));
        client_print(0, print_chat, "[KTP] Practice mode DISABLED by %s", name);
        log_amx("[KTPPracticeMode] Practice mode disabled by %s", name);
    } else {
        client_print(0, print_chat, "[KTP] Practice mode DISABLED (console)");
        log_amx("[KTPPracticeMode] Practice mode disabled (console)");
    }
}

restore_timelimit() {
    if (g_fPreviousTimelimit < 0.0)
        return;

    new Float:restore = exit_timelimit(g_fPreviousTimelimit, get_gametime() / 60.0,
        get_pcvar_float(g_pCvarExitGrace));
    set_cvar_float("mp_timelimit", restore);
    if (restore != g_fPreviousTimelimit) {
        log_amx("[KTPPracticeMode] mp_timelimit %.2f would end the map inside ktp_prac_exit_grace; set to %.2f",
            g_fPreviousTimelimit, restore);
    }
}

// Callers outside task_watch_handoff remove that task themselves; it must not
// remove itself from its own callback.
finish_match_handoff(const why[]) {
    g_bAwaitingMatchLive = false;
    restore_timelimit();
    log_amx("[KTPPracticeMode] Match from practice never went live (%s) - mp_timelimit restored", why);
}

// One-shot and re-armed rather than repeating, so it never removes itself.
public task_watch_handoff() {
    if (!g_bAwaitingMatchLive)
        return;

    if (is_match_active()) {
        set_task(HANDOFF_CHECK_INTERVAL, "task_watch_handoff", TASK_WATCH_HANDOFF);
        return;
    }

    finish_match_handoff("match ended before go-live");
}

// KTPMatchHandler fires this once a half goes live; its map config now owns mp_timelimit.
public ktp_match_start(const matchId[], const map[], MatchType:matchType, half) {
    if (!g_bAwaitingMatchLive)
        return;

    g_bAwaitingMatchLive = false;
    remove_task(TASK_WATCH_HANDOFF);
    log_amx("[KTPPracticeMode] Match from practice went live - mp_timelimit left to KTPMatchHandler");
}

// Deferred stop for the player-check task (see exit_practice_mode).
// The re-enable guard matters: if .practice ran again inside the 0.1s
// window, TASK_CHECK_PLAYERS is live again and must not be killed.
public task_stop_player_check() {
    if (!g_bPracticeMode) {
        remove_task(TASK_CHECK_PLAYERS);
    }
}

// Delayed announcement for practice mode ending on map change
public task_announce_practice_ended() {
    client_print(0, print_chat, "[KTP] Practice mode DISABLED (map change). Use .practice to re-enable.");
    log_amx("[KTPPracticeMode] Announced practice mode end to players");
}

// Task: Update HUD indicator for all players
public task_update_hud() {
    if (!g_bPracticeMode)
        return;

    set_hudmessage(0, 255, 0, -1.0, 0.02, 0, 0.0, 1.5, 0.0, 0.0, -1);
    ShowSyncHudMsg(0, g_hudSync, "KTP PRACTICE MODE");
}

// Task: Periodic chat reminder about practice mode commands
public task_chat_reminder() {
    if (!g_bPracticeMode)
        return;

    client_print(0, print_chat, "[KTP] Practice mode active. Commands: .grenade, .noclip, .endpractice");
}

// Reset noclip when player dies — must clear BOTH engine state and tracking flag
// so exit_practice_mode doesn't skip this player
public client_death(killer, victim, wpnindex, hitplace, TK) {
    if (g_bPlayerNoclip[victim]) {
        dodx_set_user_noclip(victim, 0);
        g_bPlayerNoclip[victim] = false;
    }
}

public plugin_end() {
    if (g_bPracticeMode) {
        log_amx("[KTPPracticeMode] Map changing while practice mode active - cleanup will occur on new map");
    }
}

public client_disconnected(id) {
    g_bPlayerNoclip[id] = false;
}

// Simple cvar change, no broadcast: new connections see the suffix at once,
// existing players on map change/reconnect. remove_practice_suffix undoes it.
append_practice_suffix() {
    // The base-hostname cache fills at plugin_cfg+1.0s — on a fresh server
    // boot a .practice inside that window would append " - PRACTICE" to an
    // empty base. Read fresh instead of trusting an unpopulated cache.
    if (!g_szBaseHostname[0]) {
        get_cvar_string("hostname", g_szBaseHostname, charsmax(g_szBaseHostname));
        strip_hostname_suffixes(g_szBaseHostname);
    }

    new hostname[128];
    formatex(hostname, charsmax(hostname), "%s - PRACTICE", g_szBaseHostname);
    set_cvar_string("hostname", hostname);
    log_amx("[KTPPracticeMode] Hostname updated: %s", hostname);
}

// Strips only our own suffix: a match started since .practice owns the hostname now.
remove_practice_suffix() {
    new hostname[128];
    get_cvar_string("hostname", hostname, charsmax(hostname));

    new pos = containi(hostname, " - PRACTICE");
    if (pos == -1) {
        log_amx("[KTPPracticeMode] Hostname left as is (no practice suffix): %s", hostname);
        return;
    }

    hostname[pos] = EOS;
    new len = strlen(hostname);
    while (len > 0 && hostname[len - 1] == ' ') {
        hostname[--len] = EOS;
    }

    set_cvar_string("hostname", hostname);
    log_amx("[KTPPracticeMode] Hostname restored to: %s", hostname);
}

// 2 = pickup refused but the slot already held one. -1 = refused with an empty slot.
bool:grenade_given(give_ret) {
    return give_ret == 1 || give_ret == 2;
}

// Writes only below one, so a player holding more keeps them. The count reads
// -1 when unreadable, which is topped up like an empty slot.
top_up_grenade(id, type) {
    if (dodx_get_grenade_ammo(id, type) >= 1)
        return 1;
    return dodx_set_grenade_ammo(id, type, 1);
}

// DoD has only teams 1/2; British play on the Allies side as classes 21-25.
// Same class-range rule as KTPGrenadeLoadout. 0 = not on a team.
player_grenade_type(id) {
    switch (get_user_team(id)) {
        case 2: return DODW_STICKGRENADE;
        case 1: {
            new class = dod_get_user_class(id);
            return (class >= 21 && class <= 25) ? DODW_MILLS_BOMB : DODW_HANDGRENADE;
        }
    }
    return 0;
}

// Strip match state suffixes from hostname to get base name
strip_hostname_suffixes(hostname[]) {
    static const patterns[][] = {
        " - KTP OT - LIVE - OT",      // OT rounds (partial, will match OT1, OT2, etc.)
        " - KTP OT - PENDING",        // fresh explicit-OT sits in PENDING before round 1
        " - KTP OT - PAUSED",         // full match needed: the generic " - PAUSED" tail
                                      // would strip mid-string and leave " - KTP OT"
        " - KTP - LIVE - 1ST HALF",
        " - KTP - LIVE - 2ND HALF",
        " - KTP - PAUSED",
        " - KTP - PENDING",
        " - 12MAN - LIVE - 1ST HALF",
        " - 12MAN - LIVE - 2ND HALF",
        " - 12MAN - PAUSED",
        " - 12MAN - PENDING",
        " - SCRIM - LIVE - 1ST HALF",
        " - SCRIM - LIVE - 2ND HALF",
        " - SCRIM - PAUSED",
        " - SCRIM - PENDING",
        " - DRAFT - LIVE - 1ST HALF",
        " - DRAFT - LIVE - 2ND HALF",
        " - DRAFT - PAUSED",
        " - DRAFT - PENDING",
        " - DRAFT OT - LIVE - OT",
        " - DRAFT OT - PENDING",
        " - DRAFT OT - PAUSED",
        " - MATCH - LIVE",            // default typeStr fallback ("MATCH")
        " - MATCH - PENDING",
        " - MATCH - PAUSED",
        " - KTP Match In Progress",   // Legacy format
        " - Match in Progress",
        " - LIVE",
        " - PAUSED",
        " - PENDING",
        " - PRE-MATCH",
        " - WARMUP",
        " - PRACTICE"
    };

    for (new i = 0; i < sizeof(patterns); i++) {
        new pos = containi(hostname, patterns[i]);
        if (pos != -1) {
            hostname[pos] = EOS;
            break;
        }
    }

    // Trim trailing spaces
    new len = strlen(hostname);
    while (len > 0 && hostname[len - 1] == ' ') {
        hostname[--len] = EOS;
    }
}
