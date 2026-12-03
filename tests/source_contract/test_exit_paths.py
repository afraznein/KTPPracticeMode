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


def _guarded_block(body: str, needle: str) -> str:
    """Return the text from the nearest preceding `if (` to the needle."""
    pos = body.index(needle)
    guard = body.rfind("if (", 0, pos)
    assert guard != -1, f"{needle} is not under any if"
    return body[guard:pos]


def test_timelimit_write_is_skipped_on_match_exit():
    assert EXIT.count('"mp_timelimit"') == 1
    guard = _guarded_block(EXIT, 'set_cvar_float("mp_timelimit"')
    assert "reason != PRAC_EXIT_MATCH" in guard, guard
    assert "g_fPreviousTimelimit >= 0.0" in guard, guard


def test_non_match_exit_restores_through_the_grace_rule():
    m = re.search(r"new Float:restore = exit_timelimit\(\s*g_fPreviousTimelimit,\s*get_gametime\(\)\s*/\s*60\.0,"
                  r"\s*get_pcvar_float\(g_pCvarExitGrace\)\s*\)", EXIT)
    assert m, "the exit must restore exit_timelimit(saved, map age in minutes, grace cvar)"
    assert 'set_cvar_float("mp_timelimit", restore)' in EXIT


def test_hostname_write_is_skipped_on_match_exit():
    assert EXIT.count("update_hostname()") == 1
    guard = _guarded_block(EXIT, "update_hostname()")
    assert "reason != PRAC_EXIT_MATCH" in guard, guard


def test_cheats_and_noclip_reset_on_every_exit():
    cheats = EXIT.index('set_cvar_num("sv_cheats", 0)')
    preceding_if = EXIT.rfind("if (", 0, cheats)
    # The only if before it is the timelimit one, whose block closes first.
    assert EXIT.rfind("}", preceding_if, cheats) != -1
    assert "dodx_set_user_noclip(i, 0)" in EXIT
    assert "g_bPlayerNoclip[i] = false" in EXIT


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


def test_test_mode_command_is_compiled_out_of_production():
    block = re.search(r"#if defined KTP_TEST_MODE(.*?)#endif", SMA[SMA.index("public plugin_init()"):], re.S)
    assert block and "amx_ktp_prac_test_exit_timelimit" in block.group(1)
    for m in re.finditer(r"public cmd_test_exit_timelimit", SMA):
        opening = SMA.rfind("#if defined KTP_TEST_MODE", 0, m.start())
        closing = SMA.rfind("#endif", 0, m.start())
        assert opening > closing, "cmd_test_exit_timelimit must sit inside a KTP_TEST_MODE block"
