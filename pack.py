#!/usr/bin/env python3
"""Makes the download in build/: python3 pack.py [folder]. With --look it only checks what would go in.

It needs only Python 3 and publishes nothing. The same files always give the same zip, byte for byte, so anybody can
check that a download was made from this repository."""
import hashlib
import json
import struct
import sys
import zipfile
from pathlib import Path

HOME = Path(__file__).resolve().parent
MOD = HOME / "dismount"
KINDS = {".gd", ".json", ".png"}
LARGEST_DRAWING = 400_000      # bytes; most have less than half of that


def size_of(png):
    if png[:8] != b"\x89PNG\r\n\x1a\n" or png[12:16] != b"IHDR":
        return None
    return list(struct.unpack(">II", png[16:24]))


def wrong_drawings(files):
    """A drawing without its seats, or seats without a drawing, would show a player an empty vehicle."""
    wrong = []
    looks = {Path(n).stem for n in files if n.startswith("vehicles/") and n.endswith(".json")}
    for name, data in files.items():
        if not name.startswith("vehicles/") or not name.endswith(".png"):
            continue
        look = Path(name).stem
        if look.removesuffix("_top") not in looks:
            wrong.append(f"{name} has no .json with its seats.")
        if len(data) > LARGEST_DRAWING:
            wrong.append(f"{name} has {len(data) // 1000} KB.")
    for look in sorted(looks):
        about = json.loads(files[f"vehicles/{look}.json"])
        for name in (f"vehicles/{look}.png", f"vehicles/{look}_top.png"):
            if name in files and size_of(files[name]) != about["size"]:
                wrong.append(f"{name} is {size_of(files[name])}, its .json says {about['size']}.")
        if f"vehicles/{look}.png" not in files:
            wrong.append(f"vehicles/{look}.json has no drawing.")
    return wrong


def the_mod():
    """What players get: the version and {name inside of the mod's folder: bytes}."""
    about = json.loads((MOD / "mod.json").read_text("utf-8"))
    wrong, files = [], {}
    if about["id"] != MOD.name:
        wrong.append("The id in mod.json has to match the name of the mod's folder.")
    for path in sorted(MOD.rglob("*")):
        name = path.relative_to(MOD).as_posix()
        if path.is_symlink():
            wrong.append(f"{name} is a link. Links don't belong into the mod.")
        elif path.is_file() and path.suffix not in (".uid", ".import"):
            if path.suffix not in KINDS and name != "LICENSE":
                wrong.append(f"{name} doesn't belong into the mod.")
            files[name] = path.read_bytes()
    if files.get("LICENSE") != (HOME / "LICENSE").read_bytes():
        wrong.append("dismount/LICENSE has to be a copy of LICENSE.")
    wrong += wrong_drawings(files)
    text = (HOME / "README-players.txt").read_text("utf-8")
    for name in ("README-players.txt", "CHANGELOG.md"):
        if about["version"] not in (HOME / name).read_text("utf-8"):
            wrong.append(f"{name} doesn't name the version {about['version']}.")
    if wrong:
        sys.exit("Not packed:\n- " + "\n- ".join(wrong))
    files["README.txt"] = text.replace("\n", "\r\n").encode()
    return about["version"], files


def main():
    version, files = the_mod()
    if "--look" in sys.argv:
        print(f"Dismount {version}: {len(files)} files, nothing wrong.")
        return
    folders = [a for a in sys.argv[1:] if not a.startswith("--")]
    build = Path(folders[0]) if folders else HOME / "build"
    build.mkdir(parents=True, exist_ok=True)
    path = build / f"dismount-{version}.zip"
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(files):
            # A fixed date and stored pictures, so that the same files make the same zip everywhere.
            entry = zipfile.ZipInfo(f"{MOD.name}/{name}", (2026, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_STORED if name.endswith(".png") else zipfile.ZIP_DEFLATED
            entry.create_system, entry.external_attr = 3, 0o644 << 16
            z.writestr(entry, files[name])
    print(f"{path}  {path.stat().st_size // 1000} KB  SHA-256 {hashlib.sha256(path.read_bytes()).hexdigest()}")


main()
