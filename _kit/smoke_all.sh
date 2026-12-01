#!/bin/sh
# Import and smoke-test games headless. Usage: sh smoke_all.sh [Game ...]
GODOT="/c/Users/jippt/Downloads/Godot_v4.6.1-stable_win64.exe/Godot_v4.6.1-stable_win64_console.exe"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
GAMES="$*"
[ -z "$GAMES" ] && GAMES=$(ls -d */ | tr -d / | grep -v '^_')
fail=0
for g in $GAMES; do
  [ -f "$g/project.godot" ] || continue
  "$GODOT" --headless --path "$g" --import > "$g/.import.log" 2>&1
  out=$(timeout 180 "$GODOT" --headless --path "$g" res://kit/smoke.tscn 2>&1)
  errs=$(printf '%s\n' "$out" | grep -E "SCRIPT ERROR|Parse Error|ERROR:|Invalid|Cannot|Nonexistent|at: .*res://" | grep -vE "PagedAllocator|Unreferenced static|RID allocations|resources still in use|ObjectDB instances" | sort | uniq -c | sort -rn | head -8)
  if printf '%s' "$out" | grep -q "SMOKE OK" && [ -z "$errs" ]; then
    echo "PASS $g  $(printf '%s\n' "$out" | grep 'SMOKE OK')"
  else
    fail=1
    echo "FAIL $g"
    printf '%s\n' "$errs"
    [ -z "$errs" ] && printf '%s\n' "$out" | tail -15
  fi
done
exit $fail
