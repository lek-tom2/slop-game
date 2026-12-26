-- ReplicatedStorage.MapConfig: the size of the map and the distances of sight, the only place to change them. The server and
-- the players' scripts read it. With TILE and TILES change the terrain, ramps and mountains, and there are as many trees,
-- rocks and ruins per tile as before; the number of chests stays (SSS.Ataki). The height of a level is KROK in SSS.Mapa.
-- The distances are in studs from the player, not in tiles, so they stay when the tiles change.
return {
	TILE = 64, -- studs, the side of a tile
	TILES = 20, -- tiles along the map; TILE * TILES at most 2046: positions of enemies and crystals reach 1023 studs from the middle

	FOG_FULL = 384, -- from here the fog hides everything (StarterPlayerScripts.Fog); the light fog starts at 200 (FADE there).
	-- Only enemies behind it can be brought back to the player, when there are too many of them (SSS.Moby, RELOCATE_FROM)
	HIDE_FROM = 480, -- from here things are not drawn: farther than FOG_FULL, so that in a fast run they are back in time
	MOBS_FROM = 448, -- and enemies are not drawn from here: one tile behind the full fog (StarterPlayerScripts.MobyWidok)
	HURRY_FROM = 384, -- enemies farther than this walk faster (SSS.Moby)
	CRYSTALS_FROM = 576, -- crystals farther than this are not loaded (SSS.Kulki)
}
