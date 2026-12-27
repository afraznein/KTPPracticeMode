"""Source contract for exit_practice_mode and the timelimit it restores.

No Pawn runtime exists off a game server, so these read the .sma. The
behavioural check is the test-mode `amx_ktp_prac_test_exit_timelimit`
command, which a Tier 2 run can call over rcon.
"""
from __future__ import annotations

import re
from pathlib import Path

SMA = (Path(__file__).resolve().parents[2] / "KTPPracticeMode.sma").read_text(encoding="utf-8")


def _function_body(signature: str) -> str:
    start = SMA.index(signature)
    open_brace = SMA.index("{", start)
    depth = 0
    for i in range(open_brace, len(SMA)):
        if SMA[i] == "{":
            depth += 1
        elif SMA[i] == "}":
            depth -= 1
            if depth == 0:
                return SMA[open_brace:i + 1]
    raise AssertionError(f"unterminated body for {signature}")


def _strip_comments(code: str) -> str:
    code = re.sub(r"/\*.*?\*/", "", code, flags=re.S)
    return re.sub(r"//[^\n]*", "", code)


EXIT = _strip_comments(_function_body("exit_practice_mode(id, PracExitReason:reason)"))
MAPCHANGE_INIT = _strip_comments(_function_body("public plugin_init()"))
RESTORE = _strip_comments(_function_body("restore_timelimit() {"))
FINISH = _strip_comments(_function_body("finish_match_handoff(const why[])"))
WATCH = _strip_comments(_function_body("public task_watch_handoff()"))
WENT_LIVE = _strip_comments(_function_body("public ktp_match_start(const matchId[], const map[], MatchType:matchType, half)"))
ENTER = _strip_comments(_function_body("bool:enter_practice_mode(id)"))
PRACTICE_CMD = _strip_comments(_function_body("public cmd_practice(id)"))
APPEND_SUFFIX = _strip_comments(_function_body("append_practice_suffix() {"))
REMOVE_SUFFIX = _strip_comments(_function_body("remove_practice_suffix() {"))
MAPCHANGE_HOSTNAME = _strip_comments(_function_body("public task_restore_hostname_after_mapchange()"))


def _guarded_block(body: str, needle: str) -> str:
    """Return the text from the nearest preceding `if (` to the needle."""
    pos = body.index(needle)
    guard = body.rfind("if (", 0, pos)
    assert guard != -1, f"{needle} is not under any if"
    return body[guard:pos]


def _match_branch_and_else(body: str) -> tuple[str, str]:
    m = re.search(r"if \(reason == PRAC_EXIT_MATCH\) \{", body)
    assert m, "exit_practice_mode must branch on PRAC_EXIT_MATCH for the timelimit"
    depth, i = 0, m.end() - 1
    while True:
        if body[i] == "{":
            depth += 1
        elif body[i] == "}":
            depth -= 1
            if depth == 0:
                break
        i += 1
    match_branch = body[m.end():i]
    rest = body[i + 1:]
    els = re.match(r"\s*else\s*\{(.*?)\}", rest, re.S)
    assert els, "the non-match exits need an else branch"
    return match_branch, els.group(1)


def test_timelimit_write_is_skipped_on_match_exit():
    assert '"mp_timelimit"' not in EXIT, "exit_practice_mode must not write mp_timelimit itself"
    match_branch, other = _match_branch_and_else(EXIT)
    assert "restore_timelimit()" not in match_branch
    assert "restore_timelimit()" in other


def test_non_match_exit_restores_through_the_grace_rule():
    m = re.search(r"new Float:restore = exit_timelimit\(\s*g_fPreviousTimelimit,\s*get_gametime\(\)\s*/\s*60\.0,"
                  r"\s*get_pcvar_float\(g_pCvarExitGrace\)\s*\)", RESTORE)
    assert m, "the restore must use exit_timelimit(saved, map age in minutes, grace cvar)"
    assert 'set_cvar_float("mp_timelimit", restore)' in RESTORE
    assert re.search(r"if \(g_fPreviousTimelimit < 0\.0\)\s*return;", RESTORE)


