#!/bin/sh
# Skleja moduł Weapons z testami w jeden kod. Uruchamia się go w Studio, w trybie edycji, w pasku poleceń (View > Command Bar).
# Niczego nie zmienia w miejscu: moby, ziemia i gracz są w testach udawane.
# Użycie: testy/studio.sh > testy_weapons.luau
set -e
cd "$(dirname "$0")/.."
SSS=skrypty/ServerScriptService
module() { # $1 = nazwa, $2 = plik
	echo "MODULES[\"$1\"] = function()"
	tr -d '\r' < "$2" | sed 's/^export type/type/'
	echo 'end'
}
echo 'local MODULES = {} :: any'
echo 'local loaded = {} :: any'
echo 'local function require(name: any): any'
echo '	loaded[name] = loaded[name] or MODULES[name]()'
echo '	return loaded[name]'
echo 'end'
echo 'local find = { WaitForChild = function(_, name) return name end }'
echo 'local game = { GetService = function() return find end } :: any'
echo 'local script = find :: any'
module WeaponMotion skrypty/ReplicatedStorage/WeaponMotion.module.luau
module Config "$SSS/Weapons/Config.module.luau"
module Weapons "$SSS/Weapons.module.luau"
echo 'local Weapons = require("Weapons")'
tr -d '\r' < testy/Weapons.test.luau
