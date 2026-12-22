#!/bin/bash
# Ten sam przebieg (losowe wejscie, ten sam generator liczb) w Lua i JS musi dac ten sam stan gry.
cd "$(dirname "$0")/.." || exit 1
a=$(mktemp); b=$(mktemp)
luajit tests/parity.lua >"$a" && node tests/parity.js >"$b" && cmp "$a" "$b" && echo "zgodne: $(wc -l <"$a") stanow"
r=$?; rm -f "$a" "$b"; exit $r
