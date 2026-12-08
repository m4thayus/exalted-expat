#!/usr/bin/env bash
set -euo pipefail

case "${1:-}" in
  "" | --update) ;;
  *)
    echo "Usage: tools/test.sh [--update]" >&2
    echo "Runs the offline tests and compares their output with tools/expected.txt." >&2
    echo "--update accepts the current output as the new expected output." >&2
    exit 2
    ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd)
questiedb_ref=83878a60fcfa7170884304f001743f608fdc34f9
questiedb=${QUESTIEDB_DIR:-$root/.cache/questiedb}

if [ ! -d "$questiedb/.git" ]; then
  git init -q "$questiedb"
  git -C "$questiedb" remote add origin https://github.com/Questie/QuestieDB
fi
if [ "$(git -C "$questiedb" rev-parse -q --verify HEAD 2>/dev/null)" != "$questiedb_ref" ]; then
  git -C "$questiedb" fetch -q --depth 1 origin "$questiedb_ref"
  git -C "$questiedb" checkout -q --detach FETCH_HEAD
fi

if [ -n "${LUA:-}" ]; then
  lua=$LUA
elif command -v lua5.1 >/dev/null; then
  lua=lua5.1
elif [ "$(uname -s)-$(uname -m)" = "Linux-x86_64" ]; then
  lua=$questiedb/tools/lua-binary/linux-x64/lua
else
  echo "Needs Lua 5.1: install lua5.1 (macOS: brew install lua@5.1) or set LUA." >&2
  exit 2
fi

actual=$(mktemp)
trap 'rm -f "$actual"' EXIT
if ! (cd "$questiedb" && "$lua" "$root/tools/emulator_test.lua" "$root" "$root/tools/fixture_completed.txt" 13) >"$actual" 2>&1; then
  cat "$actual"
  exit 1
fi

if [ "${1:-}" = "--update" ]; then
  cp "$actual" "$root/tools/expected.txt"
  echo "Updated tools/expected.txt."
elif diff -u "$root/tools/expected.txt" "$actual"; then
  echo "Tests passed."
else
  echo "Output differs from tools/expected.txt. If the change is intended, run tools/test.sh --update." >&2
  exit 1
fi
