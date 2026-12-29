--!strict
-- ReplicatedStorage.LobbyConfig (place "Lobby"): all numbers of the lobby and its chambers.
return {
	-- PlaceId of the game itself (the place "tak"). 0 = not set: chambers work, but nobody is teleported
	GAME_PLACE = 113474220401329,

	-- lobby/zbuduj.luau writes these two into StarterPlayer; the game itself has its own speed (16.7) and camera
	WALK_SPEED = 32, -- studs per second, the usual one is 16
	CAMERA_DISTANCE = 30, -- the farthest a player can zoom out; without a limit it is 128, high over the castle

	MAX_PLAYERS = 4, -- the biggest party; the game has four player colors
	CHOOSE_SECONDS = 45, -- the host has so long to choose, then the chamber lets everybody out
	WAIT_SECONDS = 20, -- after the choice: how long the chamber waits for the missing players
	FULL_SECONDS = 3, -- when everybody is there, or after START NOW
	LEAVE_SECONDS = 30, -- who is still in the lobby so long after the teleport is let out

	DOOR_DEPTH = 2.5, -- studs in front of the door in which a player goes in
	REENTER_SECONDS = 1.5, -- after coming out, so that nobody falls back in at once
	FRIEND_SECONDS = 5, -- how long the answer "is this a friend of the host" is kept for somebody standing at the door
	TELL_SECONDS = 4, -- between two texts like "THIS TELEPORT IS PRIVATE" for one player
}
