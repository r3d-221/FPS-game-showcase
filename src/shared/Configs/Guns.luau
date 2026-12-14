--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

type GunConfig = Types.GunConfig

local Guns: { [string]: GunConfig } = {
	handGun = {
		id = "handGun",
		name = "Hand Gun",
		type = "Pistol",
		modes = { "Single" },
		pellets = 1,
		baseAttributes = {
			damage = 34,
			range = 200,
			magSize = 8,
			maxReserve = 24,
			recoil = 0.8,
			spread = 1.2,
			fireRate = 400, -- rounds per minute
			stability = 1, -- define or remove
			reloadTime = 1.6,
			falloff = 80,
			adsSpeed = 0.2,
			swapSpeed = 0.4,
			sprintToFireSpeed = 0.2,
		},
		headshotMulti = 1.75,
		animations = {},
	},
}

return Guns
