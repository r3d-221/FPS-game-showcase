local Players = game:GetService("Players")

local player = Players.LocalPlayer
local PlayerScripts = player:WaitForChild("PlayerScripts")

local Client = PlayerScripts.Client
local GunController = require(Client.Controllers.GunController)
local PlayerManager = require(Client.PlayerManager)

PlayerManager.onStart()
GunController.onStart()
