--!strict
-- ReplicatedStorage.LobbyConfig (place "Lobby"): all numbers of the lobby and its chambers.
return {
	-- PlaceId of the game itself (the place "tak"). 0 = not set: chambers work, but nobody is teleported
	GAME_PLACE = 113474220401329,

	MAX_PLAYERS = 4, -- the biggest party; the game has four player colors
	CHOOSE_SECONDS = 45, -- the host has so long to choose, then the chamber lets everybody out
	WAIT_SECONDS = 20, -- after the choice: how long the chamber waits for the missing players
	FULL_SECONDS = 3, -- when everybody is there, or after START NOW
	LEAVE_SECONDS = 30, -- who is still in the lobby so long after the teleport is let out

	DOOR_DEPTH = 2.5, -- studs in front of the door in which a player goes in
	REENTER_SECONDS = 1.5, -- after coming out, so that nobody falls back in at once
}
