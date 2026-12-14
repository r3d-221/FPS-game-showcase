--!strict

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local Types = require(ReplicatedStorage.Shared.Types)

-- Types
type GunState = Types.GunState
type GunConfig = Types.GunConfig
type GunAttributes = Types.GunAttributes

export type ShotContext = {
	state: GunState,
	config: GunConfig,
	attributes: GunAttributes,
}

export type ValidShot = {
	origin: Vector3,
	directions: { Vector3 },
}

-- Constants
local MAX_CALLS_PER_SECOND = 30 -- Should be higher than the fastest gun speed
local MAX_ORIGIN_DISTANCE = 12
local FIRE_RATE_TOLERANCE = 0.9
local UNIT_TOLERANCE = 0.05

-----------------------------------
-- Module definition & state
-----------------------------------

local GunShotValidator = {}

local windows: { [Player]: { start: number, count: number } } = {}

-----------------------------------
-- Helper functions
-----------------------------------

-- check if the number is infinite or not
local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- check if the vector is infinite or not
local function isFiniteVector(v: Vector3): boolean
	return isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z)
end

-- drops spam before any real work is done
local function withinRate(player: Player, now: number): boolean
	local window = windows[player]

	-- if window is less than 1 second then add it to the table and increments the count
	if window and now - window.start < 1 then
		window.count += 1
		return window.count <= MAX_CALLS_PER_SECOND
	end

	-- window doesn't exist so it creates a new one
	windows[player] = { start = now, count = 1 }
	return true
end

-----------------------------------
-- Public functions
-----------------------------------

-- returns the shot or the reason it was rejected
function GunShotValidator.validate(
	player: Player,
	gun: ShotContext,
	origin: unknown,
	directions: unknown,
	now: number
): (ValidShot?, string?)
	if not withinRate(player, now) then
		return nil, "rate limited"
	end

	-- checks if the argument types are correct
	if typeof(origin) ~= "Vector3" or typeof(directions) ~= "table" then
		return nil, "bad arguments"
	end

	-- checks if the origin is a valid number
	local shotOrigin = origin :: Vector3
	if not isFiniteVector(shotOrigin) then
		return nil, "bad origin"
	end

	-- checks if the number of directions is correct based on the pallet count
	local list = directions :: { unknown }
	local count = #list
	if count < 1 or count > math.max(1, gun.config.pellets) then
		return nil, "bad pellet count"
	end

	-- checks if the type and value of the bullet direction is correct
	local cleaned: { Vector3 } = {}
	for i = 1, count do
		local direction = list[i]
		if typeof(direction) ~= "Vector3" then
			return nil, "bad direction"
		end

		local vector = direction :: Vector3
		if not isFiniteVector(vector) or math.abs(vector.Magnitude - 1) > UNIT_TOLERANCE then
			return nil, "bad direction"
		end

		cleaned[i] = vector.Unit
	end

	-- [!!Might Change!!] checks if the shooter is alive
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not character or not humanoid or humanoid.Health <= 0 or not head or not head:IsA("BasePart") then
		return nil, "no character"
	end

	-- checks if the origin is in the correct position
	local offset = shotOrigin - head.Position
	if offset.Magnitude > MAX_ORIGIN_DISTANCE then
		return nil, "origin too far"
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	-- checks if the origin is behind a wall with raycast
	if workspace:Raycast(head.Position, offset, params) then
		return nil, "origin blocked"
	end

	-- checks ammo and fire rate
	local state = gun.state
	if state.ammoInMag <= 0 then
		return nil, "empty"
	end

	local interval = 60 / gun.attributes.fireRate
	if now - state.lastFireTime < interval * FIRE_RATE_TOLERANCE then
		return nil, "too fast"
	end

	return { origin = shotOrigin, directions = cleaned }, nil
end

-- clears the rate limit for the player
function GunShotValidator.clear(player: Player)
	windows[player] = nil
end

return GunShotValidator