def test_match_exit_arms_the_handoff_watch():
    match_branch, _ = _match_branch_and_else(EXIT)
    assert "g_bAwaitingMatchLive = true" in match_branch
    assert re.search(r'set_task\(HANDOFF_CHECK_INTERVAL, "task_watch_handoff", TASK_WATCH_HANDOFF\)', match_branch)
    assert "g_fPreviousTimelimit >= 0.0" in match_branch


def test_match_that_never_went_live_gets_the_same_restore():
    # Still active: re-arm and wait. Gone without going live: restore.
    active = WATCH.index("is_match_active()")
    rearm = WATCH.index('set_task(HANDOFF_CHECK_INTERVAL, "task_watch_handoff"')
    finish = WATCH.index("finish_match_handoff(")
    assert active < rearm < finish
    assert "remove_task" not in WATCH, "the one-shot must not remove itself from its own callback"
    assert "remove_task" not in FINISH, "task_watch_handoff calls this; removal belongs to the other callers"
    assert "g_bAwaitingMatchLive = false" in FINISH
    assert "restore_timelimit()" in FINISH


def test_going_live_hands_the_timelimit_to_matchhandler():
    assert "g_bAwaitingMatchLive = false" in WENT_LIVE
    assert "remove_task(TASK_WATCH_HANDOFF)" in WENT_LIVE
    assert "restore_timelimit" not in WENT_LIVE
    assert "mp_timelimit\"" not in WENT_LIVE


def test_reentering_practice_settles_a_pending_handoff_before_saving():
    settle = ENTER.index("finish_match_handoff(")
    save = ENTER.index('g_fPreviousTimelimit = get_cvar_float("mp_timelimit")')
    assert settle < save, "the pending restore must run before .practice saves the current (99) limit"
    assert "remove_task(TASK_WATCH_HANDOFF)" in ENTER


def test_map_load_clears_the_handoff():
    assert "g_bAwaitingMatchLive = false" in MAPCHANGE_INIT


def test_hostname_write_is_skipped_on_match_exit():
    assert EXIT.count("remove_practice_suffix()") == 1
    guard = _guarded_block(EXIT, "remove_practice_suffix()")
    assert "reason != PRAC_EXIT_MATCH" in guard, guard


def test_exit_never_writes_the_cached_base_name():
    # A match started since .practice may own the hostname; the cache would wipe its suffix.
    assert "append_practice_suffix()" not in EXIT
    assert "g_szBaseHostname" not in EXIT
    assert "set_cvar_string" not in EXIT


def test_only_entering_practice_appends_the_suffix():
    code = _strip_comments(SMA)
    assert code.count("append_practice_suffix()") == 2, "one definition and one call"
    assert "append_practice_suffix()" in ENTER
    writes = re.findall(r"formatex\(hostname, charsmax\(hostname\), ([^)]*)\)", APPEND_SUFFIX)
    assert writes == ['"%s - PRACTICE", g_szBaseHostname']
    assert "copy(hostname" not in APPEND_SUFFIX


def test_suffix_removal_leaves_a_foreign_hostname_alone():
    body = REMOVE_SUFFIX
    assert 'get_cvar_string("hostname"' in body
    check = body.index('containi(hostname, " - PRACTICE")')
    bail = re.search(r"if \(pos == -1\) \{[^}]*return;", body)
    assert bail, "no early return when the practice suffix is absent"
    write = body.index('set_cvar_string("hostname", hostname)')
    assert check < bail.start() < write
    assert "g_szBaseHostname" not in body


def test_map_change_cleanup_removes_only_the_practice_suffix():
    assert "remove_practice_suffix()" in MAPCHANGE_HOSTNAME
    assert "set_cvar_string" not in MAPCHANGE_HOSTNAME


def test_cheats_and_noclip_reset_on_every_exit():
    cheats = EXIT.index('set_cvar_num("sv_cheats", 0)')
    preceding_if = EXIT.rfind("if (", 0, cheats)
    # The only if before it is the timelimit one, whose block closes first.
    assert EXIT.rfind("}", preceding_if, cheats) != -1
    assert "dodx_set_user_noclip(i, 0)" in EXIT
    assert "g_bPlayerNoclip[i] = false" in EXIT


