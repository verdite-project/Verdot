#!/usr/bin/env python3
"""Tests that a Verdot project is for one game: a new one asks, an older one is Holyland's, a chosen one stays so.
Needs no game and no disc. Each case is a copy of the project in a temporary folder with Godot settings of its own.

  tools/project_kinds_test.py --godot <Godot 4.7 or newer>"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TIMEOUT_S = 45
PLUGIN = '"res://addons/verdot/plugin.cfg"'


def new(project: Path) -> None:
    pass


def older(project: Path) -> None:
    (project / "mods/my-mod").mkdir(parents=True)
    (project / "mods/my-mod/mod.json").write_text('{"name": "Older"}\n')


def zeptars(project: Path) -> None:
    with (project / "project.godot").open("a") as file:
        file.write('\n[verdot]\n\ngame="zeptar"\n')


# name: what is in the project, the game it is to have, the button to press
CASES = {
    "new, made Holyland's": (new, "holyland", "holyland"),
    "new, made Zeptar's": (new, "zeptar", "zeptar"),
    "older, with a mod": (older, "holyland", ""),
    "Zeptar's, opened again": (zeptars, "zeptar", ""),
}


def run(godot: str, prepare, game: str, choose: str) -> tuple[bool, str]:
    with tempfile.TemporaryDirectory(prefix="project_kinds_test_") as folder:
        work = Path(folder)
        project = work / "project"
        shutil.copytree(ROOT / "godot", project, ignore=shutil.ignore_patterns(".godot", ".gdignore", "mods", "maps", "my_maps"))
        shutil.copytree(ROOT / "tests/project_kinds", project / "addons/kinds_test")
        settings = project / "project.godot"
        settings.write_text(settings.read_text().replace(PLUGIN, PLUGIN + ', "res://addons/kinds_test/plugin.cfg"'))
        prepare(project)
        env = dict(os.environ, TEST_GAME=game, TEST_CHOOSE=choose, KF4_DATA_DIR=str(work / "none"),
                   XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"), XDG_CACHE_HOME=str(work / "cache"))
        try:
            done = subprocess.run([godot, "--headless", "--editor", "--path", str(project)], env=env, timeout=TIMEOUT_S,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        except subprocess.TimeoutExpired as late:
            return False, f"{(late.stdout or b'').decode(errors='replace')}\nnot done in {TIMEOUT_S} seconds"
    return done.returncode == 0 and "SCRIPT ERROR" not in done.stdout, done.stdout


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    failed = 0
    # (two at a time: each has a folder of its own, and a Godot importing takes over 500 MB)
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda case: run(args.godot, *case), CASES.values()))
    for name, (ok, log) in zip(CASES, results):
        failed += not ok
        print(f"{'ok  ' if ok else 'FAIL'} {name}")
        if not ok:
            # (Godot's progress lines say nothing here)
            print("\n".join(line for line in log.splitlines() if "%" not in line and "DONE" not in line and line.strip()))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
