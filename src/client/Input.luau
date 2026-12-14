--!strict

-- uses the new Input Action system

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local Keybinds = require(ReplicatedStorage.Shared.Configs.Keybinds)
local Signal = require(ReplicatedStorage.Shared.Signal)

-- Types
type ActionName = Keybinds.ActionName
type Device = Keybinds.Device
type Callback = () -> ()

-- Constants
local KEYBOARD_BINDING = "Keyboard"
local GAMEPAD_BINDING = "Gamepad"
local TOUCH_BINDING = "Touch"

-----------------------------------
-- Module definition & state
-----------------------------------

local Input = {}

Input.bindingsChanged = Signal.new() :: Signal.Signal<ActionName>

local context: InputContext? = nil
local actions: { [ActionName]: InputAction } = {}

-----------------------------------
-- Helper functions
-----------------------------------

local function getAction(name: ActionName): InputAction
	local action = actions[name]
	assert(action, "[Input] unknown action " .. name .. " call Input.onStart first")
	return action
end

local function getBinding(name: ActionName, bindingName: string): InputBinding
	local binding = getAction(name):FindFirstChild(bindingName)
	assert(binding and binding:IsA("InputBinding"), "[Input] " .. name .. " has no " .. bindingName .. " binding")
	return binding
end

local function bindingName(device: Device): string
	return if device == "keyboard" then KEYBOARD_BINDING else GAMEPAD_BINDING
end

-- creates a input binding for the keybinds
local function newBinding(parent: InputAction, name: string, keyCode: Enum.KeyCode?): InputBinding
	local binding = Instance.new("InputBinding")
	binding.Name = name

	if keyCode then
		binding.KeyCode = keyCode
	end

	binding.Parent = parent
	return binding
end

-----------------------------------
-- Public functions
-----------------------------------

function Input.onStart()
	if context then
		return
	end

	-- creates input context for the new system
	local newContext = Instance.new("InputContext")
	newContext.Name = "Gameplay"

	-- stores all actions from config
	for i = 1, #Keybinds.ACTIONS do
		local name: ActionName = Keybinds.ACTIONS[i]
		local defaults = Keybinds.DEFAULTS[name]
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		newBinding(action, KEYBOARD_BINDING, defaults.keyboard)
		newBinding(action, GAMEPAD_BINDING, defaults.gamepad)
		newBinding(action, TOUCH_BINDING, nil)
		action.Parent = newContext
		actions[name] = action
	end

	newContext.Parent = Players.LocalPlayer:WaitForChild("PlayerScripts")
	context = newContext
end

-- applies saved binds
function Input.loadSaved(saved: { [string]: { keyboard: string, gamepad: string } })
	for name, keys in saved do
		local action = actions[name :: ActionName]
		if not action then
			continue
		end
		local keyboard = (Enum.KeyCode :: any)[keys.keyboard]
		local gamepad = (Enum.KeyCode :: any)[keys.gamepad]
		if keyboard then
			Input.setKey(name :: ActionName, "keyboard", keyboard)
		end
		if gamepad then
			Input.setKey(name :: ActionName, "gamepad", gamepad)
		end
	end
end

function Input.onPressed(name: ActionName, fn: Callback): () -> ()
	local connection = getAction(name).Pressed:Connect(fn)
	return function()
		connection:Disconnect()
	end
end

function Input.onReleased(name: ActionName, fn: Callback): () -> ()
	local connection = getAction(name).Released:Connect(fn)
	return function()
		connection:Disconnect()
	end
end

-- checks if the key is still being pressed
function Input.isDown(name: ActionName): boolean
	return getAction(name):GetState() == true
end

function Input.getKey(name: ActionName, device: Device): Enum.KeyCode
	return getBinding(name, bindingName(device)).KeyCode
end

function Input.setKey(name: ActionName, device: Device, keyCode: Enum.KeyCode)
	getBinding(name, bindingName(device)).KeyCode = keyCode
	Input.bindingsChanged:Fire(name)
end

function Input.resetDefaults()
	for i = 1, #Keybinds.ACTIONS do
		local name: ActionName = Keybinds.ACTIONS[i]
		local defaults = Keybinds.DEFAULTS[name]
		getBinding(name, KEYBOARD_BINDING).KeyCode = defaults.keyboard
		getBinding(name, GAMEPAD_BINDING).KeyCode = defaults.gamepad
		Input.bindingsChanged:Fire(name)
	end
end

-- a touch button gui for mobile
function Input.setButton(name: ActionName, button: GuiButton?)
	getBinding(name, TOUCH_BINDING).UIButton = button :: any
end

-- toggles kieybinds on or off
function Input.setEnabled(enabled: boolean)
	if context then
		context.Enabled = enabled
	end
end

return Input
