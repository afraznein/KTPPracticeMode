"""Source contract for the grenade and noclip commands.

No Pawn runtime exists off a game server, so these read the .sma.
"""
from __future__ import annotations

import re

from .test_exit_paths import _function_body, _strip_comments

GIVEN = _strip_comments(_function_body("bool:grenade_given(give_ret)"))
TOP_UP = _strip_comments(_function_body("top_up_grenade(id, type)"))
REFILL = _strip_comments(_function_body("public dod_grenade_explosion(id, Float:pos[3], wpnid)"))
GRENADE_CMD = _strip_comments(_function_body("public cmd_grenade(id)"))
NOCLIP_CMD = _strip_comments(_function_body("public cmd_noclip(id)"))


def test_only_a_pickup_or_an_already_held_slot_counts_as_given():
    assert re.search(r"return give_ret == 1 \|\| give_ret == 2;", GIVEN), GIVEN


def test_top_up_reads_the_count_and_writes_only_below_one():
    read = re.search(r"if \(dodx_get_grenade_ammo\(id, type\) >= 1\)\s*return 1;", TOP_UP)
    assert read, "a player already holding one or more must not be written down"
    write = TOP_UP.index("dodx_set_grenade_ammo(id, type, 1)")
    assert read.start() < write


def test_both_paths_write_ammo_only_through_the_top_up():
    for body in (REFILL, GRENADE_CMD):
        assert "dodx_set_grenade_ammo" not in body
        assert "top_up_grenade(id," in body


def test_both_paths_judge_the_give_through_grenade_given():
    assert re.search(r"if \(!grenade_given\(give_ret\) \|\| !setammo_ret\)", REFILL), \
        "a -1 refusal must reach the refill FAILED log"
    assert re.search(r"granted = \(grenade_given\(give_ret\) && setammo_ret != 0\)", GRENADE_CMD)
    assert "give_ret != 0" not in GRENADE_CMD


def test_noclip_toggles_from_the_movetype_not_the_flag():
    read = NOCLIP_CMD.index("dodx_get_user_movetype(id)")
    toggle = re.search(
        r"g_bPlayerNoclip\[id\] = \(movetype == -1\) \? !g_bPlayerNoclip\[id\] : \(movetype != PRAC_MOVETYPE_NOCLIP\);",
        NOCLIP_CMD)
    assert toggle, NOCLIP_CMD
    assert read < toggle.start() < NOCLIP_CMD.index("dodx_set_user_noclip(id, 1)")
    from .test_exit_paths import SMA
    assert re.search(r"#define PRAC_MOVETYPE_NOCLIP 8\b", SMA)
