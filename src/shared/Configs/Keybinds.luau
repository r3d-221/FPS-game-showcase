--!strict

export type ActionName = "Fire" | "Reload" | "Sprint" | "SwapToPrimary" | "SwapToSecondary" | "SwitchMode"
export type Device = "keyboard" | "gamepad"
export type Binding = { keyboard: Enum.KeyCode, gamepad: Enum.KeyCode }

-- check the gamepad keys
local DEFAULTS: { [ActionName]: Binding } = {
	Fire = { keyboard = Enum.KeyCode.MouseLeftButton, gamepad = Enum.KeyCode.ButtonR2 },
	Reload = { keyboard = Enum.KeyCode.R, gamepad = Enum.KeyCode.ButtonB },
	Sprint = { keyboard = Enum.KeyCode.LeftShift, gamepad = Enum.KeyCode.ButtonY },
	SwapToPrimary = { keyboard = Enum.KeyCode.One, gamepad = Enum.KeyCode.ButtonL1 },
	SwapToSecondary = { keyboard = Enum.KeyCode.Two, gamepad = Enum.KeyCode.ButtonL2 },
	SwitchMode = { keyboard = Enum.KeyCode.B, gamepad = Enum.KeyCode.DPadRight },
}

local Keybinds = {}

Keybinds.ACTIONS = { "Fire", "Reload", "Sprint", "SwapToPrimary", "SwapToSecondary", "SwitchMode" } :: { ActionName }
Keybinds.DEFAULTS = DEFAULTS

function Keybinds.getKeyName(keyCode: Enum.KeyCode): string
	if keyCode == Enum.KeyCode.MouseLeftButton then
		return "LMB"
	elseif keyCode == Enum.KeyCode.MouseRightButton then
		return "RMB"
	elseif keyCode == Enum.KeyCode.LeftShift or keyCode == Enum.KeyCode.RightShift then
		return "Shift"
	end
	return (keyCode.Name:gsub("^Button", ""))
end

return Keybinds
