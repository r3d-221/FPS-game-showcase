local ServerScriptService = game:GetService("ServerScriptService")

local GunService = require(ServerScriptService.Server.Gun.GunService)
local PlayerService = require(ServerScriptService.Server.Player.PlayerService)

PlayerService.onStart()
GunService.onStart()
