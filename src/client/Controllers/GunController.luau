--!strict

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local player = Players.LocalPlayer
local PlayerScripts = player:WaitForChild("PlayerScripts")

local Types = require(ReplicatedStorage.Shared.Types)

local Client = PlayerScripts.Client
local Input = require(Client.Input)
local Gun = require(Client.Instances.Gun)
local PlayerManager = require(Client.PlayerManager)

local Equip = ReplicatedStorage.Remotes.Equip
local AmmoSync = ReplicatedStorage.Remotes.AmmoSync

-- Types
type GunSlot = Types.GunSlot

-----------------------------------
-- Module definition & state
-----------------------------------

local GunController = {}

local current: Gun.Gun? = nil
local lastPrimary: string? = nil
local equipping = false

-----------------------------------
-- Helper functions
-----------------------------------

-- clears the gun instance
local function unequip()
	if current then
		local gun = current
		current = nil
		Gun.destroy(gun)
	end
end

-- checks if the owner of the gun is alive
local function isAlive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- creates a new instance
local function equip(slot: GunSlot, isRetry: boolean?)
	if equipping then
		return
	end
	equipping = true

	local previousSlot: GunSlot? = if current then current.gunState.slot else nil
	unequip() -- clears the instance

	local result = Equip:InvokeServer(slot)
	equipping = false

	-- result -> the gun instance from server
	if not result or not result.model then
		-- checks if the previous slot is is the same as the new slot
		if previousSlot and previousSlot ~= slot and not isRetry then
			equip(previousSlot, true)
		end
		return
	end

	-- if dead then the equip connects after the player respawns
	if not isAlive() then
		return
	end

	local gun = Gun.new(result.model, result.config, result.gunState, player)
	-- sends a signal to gun instance of client
	-- connection gets cleared when the instance gets destroyed
	gun.swapRequested:Connect(function(target: GunSlot)
		equip(target)
	end)
	gun.onDestroyed:Connect(function()
		if current == gun then
			current = nil
		end
	end)

	current = gun
end

-- equips the primary gun by default
local function equipDefault()
	-- if current exists that means there is a gun instance and that gun is equipped
	if current or equipping or not isAlive() then
		return
	end

	local data = PlayerManager.getData()
	if data and data.equipped.primary then
		equip("primary")
	end
end

-----------------------------------
-- Public functions
-----------------------------------

function GunController.onStart()
	Input.onPressed("Fire", function()
		if current then
			current.triggerHeld = true
			Gun.fire(current)
		end
	end)

	Input.onReleased("Fire", function()
		if current then
			current.triggerHeld = false -- goes to idle or reload if false
		end
	end)

	Input.onPressed("Reload", function()
		if current then
			Gun.reload(current)
		end
	end)

	Input.onPressed("SwapToPrimary", function()
		if current then
			Gun.swapTo(current, "primary")
		end
	end)

	Input.onPressed("SwapToSecondary", function()
		if current then
			Gun.swapTo(current, "secondary")
		end
	end)

	Input.onPressed("SwitchMode", function()
		if current then
			Gun.switchMode(current)
		end
	end)

	-- calls on every sync but retuns if a gun is already equipped
	PlayerManager.onChange(function(data)
		if data.equipped.primary == lastPrimary then
			return
		end
		lastPrimary = data.equipped.primary

		-- replaces whatever is equipped if the primary changed in data
		if current and current.gunState.slot == "primary" then
			unequip()
		end
		equipDefault()
	end)

	AmmoSync.OnClientEvent:Connect(function(id: string, ammoInMag: number, reserveAmmo: number)
		if current then
			Gun.syncAmmo(current, id, ammoInMag, reserveAmmo)
		end
	end)

	player.CharacterRemoving:Connect(unequip)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid:WaitForChild("Animator")
		character:WaitForChild("HumanoidRootPart")
		equipDefault()
	end)

	if player.Character then
		task.spawn(equipDefault)
	end
end

return GunController
