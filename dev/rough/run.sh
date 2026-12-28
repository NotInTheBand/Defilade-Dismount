#!/bin/bash
# bash dev/rough/run.sh <Godot 4.7.1 editor> <Godot 4.7.1 Linux release template> [how many battles] [the first one's number]
# batter.gd in a released build, where a mistake with something deleted can end the game. It has to say BATTERED ... 0 bad.
# `speed` instead of a number says how long the mod takes with 40 vehicles.
# With a screen (or `xvfb-run -a` before it) and SCREEN=1 the window is really drawn. TALK=1 names each deed before it is done.
set -eu
here=$(cd "$(dirname "$0")" && pwd); editor=$(realpath "$1"); template=$(realpath "$2")
many=${3:-20}; first=${4:-1}
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
mkdir "$dir/home"; cp -r "$here/../stand_in" "$dir/project"; cp "$here"/*.gd "$here"/*.tscn "$here"/*.cfg "$dir/project/"
printf '\n[application]\nrun/main_scene="res://released.tscn"\nrun/flush_stdout_on_print=true\n' >> "$dir/project/project.godot"
export HOME="$dir/home" DISMOUNT; DISMOUNT=$(realpath "$here/../../dismount")
"$editor" --headless --path "$dir/project" --import > "$dir/log" 2>&1
"$editor" --headless --path "$dir/project" --export-pack Linux "$dir/game.pck" >> "$dir/log" 2>&1
[ -s "$dir/game.pck" ] || { cat "$dir/log"; exit 1; }
cp "$template" "$dir/game"; chmod +x "$dir/game"
code=0
[ "$many" = speed ] && seeds=speed || seeds=$(seq -s, "$first" $((first + many - 1)))
SEEDS=$seeds STEPS=${STEPS:-300} TALK=${TALK:-} \
	timeout "${LIMIT:-300}" "$dir/game" $([ -n "${SCREEN:-}" ] || echo --headless) > "$dir/said" 2>&1 || code=$?
grep -v "  ok " "$dir/said" | tail -40
[ "$many" != speed ] || exit $code
[ $code = 0 ] && grep -q '^BATTERED.* 0 bad' "$dir/said" || { echo "FAIL: it ended with $code"; exit 1; }
