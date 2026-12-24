-- ReplicatedStorage.MapConfig: the size of a map tile, the only place to change it. The server and the players' scripts read
-- it, and everything counted in tiles follows: the map with its ramps and mountains (SSS.Mapa), the distance from which far
-- enemies hurry (SSS.Moby), the crystals (SSS.Kulki), the fog (StarterPlayerScripts.Fog) and the enemies in it (MobyWidok,
-- MobyAnimacje). Trees, ruins, rocks, grass and chests keep their number, so on bigger tiles they stand farther apart.
-- The height of a level is separate: KROK in SSS.Mapa.
return {
	TILE = 96, -- studs, at most 127: positions of enemies and crystals are sent only up to 1023 studs from the middle
}
