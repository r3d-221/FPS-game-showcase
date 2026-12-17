--!strict

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Dependencies
local Janitor = require(ReplicatedStorage.Packages.Janitor)
local AttributteCalculation = require(ReplicatedStorage.Shared.AttributteCalculation)
local Signal = require(ReplicatedStorage.Shared.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local Reload = ReplicatedStorage.Remotes.Reload
local Fire = ReplicatedStorage.Remotes.Fire
local ChangeMode = ReplicatedStorage.Remotes.ChangeMode

-- Types
export type InstanceState = "idle" | "firing" | "reloading" | "swapping" | "disabled"

type Janitor = Janitor.Janitor
type GunState = Types.GunState
type GunConfig = Types.GunConfig
type GunAttributes = Types.GunAttributes
type GunAnimationType = Types.GunAnimationType
type FiringMode = Types.FiringMode
type GunSlot = Types.GunSlot

type Properties = {
	model: Model,
	owner: Player,
	primaryPart: BasePart,
	ownerRootPart: BasePart,
	ownerHumanoid: Humanoid,
	janitor: Janitor,
	stateJanitor: Janitor,
	config: GunConfig,
	gunState: GunState,
	swappingTo: GunSlot,
	attributes: GunAttributes,
	muzzle: Attachment,
	animator: Animator,
	tracks: { [GunAnimationType]: AnimationTrack },
	instanceState: InstanceState,
	stateChanged: Signal.Signal<InstanceState>,
	swapRequested: Signal.Signal<GunSlot>,
	modeChanged: Signal.Signal<FiringMode>,
	onDestroyed: Signal.Signal<()>,
	isAiming: boolean,
	isSprinting: boolean,
	triggerHeld: boolean,
	destroyed: boolean,
}

type Handlers = {
	idle: (self: Gun) -> (),
	firing: (self: Gun) -> (),
	reloading: (self: Gun) -> (),
	swapping: (self: Gun) -> (),
	disabled: (self: Gun) -> (),
}

type ModeInfo = { shots: number, holdToRepeat: boolean }

-- Constants
local AIM_SPREAD_MULTIPLIER = 0.4

local STATE_HANDLERS = {} :: Handlers
local TRANSITIONS: { [InstanceState]: { [InstanceState]: boolean } } = {
	idle = { firing = true, reloading = true, swapping = true, disabled = true },
	firing = { idle = true, reloading = true, swapping = true, disabled = true },
	reloading = { idle = true, swapping = true, disabled = true },
	swapping = { idle = true, disabled = true },
	disabled = { idle = true },
}

local MODES: { [FiringMode]: ModeInfo } = {
	Single = { shots = 1, holdToRepeat = false },
	Burst = { shots = 3, holdToRepeat = false },
	Auto = { shots = math.huge, holdToRepeat = true },
}

-----------------------------------
-- Module definition & state
-----------------------------------

local Gun = {}
Gun.__index = Gun
export type Gun = typeof(setmetatable({} :: Properties, Gun))

-----------------------------------
-- Helper functions
-----------------------------------

local function getTrack(self: Gun, name: GunAnimationType): AnimationTrack?
	return self.tracks[name]
end

-- plays a track and stops it when the current state ends
local function playTrack(self: Gun, name: GunAnimationType)
	local track = getTrack(self, name)
	if track then
		track:Play()
		self.stateJanitor:Add(track, "Stop")
	end
end

-- returns the aim origin and direction
local function getAim(self: Gun): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	-- if camera is not found then takes the look vector since the crosshair is going to be at the cneter
	if not camera then
		return self.ownerRootPart.Position, self.ownerRootPart.CFrame.LookVector
	end
	local center = camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(center.X, center.Y)
	return ray.Origin, ray.Direction
end

-- rotates the direction of the ray randomly inside a cone [degree]
local function applySpread(direction: Vector3, spreadDegrees: number): Vector3
	if spreadDegrees <= 0 then
		return direction
	end
	local angle = math.rad(spreadDegrees) * math.sqrt(math.random())
	local roll = math.random() * math.pi * 2
	local frame = CFrame.lookAt(Vector3.zero, direction) * CFrame.Angles(0, 0, roll) * CFrame.Angles(angle, 0, 0)
	return frame.LookVector
end

-- reduces ammo and sends the direction of the bullets to the server
local function shoot(self: Gun)
	local state = self.gunState
	state.ammoInMag -= 1
	state.lastFireTime = os.clock()

	local track = getTrack(self, "fire")
	if track then
		track:Play()
	end

	local origin, direction = getAim(self)
	local spread = self.attributes.spread * (if self.isAiming then AIM_SPREAD_MULTIPLIER else 1)

	local directions: { Vector3 } = {}
	for i = 1, math.max(1, self.config.pellets) do
		directions[i] = applySpread(direction, spread)
	end

	-- sends a vector3 and a table
	Fire:FireServer(origin, directions)
end

-----------------------------------
-- Public functions
-----------------------------------

function Gun.new(model: Model, config: GunConfig, gunState: GunState, owner: Player): Gun
	local primaryPart = model.PrimaryPart
	if not primaryPart or not primaryPart:IsA("BasePart") then
		error("[Gun]: Gun " .. model.Name .. " has no primary part")
	end

	local character = owner.Character
	if not character then
		error("[Gun]: Gun owner " .. owner.Name .. " has no character")
	end

	local ownerHumanoid = character:FindFirstChildOfClass("Humanoid")
	if not ownerHumanoid then
		error("[Gun]: Gun owner " .. owner.Name .. " has no humanoid")
	end

	local ownerRootPart = character:FindFirstChild("HumanoidRootPart")
	if not ownerRootPart or not ownerRootPart:IsA("BasePart") then
		error("[Gun]: Gun owner " .. owner.Name .. " has no rootPart")
	end

	local animator = ownerHumanoid:FindFirstChildOfClass("Animator")
	if not animator then
		error("[Gun]: Gun owner " .. owner.Name .. " has no animator")
	end

	local muzzle = model:FindFirstChild("Muzzle", true)
	if not muzzle or not muzzle:IsA("Attachment") then
		error("[Gun]: Gun " .. model.Name .. " has no Muzzle attachment")
	end

	local self = setmetatable({} :: Properties, Gun)

	self.janitor = Janitor.new()
	self.stateJanitor = Janitor.new()
	self.modeChanged = Signal.new()
	self.model = model
	self.owner = owner
	self.config = config
	self.ownerRootPart = ownerRootPart
	self.primaryPart = primaryPart
	self.ownerHumanoid = ownerHumanoid
	self.gunState = gunState
	self.swappingTo = gunState.slot
	self.instanceState = "disabled"
	self.attributes = AttributteCalculation.compute(config, gunState.attachments)
	self.animator = animator
	self.muzzle = muzzle
	self.isAiming = false
	self.isSprinting = false
	self.triggerHeld = false
	self.destroyed = false

	-- loads every track once
	local tracks: { [GunAnimationType]: AnimationTrack } = {}
	for name: GunAnimationType, id in config.animations do
		if id == "" then -- if empty the ignore
			continue
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		track.Priority = if name == "reload" or name == "fire"
			then Enum.AnimationPriority.Action2
			else Enum.AnimationPriority.Action
		track.Looped = name == "idle"

		self.janitor:Add(animation)
		self.janitor:Add(track, "Destroy")
		tracks[name] = track
	end
	self.tracks = tracks

	self.stateChanged = Signal.new()
	self.swapRequested = Signal.new()
	self.onDestroyed = Signal.new() :: Signal.Signal<()>
	self.janitor:Add(self.stateChanged, "Destroy")
	self.janitor:Add(self.swapRequested, "Destroy")
	self.janitor:Add(self.onDestroyed, "Destroy")

	self.janitor:Add(self.modeChanged, "Destroy")
	self.janitor:Add(self.stateJanitor, "Destroy")
	self.janitor:Add(
		ownerHumanoid.Died:Once(function()
			Gun.destroy(self)
		end),
		"Disconnect"
	)
	self.janitor:Add(
		model.Destroying:Once(function()
			Gun.destroy(self)
		end),
		"Disconnect"
	)

	-- plays a swap in animation for the gun since instances are created when a gun is equipped
	local swapIn = tracks["swapIn" :: GunAnimationType]
	if swapIn then
		swapIn:Play()
	end

	Gun.transition(self, "idle")
	return self
end

function Gun.transition(self: Gun, state: InstanceState): boolean
	if self.destroyed or not TRANSITIONS[self.instanceState][state] then
		return false
	end
	self.stateJanitor:Cleanup()
	self.instanceState = state
	STATE_HANDLERS[state](self)
	self.stateChanged:Fire(state)
	return true
end

-----------------------------------
-- Guards
-----------------------------------

-- transitions to firing
function Gun.fire(self: Gun): boolean
	local state = self.gunState
	if state.ammoInMag <= 0 then
		return Gun.reload(self)
	end
	local interval = 60 / self.attributes.fireRate
	if os.clock() - state.lastFireTime < interval then
		return false
	end
	return Gun.transition(self, "firing")
end

-- transitions to reloading
function Gun.reload(self: Gun): boolean
	local state = self.gunState
	if state.ammoInMag >= self.attributes.magSize or state.reserveAmmo <= 0 then
		return false
	end
	return Gun.transition(self, "reloading")
end

-- transitions to swapping
function Gun.swapTo(self: Gun, slot: GunSlot): boolean
	if slot == self.gunState.slot then
		return false
	end
	self.swappingTo = slot
	return Gun.transition(self, "swapping")
end

-- toggles disabled state
function Gun.setDisabled(self: Gun, value: boolean)
	if value then
		Gun.transition(self, "disabled")
	elseif self.instanceState == "disabled" then
		Gun.transition(self, "idle")
	end
end

function Gun.switchMode(self: Gun): boolean
	local modes = self.config.modes
	if self.instanceState ~= "idle" or #modes <= 1 then
		return false
	end

	local index = table.find(modes, self.gunState.currentMode) or 0
	local nextMode: FiringMode = modes[index % #modes + 1]

	self.gunState.currentMode = nextMode
	ChangeMode:FireServer(nextMode)
	self.modeChanged:Fire(nextMode)
	return true
end

-----------------------------------
-- States
-----------------------------------

function Gun.idle(self: Gun)
	playTrack(self, "idle")
	-- stability
end

function Gun.firing(self: Gun)
	local mode = MODES[self.gunState.currentMode]
	local interval = 60 / self.attributes.fireRate

	self.stateJanitor:Add(task.spawn(function()
		local fired = 0
		repeat
			shoot(self)
			fired += 1
			task.wait(interval)
		until fired >= mode.shots
			or self.gunState.ammoInMag <= 0
			or (mode.holdToRepeat and not self.triggerHeld)

		-- uses defer so the transition's cleanup doesn't cancel this running thread
		task.defer(function()
			if self.destroyed or self.instanceState ~= "firing" then
				return
			end
			if self.gunState.ammoInMag <= 0 and Gun.reload(self) then
				return
			end
			Gun.transition(self, "idle")
		end)
	end))
end

function Gun.reloading(self: Gun)
	self.triggerHeld = false -- stops firing
	self.isAiming = false
	playTrack(self, "reload")

	Reload:FireServer()

	self.stateJanitor:Add(task.delay(self.attributes.reloadTime, function()
		local state = self.gunState
		local missing = self.attributes.magSize - state.ammoInMag
		local amount = math.min(missing, state.reserveAmmo)
		state.ammoInMag += amount
		state.reserveAmmo -= amount
		task.defer(Gun.transition, self, "idle" :: InstanceState)
	end))
end

function Gun.swapping(self: Gun)
	self.triggerHeld = false
	self.isAiming = false
	playTrack(self, "swapOut")

	local target: GunSlot = self.swappingTo
	self.stateJanitor:Add(task.delay(self.attributes.swapSpeed, function()
		task.defer(function()
			if not self.destroyed then
				self.swapRequested:Fire(target)
			end
		end)
	end))
end

function Gun.disabled(self: Gun)
	self.triggerHeld = false
	self.isAiming = false
end

function Gun.syncAmmo(self: Gun, id: string, ammoInMag: number, reserveAmmo: number)
	-- checks if the gun still exists
	if id ~= self.gunState.id then
		return
	end
	-- while firing, the client is ahead of the server so it waits for the next sync
	if self.instanceState == "firing" then
		return
	end

	self.gunState.ammoInMag = ammoInMag
	self.gunState.reserveAmmo = reserveAmmo
end

function Gun.destroy(self: Gun)
	if self.destroyed then
		return
	end
	self.destroyed = true
	self.instanceState = "disabled"
	self.onDestroyed:Fire()
	self.janitor:Destroy()
end

STATE_HANDLERS.idle = Gun.idle
STATE_HANDLERS.firing = Gun.firing
STATE_HANDLERS.reloading = Gun.reloading
STATE_HANDLERS.swapping = Gun.swapping
STATE_HANDLERS.disabled = Gun.disabled

return Gun
