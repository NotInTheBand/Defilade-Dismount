#!/usr/bin/env python3
"""Runs every check of this repository: python3 dev/check.py [--only part of a name] [--list]

It needs Python 3 and Godot 4.7.1, as "godot" or in the variable GODOT. Nothing here touches a real game. The exit code is
0 only if everything passed, and a mistake inside a script counts, even if the check itself says that all is well. What
passes here worked with a made-up game, which says little about the real one."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HOME = Path(__file__).resolve().parent.parent
MOD = HOME / "dismount"
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "godot"
WRONG = re.compile(r"SCRIPT ERROR|Parse Error|Failed to load script|SHADER ERROR|^\s*(BAD|WRONG)\b", re.M)
FOR_PLAYERS = ["README.md", "README-players.txt", "CHANGELOG.md", "dismount/mod.json", "dismount/text/en.json"]
LIMIT = 300        # seconds for one check


def files():
    """What is in the repository, and above all in the folder that players get."""
    bad = []
    for path in HOME.rglob("*.json"):
        if not {".git", ".godot", "build"} & set(path.relative_to(HOME).parts):
            try:
                json.loads(path.read_text("utf-8"))
            except ValueError as why:
                bad.append(f"{path.relative_to(HOME)}: {why}")
    for path in sorted(MOD.rglob("*.gd")):
        for number, line in enumerate(path.read_text("utf-8").splitlines(), 1):
            code = line.split("#")[0]
            at = f"{path.relative_to(HOME)}:{number}"
            if re.match(r"\s*class_name\b", code) or re.search(r"\bpreload\(", code):
                bad.append(f"{at}: DefiladeSE loads scripts from text, so no class_name and no preload.")
            if re.search(r"\bis (Object|Node\w*|RefCounted)\b.*is_instance_valid", code):
                bad.append(f"{at}: ask is_instance_valid first. With a deleted object, `is` ends the function silently.")
            if re.search(r"\bOS\.(execute|create_process|shell_open|kill)\b|\bHTTP(Client|Request)\b", code):
                bad.append(f"{at}: the mod starts no programs and doesn't go online.")
    for name in FOR_PLAYERS:
        if (HOME / name).exists() and "\u2014" in (HOME / name).read_text("utf-8"):
            bad.append(f"{name}: a dash as long as an m. Players' texts go without.")
    return bad


def every_check():
    """Name, command, and whether it needs a screen (one that isn't there is enough)."""
    stand_in = ["--no-header", "--path", str(HOME / "dev/stand_in"), "--script"]
    out = [("files", files, False), ("download", [sys.executable, str(HOME / "pack.py"), "--look"], False)]
    for path in sorted((HOME / "dev/tests").glob("*.gd")):
        out.append((path.stem, [GODOT, "--headless", *stand_in, str(path)], False))
    if (HOME / "dev/window/project.godot").exists():
        out.append(("window", [GODOT, "--no-header", "--path", str(HOME / "dev/window"), "--", "--try"], True))
    return out


def run(check):
    name, what, screen = check
    if callable(what):
        bad = what()
        return name, not bad, "\n".join(bad)
    if screen and not os.environ.get("DISPLAY"):
        what = ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24", *what]
    with tempfile.TemporaryDirectory() as own:
        try:
            done = subprocess.run(what, capture_output=True, text=True, errors="replace", timeout=LIMIT, cwd=HOME,
                                  env={**os.environ, "XDG_DATA_HOME": own, "XDG_CONFIG_HOME": own})
        except subprocess.TimeoutExpired:
            return name, False, f"Not done after {LIMIT} seconds."
        except FileNotFoundError as why:
            return name, False, str(why)
    said = done.stdout + done.stderr
    return name, done.returncode == 0 and not WRONG.search(said), said


def main():
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
    checks = [c for c in every_check() if only in c[0]]
    if "--list" in sys.argv:
        print("\n".join(c[0] for c in checks))
        return
    failed = 0
    with ThreadPoolExecutor(min(4, os.cpu_count() or 1)) as pool:
        for name, good, said in pool.map(run, checks):
            print(f"{'ok    ' if good else 'FAILED'}  {name}", flush=True)
            if not good:
                failed += 1
                print("    " + "\n    ".join(said.strip().splitlines()[-60:]))
    print(f"{len(checks) - failed} of {len(checks)} passed.")
    sys.exit(1 if failed or not checks else 0)


main()
