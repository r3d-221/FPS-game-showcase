--!strict

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local Types = require(ReplicatedStorage.Shared.Types)

-- Types
type GunConfig = Types.GunConfig
type GunAttributes = Types.GunAttributes

-- Constants
local MIN_FALLOFF_MULTIPLIER = 0.5

-----------------------------------
-- Module definition & state
-----------------------------------

local DamageCalculation = {}

-----------------------------------
-- Public functions
-----------------------------------

-- damage for ONE hit (one pellet for shotguns)
function DamageCalculation.calculate(
	attributes: GunAttributes,
	config: GunConfig,
	distance: number,
	isHeadshot: boolean
): number
	local damage = attributes.damage

	-- full damage until falloff distance
	-- drops linearly until max range
	if distance > attributes.falloff then
		local span = math.max(attributes.range - attributes.falloff, 1)
		local t = math.clamp((distance - attributes.falloff) / span, 0, 1)
		damage *= 1 - (1 - MIN_FALLOFF_MULTIPLIER) * t
	end

	if isHeadshot then
		damage *= config.headshotMulti
	end

	return damage
end

return DamageCalculation
