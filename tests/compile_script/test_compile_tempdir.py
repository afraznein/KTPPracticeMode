"""Two compile.sh runs at once must each bake their own build stamp.

Runs the real compile script against a fake KTPAMXX whose `amxxpc` sleeps before
copying `include/build_info.inc` into the artifact. A shared
temp dir lets the second run wipe and rewrite the first run's stamp in that window.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import time
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]

# (compile script, plugin source name) pairs for this repo.
SCRIPTS = [("compile.sh", "KTPPracticeMode")]

FAKE_AMXXPC = """#!/bin/bash
# args: <src.sma> -i./include -o<out>
out="${3#-o}"
sleep 1.5
cp include/build_info.inc "$out"
"""

pytestmark = pytest.mark.skipif(
    os.name == "nt" or shutil.which("bash") is None, reason="needs a POSIX bash"
)


def _fake_ktpamxx(root: Path) -> Path:
    scripting = root / "obj-linux/packages/base/addons/ktpamx/scripting"
    scripting.mkdir(parents=True)
    amxxpc = scripting / "amxxpc"
    amxxpc.write_text(FAKE_AMXXPC, newline="\n")
    amxxpc.chmod(0o755)
    (scripting / "amxxpc32.so").write_bytes(b"")
    inc = root / "plugins/include"
    inc.mkdir(parents=True)
    (inc / "amxmodx.inc").write_text("", newline="\n")
    return root


def _copy_repo(dst: Path, script: str, plugin: str) -> Path:
    dst.mkdir(parents=True)
    shutil.copy2(REPO_ROOT / script, dst / script)
    shutil.copy2(REPO_ROOT / f"{plugin}.sma", dst / f"{plugin}.sma")
    shutil.copytree(REPO_ROOT / "include", dst / "include")
    return dst


@pytest.mark.parametrize("script,plugin", SCRIPTS)
def test_concurrent_builds_keep_their_own_stamp(tmp_path, script, plugin):
    ktpamxx = _fake_ktpamxx(tmp_path / "KTPAMXX")
    tmpdir = tmp_path / "tmp"
    tmpdir.mkdir()
    procs = []
    for name in ("aaaaaaa", "bbbbbbb"):
        repo = _copy_repo(tmp_path / f"repo-{name}", script, plugin)
        env = dict(
            os.environ,
            KTPAMXX_ROOT=str(ktpamxx),
            KTP_NO_STAGE="1",
            KTP_BUILD_SHA_OVERRIDE=name,
            KTP_BUILD_TIME_OVERRIDE="2026-12-02T00:00Z",
            TMPDIR=str(tmpdir),
        )
        procs.append((name, repo, subprocess.Popen(
            ["bash", str(repo / script)], env=env, cwd=repo,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )))
        time.sleep(0.5)

    for name, repo, proc in procs:
        out, _ = proc.communicate(timeout=60)
        assert "[KTP-BUILD] OK" in out, out
        stamp = (repo / "compiled" / f"{plugin}.amxx").read_text()
        assert f'KTP_BUILD_SHA "{name}' in stamp, (name, stamp)

    # Each run removes its own private dir on exit.
    assert list(tmpdir.iterdir()) == []
