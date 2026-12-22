#!/usr/bin/env python3
"""Tests Verdot's Zeptar side in Godot itself, without a window: opens areas, changes one, saves, opens it again and plays
it (tests/zeptar/editor/test.gd). Works on a copy in a temporary folder with Godot settings of its own.

  tools/zeptar_editor_test.py --godot <Godot 4.7 or newer> --zeptar <zeptar> --disc <image.cue> [--areas 17,1]"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TIMEOUT_S = 90
PLUGIN = '"res://addons/verdot/plugin.cfg"'


def copy_project(to: Path) -> None:
    shutil.copytree(ROOT / "godot", to, ignore=shutil.ignore_patterns(".godot", ".gdignore", ".holyland", ".zeptar", "maps", "my_maps", "mods"))
    shutil.copytree(ROOT / "tests/zeptar/editor", to / "addons/verdot_test")
    project = to / "project.godot"
    text = project.read_text()
    assert PLUGIN in text
    project.write_text(text.replace(PLUGIN, PLUGIN + ', "res://addons/verdot_test/plugin.cfg"') + '\n[verdot]\n\ngame="zeptar"\n')


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--zeptar", required=True)
    parser.add_argument("--disc", required=True)
    parser.add_argument("--areas", default="17,1")
    parser.add_argument("--keep", help="a folder for the mod the test made, to try in the game (--mods)")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="zeptar_editor_test_") as folder:
        work = Path(folder)
        copy_project(work / "project")
        env = dict(os.environ, TEST_ZEPTAR=str(Path(args.zeptar).resolve()), TEST_DISC=str(Path(args.disc).resolve()),
                   TEST_AREAS=args.areas, XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
                   XDG_CACHE_HOME=str(work / "cache"))
        log = work / "godot.log"
        with log.open("w") as out:
            godot = subprocess.Popen([args.godot, "--headless", "--editor", "--path", str(work / "project")], env=env,
                                     stdout=out, stderr=subprocess.STDOUT)
            end = time.monotonic() + TIMEOUT_S
            while godot.poll() is None and time.monotonic() < end and "SCRIPT ERROR" not in log.read_text(errors="replace"):
                time.sleep(0.2)
            if godot.poll() is None:  # (a script error stops the test before it can quit)
                time.sleep(1)  # the rest of the message
                godot.kill()
            result = godot.wait()
        text = log.read_text(errors="replace")
        if args.keep and (work / "project/mods").is_dir():
            shutil.copytree(work / "project/mods", args.keep, dirs_exist_ok=True)
    print("\n".join(line for line in text.splitlines() if line.strip() and "%" not in line and "DONE" not in line))
    if "SCRIPT ERROR" in text:
        print("FAIL: errors in the scripts")
        return 1
    if result < 0:
        print(f"FAIL: not done in {TIMEOUT_S} seconds, or it crashed (signal {-result})")
        return 1
    return result


if __name__ == "__main__":
    sys.exit(main())
