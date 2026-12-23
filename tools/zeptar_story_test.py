#!/usr/bin/env python3
"""Tests a Zeptar mod's story.json without the game (tests/zeptar/story/test.gd): some seconds, and no disc.

  tools/zeptar_story_test.py --godot <Godot 4.7 or newer>"""
import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "addons/verdot/zeptar/api"
TIMEOUT_S = 60


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="zeptar_story_test_") as folder:
        project = Path(folder) / "project"
        shutil.copytree(ROOT / "godot" / API, project / API)
        shutil.copy(ROOT / "tests/zeptar/story/test.gd", project / "test.gd")
        (project / "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="Story Test"\n')
        env = os.environ | {f"XDG_{kind}_HOME": str(Path(folder) / kind.lower()) for kind in ("CONFIG", "DATA", "CACHE")}
        said = ""
        for options in (["--import"], ["--script", "res://test.gd"]):  # (the first lists the API's classes)
            done = subprocess.run([args.godot, "--headless", "--path", str(project), *options], env=env, text=True, errors="replace",
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUT_S)
            said = done.stdout
            if done.returncode != 0 or "SCRIPT ERROR" in said:
                print(said)
                print("FAIL")
                return 1
    print(said.strip().splitlines()[-1])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
