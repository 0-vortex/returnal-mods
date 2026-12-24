#!/bin/sh
# Parses every Lua file of the mods with Lua 5.4's luac -p, as UE4SS 4.0.0 would load it: a file that
# doesn't parse stops its whole mod in game. Run by compose.yaml's syntax service, from the repo's root.
# Prints each file that fails with Lua's message, then the count; fails if any file does.
set -u
Count=0
Failed=0
for File in $(find . -name '*.lua' -not -path './.claude/*' -not -path './.git/*' | sort); do
    Count=$((Count + 1))
    if ! luac5.4 -p "$File"; then Failed=$((Failed + 1)); fi
done
echo "syntax: $Count files parsed, $Failed failed"
[ "$Failed" -eq 0 ]
