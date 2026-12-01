#!/bin/sh
# Save title and gameplay screenshots of games (opens a window briefly). Usage: sh shots.sh OUTDIR Game...
GODOT="/c/Users/jippt/Downloads/Godot_v4.6.1-stable_win64.exe/Godot_v4.6.1-stable_win64_console.exe"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$1"; shift
for g in "$@"; do
  "$GODOT" --headless --path "$ROOT/$g" --import > /dev/null 2>&1
  timeout 60 "$GODOT" --path "$ROOT/$g" --resolution 640x360 res://kit/smoke.tscn -- "shot=$OUT/$g" 2>&1 | grep -E "SHOTS OK|ERROR" | head -3
done
