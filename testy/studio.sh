#!/bin/sh
# Skleja skrypty z ich testami w jeden kod. Uruchamia się go w Studio, w trybie edycji, w pasku poleceń (View > Command Bar).
# Niczego nie zmienia w miejscu: moby, ziemia i gracze są w testach udawani.
#   testy/studio.sh Weapons > testy.luau   same bronie (SSS.Weapons)
#   testy/studio.sh Ataki > testy.luau     cały skrypt SSS.Ataki z kartami, statystykami i panelem balansu
#   testy/studio.sh WeaponsView > testy.luau  rysowanie broni: czy widać je tylko podczas ataku
#   testy/studio.sh MobSpawner > testy.luau  ile wrogów przychodzi i kiedy
#   testy/studio.sh GoldCoins > testy.luau  złote monety: ruch, limity i wiadomość z serwera
#   testy/studio.sh TotemMotion > testy.luau  ruch obelisku po kliknięciu
#   testy/studio.sh BossSummon > testy.luau  przywołajka bossa: kliknięcia, miejsca bossów i nowy bieg
#   testy/studio.sh BoneKing > testy.luau  walka z Królem Kości: ruch, ciosy, szkielety
#   testy/studio.sh GolemBrain > testy.luau  ataki golema: fale, głaz, kolce i dwa starsze
set -e
cd "$(dirname "$0")/.."
SSS=skrypty/ServerScriptService
RS=skrypty/ReplicatedStorage
module() { # $1 = nazwa, $2 = plik
	echo "MODULES[\"$1\"] = function()"
	tr -d '\r' < "$2" | sed 's/^export type/type/'
	echo 'end'
}
cat <<'KONIEC'
local MODULES = {} :: any
local loaded = {} :: any
local function require(name: any): any
	if loaded[name] == nil then
		loaded[name] = MODULES[name]()
	end
	return loaded[name]
end
local SERVICES = {} :: any -- udawane usługi; reszta jest prawdziwa
local realGame = game
local find = {
	WaitForChild = function(self, name) return self[name] or name end,
	FindFirstChild = function(self, name) return self[name] end,
} :: any
find.Parent = find
local game = {
	GetService = function(_, name) return SERVICES[name] or if name == "ReplicatedStorage" then find else realGame:GetService(name) end,
	BindToClose = function() end,
} :: any
local script = find :: any
KONIEC
if [ "$1" = Ataki ]; then
	tr -d '\r' < testy/swiat.luau
	for name in GolemConfig BoneKingConfig MovementConfig MobyWychodzenie GoldCoinsConfig TotemMotion BossSummonMotion; do module $name $RS/$name.module.luau; done
	for name in BalanceConfig PlayerStats PlayerShield Loot LootOdds PurchaseConfig Vases BossTotems BossSummonConfig BossSummon Balance PlayerColors; do module $name $SSS/$name.module.luau; done
	module Ataki $SSS/Ataki.server.luau
fi | sed 's/workspace:GetServerTimeNow()/os.clock()/' # the made-up workspace is a folder and has no clock
if [ "$1" = MobSpawner ]; then
	module GolemConfig $RS/GolemConfig.module.luau
	for name in BalanceConfig MobSpawner; do module $name $SSS/$name.module.luau; done
	tr -d "\r" < testy/MobSpawner.test.luau
	exit
fi
if [ "$1" = GoldCoins ]; then
	for name in GoldCoinsConfig CoinFountain; do module $name $RS/$name.module.luau; done
	module GoldCoins $SSS/GoldCoins.module.luau
	tr -d "\r" < testy/GoldCoins.test.luau
	exit
fi
if [ "$1" = GolemBrain ] || [ "$1" = BoneKing ]; then
	for name in GolemConfig GolemSpikes BoneKingConfig BoneKingMotion; do module $name $RS/$name.module.luau; done
	cat <<'KONIEC'
SENT = {} -- what went to the players: { enemy id, attack number, start, user id, place or places, number of the slam }
local realInstance = Instance
local Instance = { new = function(class)
	return if class == "RemoteEvent" then { FireAllClients = function(_, ...) table.insert(SENT, { ... }) end } else realInstance.new(class)
end } :: any
KONIEC
	for name in GolemBrain BoneKingBrain BoneKing; do module $name $SSS/$name.module.luau; done
	tr -d "\r" < "testy/$1.test.luau"
	exit
fi
if [ "$1" = TotemMotion ]; then
	module TotemMotion $RS/TotemMotion.module.luau
	tr -d "\r" < testy/TotemMotion.test.luau
	exit
fi
if [ "$1" = BossSummon ]; then
	cat <<'KONIEC'
local workspace = Instance.new("Folder") :: any -- outside the place
DELAYED = {} -- what waits: { seconds, callback }
local task = { delay = function(seconds, callback) table.insert(DELAYED, { seconds, callback }) end } :: any
KONIEC
	module BossSummonMotion $RS/BossSummonMotion.module.luau
	for name in BossSummonConfig BossSummon; do module $name $SSS/$name.module.luau; done | sed 's/workspace:GetServerTimeNow()/os.clock()/' # a folder has no clock
	tr -d "\r" < testy/BossSummon.test.luau
	exit
fi
module WeaponMotion $RS/WeaponMotion.module.luau
if [ "$1" = WeaponsView ]; then
	for name in Scythe Spear Boulders Revolver Boomerang Flying Flask; do module $name skrypty/StarterPlayer/StarterPlayerScripts/WeaponsView/$name.module.luau; done
else
	module Config $SSS/Weapons/Config.module.luau
	module Weapons $SSS/Weapons.module.luau
fi
tr -d '\r' < "testy/${1:-Weapons}.test.luau"
