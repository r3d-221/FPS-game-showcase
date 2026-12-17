--!strict

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Dependencies
local GunShotValidator = require(ServerScriptService.Server.Gun.GunShotValidator)
local DamageCalculation = require(ServerScriptService.Server.Hit.DamageCalculation)
local AttributteCalculation = require(ReplicatedStorage.Shared.AttributteCalculation)
local Guns = require(ReplicatedStorage.Shared.Configs.Guns)
local Types = require(ReplicatedStorage.Shared.Types)
local PlayerService = require(ServerScriptService.Server.Player.PlayerService)

local Reload = ReplicatedStorage.Remotes.Reload
local Fire = ReplicatedStorage.Remotes.Fire
local AmmoSync = ReplicatedStorage.Remotes.AmmoSync
local ChangeMode = ReplicatedStorage.Remotes.ChangeMode

-- Types
type PlayerData = Types.PlayerData
type GunState = Types.GunState
type GunConfig = Types.GunConfig
type GunAttributes = Types.GunAttributes
type GunSlot = Types.GunSlot
type FiringMode = Types.FiringMode

export type GunData = {
	state: GunState,
	config: GunConfig,
	attributes: GunAttributes,
}

type Loadout = {
	primary: GunData?,
	secondary: GunData?,
	active: GunSlot?,
	reloadThread: thread?,
}

-- Constants
local RELOAD_TOLERANCE = 0.9

-----------------------------------
-- Module definition & state
-----------------------------------

local GunService = {}
local loadouts: { [Player]: Loadout } = {}

-----------------------------------
-- Helper functions
-----------------------------------

local function getLoadout(player: Player): Loadout
	local loadout = loadouts[player]
	if not loadout then
		loadout = { active = nil, reloadThread = nil }
		loadouts[player] = loadout
	end
	return loadout
end

local function setGunData(loadout: Loadout, slot: GunSlot, gunData: GunData)
	if slot == "primary" then
		loadout.primary = gunData
	else
		loadout.secondary = gunData
	end
end

local function getGunData(loadout: Loadout, slot: GunSlot): GunData?
	if slot == "primary" then
		return loadout.primary
	end

	return loadout.secondary
end

local function getEquippedId(data: PlayerData, slot: GunSlot): string?
	if slot == "primary" then
		return data.equipped.primary
	end

	return data.equipped.secondary
end

local function cancelReload(loadout: Loadout)
	if loadout.reloadThread then
		task.cancel(loadout.reloadThread)
		loadout.reloadThread = nil
	end
end

local function getActiveLoadout(player: Player): (Loadout?, GunData?)
	local loadout = loadouts[player]
	if not loadout or not loadout.active then
		return nil, nil
	end
	return loadout, getGunData(loadout, loadout.active)
end

-- the client predicts the ammo and the server corrects it
local function sendAmmo(player: Player, gunData: GunData)
	local state = gunData.state
	AmmoSync:FireClient(player, state.id, state.ammoInMag, state.reserveAmmo)
end

local function onReload(player: Player)
	local loadout, gunData = getActiveLoadout(player)
	if not loadout or not gunData or loadout.reloadThread then
		return
	end

	local state = gunData.state
	local attributes = gunData.attributes
	if state.ammoInMag >= attributes.magSize or state.reserveAmmo <= 0 then
		sendAmmo(player, gunData) -- the client will think it can reload so the server corrects it
		return
	end

	-- ammo updating logic
	loadout.reloadThread = task.delay(attributes.reloadTime * RELOAD_TOLERANCE, function()
		loadout.reloadThread = nil
		local missing = attributes.magSize - state.ammoInMag
		local amount = math.min(missing, state.reserveAmmo)
		state.ammoInMag += amount
		state.reserveAmmo -= amount
		sendAmmo(player, gunData)
	end)
end

local function onFire(player: Player, origin: unknown, directions: unknown)
	local loadout, gunData = getActiveLoadout(player)
	if not loadout or not gunData then
		return
	end

	if loadout.reloadThread then
		sendAmmo(player, gunData)
		return
	end

	local now = os.clock()
	local shot, reason = GunShotValidator.validate(player, gunData, origin, directions, now)
	if not shot then
		-- if the shot didn't hit anything but was valid, it updates the client ammo
		if reason == "empty" then
			sendAmmo(player, gunData)
		end

		return
	end

	-- the shot is accepted
	local state = gunData.state
	state.ammoInMag -= 1
	state.lastFireTime = now

	local character = player.Character
	if not character then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	local range = gunData.attributes.range
	-- every direction is a bullet in the pallet
	-- ex: for shotguns, it could be 12 bullets in one shot
	for _, direction in shot.directions do
		local result = workspace:Raycast(shot.origin, direction * range, params)
		if not result then
			continue -- the bullet didn't hit anything
		end

		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end

		local isHeadshot = result.Instance.Name == "Head"
		local damage = DamageCalculation.calculate(gunData.attributes, gunData.config, result.Distance, isHeadshot)

		-- [!!Note!!] needs to check for friendly
		humanoid:TakeDamage(damage)
	end
end

local function onChangeMode(player: Player, mode: unknown)
	local loadout, gunData = getActiveLoadout(player)
	if not loadout or not gunData or loadout.reloadThread or typeof(mode) ~= "string" then
		return
	end

	-- checks if the mode exist in the gun
	if table.find(gunData.config.modes :: { FiringMode }, mode) then
		gunData.state.currentMode = mode :: FiringMode
	end
end

local function clear(player: Player)
	local loadout = loadouts[player]
	if loadout then
		cancelReload(loadout)
		loadouts[player] = nil
	end
end

-----------------------------------
-- Public functions
-----------------------------------

function GunService.onStart()
	Reload.OnServerEvent:Connect(onReload)
	Fire.OnServerEvent:Connect(onFire)
	ChangeMode.OnServerEvent:Connect(onChangeMode)

	local function track(player: Player)
		-- ammo resets on respawn
		player.CharacterRemoving:Connect(function()
			clear(player)
		end)
	end

	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		clear(player)
		GunShotValidator.clear(player)
	end)
end

-- function for equip remote function
-- equips gun and updates gun data
function GunService.equip(player: Player, slot: GunSlot): GunData?
	local data = PlayerService.getData(player)
	if not data then
		warn("[GunService] Player data is not loaded for: " .. player.Name)
		return nil
	end

	local id = getEquippedId(data, slot)
	if not id then
		return nil
	end

	local config = Guns[id]
	local owned = data.obtainedGuns[id]
	if not config or not owned then
		warn("[GunService] " .. player.Name .. " tried to equip unowned or unknown gun: " .. id)
		return nil
	end

	local loadout = getLoadout(player)
	local existing = getGunData(loadout, slot)
	local gunData: GunData

	-- reuses the existing state so swapping back and forth doesn't refill ammo
	if existing and existing.state.id == id then
		gunData = existing
	else
		local attachments = table.clone(owned.attachments) -- sends a clone, not the actual table refernce
		local attributes = AttributteCalculation.compute(config, attachments)
		gunData = {
			config = config,
			attributes = attributes,
			state = {
				id = id,
				slot = slot,
				currentMode = config.modes[1],
				ammoInMag = attributes.magSize,
				reserveAmmo = attributes.maxReserve,
				lastFireTime = 0,
				attachments = attachments,
			},
		}
		setGunData(loadout, slot, gunData)
	end

	cancelReload(loadout)
	loadout.active = slot
	return gunData -- the result part in the remote
end

return GunService
