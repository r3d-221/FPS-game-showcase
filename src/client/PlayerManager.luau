--!strict

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local Types = require(ReplicatedStorage.Shared.Types)

local SyncData = ReplicatedStorage.Remotes.SyncData
local ClientLoaded = ReplicatedStorage.Remotes.ClientLoaded

-- Types
type PlayerData = Types.PlayerData
type Listener = (data: PlayerData) -> ()

-----------------------------------
-- Module definition & state
-----------------------------------

local listeners: { [any]: Listener } = {}
local public = {}
local cache: PlayerData? = nil

-----------------------------------
-- Public functions
-----------------------------------

function public.onStart()
	SyncData.OnClientEvent:Connect(function(data: PlayerData)
		cache = data
		for _, fn in listeners do
			task.spawn(fn, data)
		end
	end)

	ClientLoaded:FireServer()
end

function public.getData(): PlayerData?
	return cache
end

-- returns a function that removes this listener
function public.onChange(fn: Listener): () -> ()
	local token = {}
	listeners[token] = fn

	-- for late listeners
	if cache then
		task.spawn(fn, cache)
	end

	return function()
		listeners[token] = nil
	end
end

return public
