--!strict
-- ReplicatedStorage.MobSignals: what happens to the enemies on the screen of this player. StarterPlayerScripts.MobyWidok calls
-- these functions, StarterPlayerScripts.WeaponsView sets them and draws sparks and enemies cut in two. An enemy is the entry of
-- the table in MobyWidok: czesc = its body, wzor = its kind (nazwa, kolor, wysokosc, promien), p = its place on the ground.
-- weapon = one of WEAPONS: the server sends with every hit its number in this list. nil = it was no weapon.
return {
	WEAPONS = { "Scythe", "Clock", "Spear", "Shuriken", "Cards", "Flask", "Boulders", "Revolver", "Boomerang" },
	hit = nil :: ((mob: any, weapon: string?) -> ())?, -- somebody hurt it and it is still alive
	killed = nil :: ((mob: any, weapon: string?) -> boolean)?, -- true = the body is taken over, MobyWidok must not destroy it
}
