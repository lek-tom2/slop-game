#!/bin/sh
# Testy modułu Weapons poza Robloksem. Potrzebny program `luau` (https://github.com/luau-lang/luau/releases).
# Użycie: testy/run.sh [ścieżka do luau]
set -e
cd "$(dirname "$0")/.."
LUAU="${1:-luau}"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
SRC=skrypty/ServerScriptService
{
	cat testy/roblox.luau
	echo 'local function loadConfig()'; cat "$SRC/Weapons/Config.module.luau"; echo 'end'
	echo 'local script = { WaitForChild = function() return loadConfig end } :: any'
	echo 'local function require(f: any): any return f() end'
	echo 'local Weapons = (function()'
	sed 's/^export type/type/' "$SRC/Weapons.module.luau"
	echo 'end)() :: any'
	cat testy/Weapons.test.luau
} > "$OUT/all.luau"
"$LUAU" "$OUT/all.luau"
