--!strict

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Dependencies
local Profilestore = require(ServerScriptService.ServerPackages.Profilestore)
local Signal = require(ReplicatedStorage.Shared.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local SyncData = ReplicatedStorage.Remotes.SyncData
local ClientLoaded = ReplicatedStorage.Remotes.ClientLoaded
local synced: { [Player]: boolean } = {}

-- Types
type PlayerData = Types.PlayerData

-- Constants

-----------------------------------
-- Module definition & state
-----------------------------------

local VERSION = "1.1"

local DEFAULT: PlayerData = {
	level = 0,
	xp = 0,
	equipped = {
		primary = "handGun",
		secondary = nil,
	},
	stats = {
		totalMatches = 0,
		wins = 0,
		totalKills = 0,
		highestKillStreak = 0,
		playTime = 0,
	},
	settings = {
		values = {},
		keybinds = {},
	},
	obtainedGuns = {
		handGun = { level = 1, exp = 0, attachments = {} },
	},
	obtainedAttachments = {},
}

local PlayerService = {}
PlayerService.loaded = Signal.new() :: Signal.Signal<Player>

local store = Profilestore.New(VERSION, DEFAULT)
export type PlayerProfile = typeof(assert(store:StartSessionAsync("", {})))
local profiles: { [Player]: PlayerProfile } = {}

-----------------------------------
-- Helper functions
-----------------------------------

local function sync(player: Player)
	local profile = profiles[player]
	if profile then
		SyncData:FireClient(player, profile.Data)
	end
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return not player:IsDescendantOf(Players)
		end,
	})

	if not profile then
		if player.Parent == Players then
			player:Kick("Failed to load player data!")
		end
		return
	end

	-- closes the session if player left while loading data
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profile:AddUserId(player.UserId)
	profiles[player] = profile

	-- another server is running the session so this one doesn't save
	profile.OnSessionEnd:Connect(function()
		if profiles[player] ~= profile then
			return
		end
		profiles[player] = nil
		player:Kick("Your data was loaded on another server. Please rejoin!")
	end)
	profile:Reconcile()

	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	folder.Parent = player

	local data = profile.Data
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Value = data.level
	level.Parent = folder

	sync(player)
	PlayerService.loaded:Fire(player)
end

local function onPlayerRemoved(player: Player)
	local profile = profiles[player]
	synced[player] = nil

	-- sets player profile to tell ProfileStore, this was a normal leave
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end

-- copies tables so the reset save doesn't share tables with DEFAULT
local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-----------------------------------
-- Public functions
-----------------------------------

function PlayerService.onStart()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoved)

	ClientLoaded.OnServerEvent:Connect(function(player)
		-- debounce to prevent spam
		if synced[player] then
			return
		end

		synced[player] = true
		sync(player)
	end)

	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function PlayerService.getProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function PlayerService.getData(player: Player): PlayerData?
	local profile = profiles[player]
	return profile and profile.Data
end

-- resets the player data to DEFAULT
function PlayerService.resetData(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local data = profile.Data :: any
	for key in table.clone(data) do
		data[key] = nil
	end
	for key, value in deepCopy(DEFAULT) do
		data[key] = value
	end
	sync(player)
	return true
end
return PlayerService
