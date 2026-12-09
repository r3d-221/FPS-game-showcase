local Players = game:GetService("Players")

local player = Players.LocalPlayer
local PlayerScripts = player:WaitForChild("PlayerScripts")

local Client = PlayerScripts.Client
local PlayerManager = require(Client.PlayerManager)

PlayerManager.onStart()
