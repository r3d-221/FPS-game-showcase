--!strict

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local GunAttachments = require(ReplicatedStorage.Shared.Configs.GunAttachments)
local Types = require(ReplicatedStorage.Shared.Types)

type Config = Types.GunConfig
type Attachments = { [Types.GunAttachmentType]: string? }
type Attributes = Types.GunAttributes

-----------------------------------
-- Module definition & state
-----------------------------------

local AttributteCalculation = {}

-----------------------------------
-- Public functions
-----------------------------------

function AttributteCalculation.compute(config: Config, attachments: Attachments): Attributes
	local result = table.clone(config.baseAttributes) :: any

	for _, id in attachments do
		local attachment = GunAttachments[id]
		if not attachment then
			continue
		end

		for stat, amount in attachment.buff do
			result[stat] *= 1 + amount
		end

		if attachment.debuff then
			for stat, amount in attachment.debuff do
				result[stat] *= 1 - amount
			end
		end
	end

	return result
end

return AttributteCalculation
