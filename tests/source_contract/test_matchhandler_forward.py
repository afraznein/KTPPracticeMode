"""ktp_match_start must be checked against KTPMatchHandler's header.

A handler whose parameters drift from the forward still compiles when the forward is
not declared, and the hand-off watcher then never hears that a match went live. With
the header included, amxxpc rejects a reordered, inserted or removed parameter. It
accepts one appended upstream, which only the CI header comparison reports.
"""
from __future__ import annotations

import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SMA = (REPO_ROOT / "KTPPracticeMode.sma").read_text(encoding="utf-8")
HEADER = (REPO_ROOT / "include" / "ktp_matchhandler.inc").read_text(encoding="utf-8")


def _params(kind: str, name: str, text: str) -> str:
    m = re.search(rf"^{kind} {name}\(([^)]*)\)", text, re.M)
    assert m, f"no {kind} {name}"
    return " ".join(m.group(1).split())


def test_header_is_included_after_the_matchtype_enum():
    include = re.search(r"^#include <ktp_matchhandler>$", SMA, re.M)
    assert include, "the forward is not declared, so its signature is unchecked"
    assert SMA.index("enum MatchType {") < include.start()


def test_every_matchhandler_forward_handled_here_matches_the_header():
    forwards = re.findall(r"^forward (\w+)\(", HEADER, re.M)
    handled = [f for f in forwards if re.search(rf"^public {f}\(", SMA, re.M)]
    assert "ktp_match_start" in handled
    for name in handled:
        assert _params("public", name, SMA) == _params("forward", name, HEADER), name
