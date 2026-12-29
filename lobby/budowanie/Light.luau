-- lobby/budowanie/Light: the light of the game (place "tak") for the lobby, set by lobby/zbuduj.luau and lobby/budowanie/Studio.luau.
-- The sun stands elsewhere: behind the players when they start, so the gate, the teleports and the shops are in the sun. There is more
-- light in the shade, because the keep and the walls throw a lot of it. The blue air is a mild copy of StarterPlayerScripts.Fog.
return function(R, lighting)
	local RGB, Enum = R.Color3.fromRGB, R.Enum
	local SHADE = RGB(105, 105, 112)
	for name, value in {
		ClockTime = 11, GeographicLatitude = 51.5, Brightness = 3, Ambient = SHADE, OutdoorAmbient = SHADE, ExposureCompensation = 0.2,
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.4, GlobalShadows = true, ShadowSoftness = 0.2,
		LightingStyle = Enum.LightingStyle.Soft, PrioritizeLightingQuality = true,
	} do
		lighting[name] = value
	end
	pcall(function() -- a script in Studio may not change it; there it comes from the place file
		lighting.Technology = Enum.Technology.ShadowMap
	end)
	local SKY = "rbxassetid://6444884337"
	for class, values in {
		Atmosphere = { Density = 0.33, Offset = 0.25, Color = RGB(200, 218, 242), Decay = RGB(135, 155, 188), Glare = 0, Haze = 0.8 },
		Sky = {
			SkyboxBk = SKY, SkyboxFt = SKY, SkyboxLf = SKY, SkyboxRt = SKY, SkyboxDn = "rbxassetid://6444884785", SkyboxUp = "rbxassetid://6412503613",
			SunTextureId = "rbxassetid://6196665106", MoonTextureId = "rbxassetid://6444320592", SunAngularSize = 11,
		},
		BloomEffect = { Intensity = 1, Size = 24, Threshold = 2 },
		SunRaysEffect = { Intensity = 0.01, Spread = 0.1 },
	} do
		local effect = lighting:FindFirstChildOfClass(class) or R.Instance.new(class)
		for name, value in values do
			effect[name] = value
		end
		effect.Parent = lighting
	end
end
