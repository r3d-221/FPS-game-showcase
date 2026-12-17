local ServerScriptService = game:GetService("ServerScriptService")

local GunService = require(ServerScriptService.Server.Gun.GunService)
local EquippingService = require(ServerScriptService.Server.Player.EquippingService)
local PlayerService = require(ServerScriptService.Server.Player.PlayerService)

PlayerService.onStart()
GunService.onStart()
EquippingService.onStart()
