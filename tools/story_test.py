#!/usr/bin/env python3
"""Tests a mod's story.json without the games (tests/<game>/story/test.gd): some seconds, and no disc.

  tools/story_test.py --godot <Godot 4.7 or newer> [--game holyland]"""
import argparse
import os
import shutil
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAMES = ("holyland", "zeptar")
NOT_IN_GAME = shutil.ignore_patterns("editing")
TIMEOUT_S = 60


def run(godot: str, game: str) -> tuple[bool, str]:
    """Whether the game's test passed, and what it said"""
    with tempfile.TemporaryDirectory(prefix=f"{game}_story_test_") as folder:
        project = Path(folder) / "project"
        for part in (f"addons/verdot/{game}/api", f"addons/verdot/{game}/content", "addons/verdot/story"):
            if (ROOT / "godot" / part).is_dir():
                shutil.copytree(ROOT / "godot" / part, project / part, ignore=NOT_IN_GAME)
        shutil.copy(ROOT / f"tests/{game}/story/test.gd", project / "test.gd")
        (project / "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="Story Test"\n')
        env = os.environ | {f"XDG_{kind}_HOME": str(Path(folder) / kind.lower()) for kind in ("CONFIG", "DATA", "CACHE")}
        said = ""
        for options in (["--import"], ["--script", "res://test.gd"]):  # (the first lists the API's classes)
            done = subprocess.run([godot, "--headless", "--path", str(project), *options], env=env, text=True, errors="replace",
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=TIMEOUT_S)
            said = done.stdout
            if options[0] == "--script" and (done.returncode != 0 or "SCRIPT ERROR" in said or "leaked" in said):
                return False, said
    return True, next((line for line in said.splitlines() if line.endswith(" failed")), said)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--game", choices=GAMES, action="append", help="only this one's")
    args = parser.parse_args()
    games = args.game or GAMES
    with ThreadPoolExecutor() as pool:
        results = list(pool.map(lambda game: run(args.godot, game), games))
    for game, (ok, said) in zip(games, results):
        print(f"{'ok  ' if ok else 'FAIL'} {game}: {said}")
    return 0 if all(ok for ok, _ in results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