def test_exit_clears_god_and_notarget_for_every_connected_player():
    loop = EXIT[EXIT.index("for (new i = 1; i <= get_maxplayers(); i++)"):]
    loop = loop[:loop.index("g_bPlayerNoclip[i] = false")]
    call = loop.index("dodx_clear_user_cheat_flags(i)")
    guard = loop.rfind("if (", 0, call)
    assert guard != -1
    condition = loop[guard:loop.index("{", guard)]
    assert "is_user_connected(i)" in condition
    assert "is_user_alive" not in condition, "a dead player can hold god mode too"


def test_grace_cvar_registered_with_five_minute_default():
    assert re.search(r'g_pCvarExitGrace\s*=\s*register_cvar\("ktp_prac_exit_grace",\s*"5"\)', SMA)


def test_exit_timelimit_keeps_zero_and_takes_the_larger_value():
    body = _strip_comments(_function_body("Float:exit_timelimit(Float:saved, Float:mapAgeMin, Float:graceMin)"))
    assert re.search(r"if \(saved <= 0\.0\)\s*return saved;", body), "0 (no timelimit) must come back unchanged"
    assert re.search(r"if \(graceMin < 0\.0\)\s*graceMin = 0\.0;", body)
    assert re.search(r"if \(saved >= shortest\)\s*return saved;", body)
    assert "floatround(shortest, floatround_ceil)" in body


def test_map_change_cleanup_still_restores_the_saved_value():
    # A new map is young, so the saved value cannot overrun it.
    assert 'set_cvar_float("mp_timelimit", g_fPreviousTimelimit)' in MAPCHANGE_INIT


def test_practice_command_goes_through_the_shared_enter_path():
    assert "enter_practice_mode(id)" in PRACTICE_CMD
    assert "g_bPracticeMode = true" in ENTER


def test_test_mode_enter_and_exit_run_the_real_paths():
    enter = _strip_comments(_function_body("public cmd_test_enter(id, level, cid)"))
    leave = _strip_comments(_function_body("public cmd_test_exit(id, level, cid)"))
    assert "cmd_access(id, level, cid" in enter and "cmd_access(id, level, cid" in leave
    assert "enter_practice_mode(id)" in enter
    assert "exit_practice_mode(id, reason)" in leave
    assert re.search(r"if \(!g_bPracticeMode\) \{[^}]*return PLUGIN_HANDLED;", leave), (
        "exiting when not in practice would restore a timelimit that was never saved for this session")
    for name in ("cmd_test_enter", "cmd_test_exit"):
        m = re.search(rf"public {name}\(", SMA)
        opening = SMA.rfind("#if defined KTP_TEST_MODE", 0, m.start())
        closing = SMA.rfind("#endif", 0, m.start())
        assert opening > closing, f"{name} must sit inside a KTP_TEST_MODE block"
    reg = re.search(r"#if defined KTP_TEST_MODE(.*?)#endif", SMA[SMA.index("public plugin_init()"):], re.S).group(1)
    assert "amx_ktp_prac_test_enter" in reg and "amx_ktp_prac_test_exit" in reg


def test_test_mode_command_is_compiled_out_of_production():
    block = re.search(r"#if defined KTP_TEST_MODE(.*?)#endif", SMA[SMA.index("public plugin_init()"):], re.S)
    assert block and "amx_ktp_prac_test_exit_timelimit" in block.group(1)
    for m in re.finditer(r"public cmd_test_exit_timelimit", SMA):
        opening = SMA.rfind("#if defined KTP_TEST_MODE", 0, m.start())
        closing = SMA.rfind("#endif", 0, m.start())
        assert opening > closing, "cmd_test_exit_timelimit must sit inside a KTP_TEST_MODE block"


def test_test_build_reports_a_marked_version():
    m = re.search(r'#if defined KTP_TEST_MODE\n#define PLUGIN_VERSION "([^"]+)"\n#else\n'
                  r'#define PLUGIN_VERSION "([^"]+)"\n#endif', SMA)
    assert m, "PLUGIN_VERSION is not split on KTP_TEST_MODE"
    assert m.group(1) == m.group(2) + "+test"
    assert len(re.findall(r'^#define PLUGIN_VERSION ', SMA, re.M)) == 2
