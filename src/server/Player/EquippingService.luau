--!strict

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Dependencies
local GunService = require(ServerScriptService.Server.Gun.GunService)
local Types = require(ReplicatedStorage.Shared.Types)

local Equip = ReplicatedStorage.Remotes.Equip
local gunTemplates = ReplicatedStorage.gunTemplates

-- Types
type GunSlot = Types.GunSlot
type GunConfig = Types.GunConfig
type GunState = Types.GunState
type EquipResult = {
	model: Model,
	config: GunConfig,
	gunState: GunState,
}

-- Constants
local HELD_NAME = "EquippedGun"
local HAND_NAME = "RightHand"
local GRIP_NAME = "Grip"
local GRIP_ATTACHMENT = "RightGripAttachment"
local EQUIP_COOLDOWN = 0.25 -- stops equip spam and the client already waits swapSpeed

-----------------------------------
-- Module definition & state
-----------------------------------

local EquippingService = {}
local lastEquip: { [Player]: number } = {}

-----------------------------------
-- Helper functions
-----------------------------------

local function isSlot(value: unknown): boolean
	return value == "primary" or value == "secondary"
end

-- removes the held gun and its grip
local function unequip(character: Model)
	local held = character:FindFirstChild(HELD_NAME)
	if held then
		held:Destroy()
	end

	local hand = character:FindFirstChild(HAND_NAME)
	local grip = hand and hand:FindFirstChild(GRIP_NAME)
	if grip then
		grip:Destroy()
	end
end

-- checks for handle and muzzle in the gun template
local function validateTemplate(template: Instance): boolean
	local handle = template:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		warn("[EquippingService] " .. template.Name .. " has no Handle part")
		return false
	end

	local muzzle = template:FindFirstChild("Muzzle", true)
	if not (muzzle and muzzle:IsA("Attachment")) then
		warn("[EquippingService] " .. template.Name .. " has no Muzzle attachment")
		return false
	end

	return true
end

-- clones the gun model, welds it together and attaches it to the right hand
local function equipModel(character: Model, gunId: string): Model?
	local hand = character:FindFirstChild(HAND_NAME)
	if not (hand and hand:IsA("BasePart")) then
		warn("[EquippingService] character has no " .. HAND_NAME .. " (R15 only)")
		return nil
	end

	-- the same gun is already held and attached
	local held = character:FindFirstChild(HELD_NAME)
	if held and held:IsA("Model") and held:GetAttribute("GunId") == gunId and hand:FindFirstChild(GRIP_NAME) then
		return held
	end

	local template = gunTemplates:FindFirstChild(gunId)
	if not (template and template:IsA("Model")) then
		warn("[EquippingService] no gun model for: " .. gunId)
		return nil
	end
	if not validateTemplate(template) then
		return nil
	end

	unequip(character)

	local model = template:Clone()
	local handle = model:FindFirstChild("Handle") :: BasePart
	model.Name = HELD_NAME
	model:SetAttribute("GunId", gunId)
	model.PrimaryPart = handle

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			if part ~= handle then
				local weld = Instance.new("Weld")
				weld.Name = "HandleWeld"
				weld.Part0 = handle
				weld.Part1 = part
				weld.C0 = handle.CFrame:ToObjectSpace(part.CFrame)
				weld.Parent = part
			end
		end
	end

	model.Parent = character

	local attachment = hand:FindFirstChild(GRIP_ATTACHMENT)
	local grip = Instance.new("Motor6D")
	grip.Name = GRIP_NAME
	grip.Part0 = hand
	grip.Part1 = handle
	grip.C0 = if attachment and attachment:IsA("Attachment") then attachment.CFrame else CFrame.new()
	grip.C1 = (handle:GetAttribute("GripC1") :: CFrame?) or CFrame.new()
	grip.Parent = hand

	return model
end

local function onEquipInvoke(player: Player, slot: unknown): EquipResult?
	if not isSlot(slot) then
		return nil
	end

	-- updates the time the player equipped at
	local now = os.clock()
	local last = lastEquip[player]
	if last and now - last < EQUIP_COOLDOWN then
		return nil
	end
	lastEquip[player] = now

	-- checks if player is alive
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end

	local gunData = GunService.equip(player, slot :: GunSlot)
	if not gunData then
		return nil
	end

	local model = equipModel(character, gunData.config.id)
	if not model then
		return nil
	end

	return {
		model = model,
		config = gunData.config,
		gunState = gunData.state,
	}
end

-----------------------------------
-- Public functions
-----------------------------------

function EquippingService.onStart()
	for _, template in gunTemplates:GetChildren() do
		validateTemplate(template)
	end

	Equip.OnServerInvoke = onEquipInvoke

	Players.PlayerRemoving:Connect(function(player)
		lastEquip[player] = nil
	end)
end

return EquippingService
