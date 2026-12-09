--!strict

local Types = {}

export type GunType = "Pistol" | "Sniper" | "Shotgun" | "SMG"
export type GunAttachmentType = "Optic" | "Barrel" | "Muzzle" | "Grip" | "Magazine"
export type FiringMode = "Single" | "Burst" | "Auto" | "Spread"
export type HitboxType = "Raycast" | "Projectile"
export type Hitbox = {}

-- values that can be changed when using attachments
export type GunAttributes = {
	damage: number,
	range: number,
	magSize: number,
	reserveAmmo: number,
	recoil: number,
	spread: number,
	fireRate: number,
	stability: number,
	reloadTime: number,
	falloff: number,
	adsSpeed: number,
	swapSpeed: number,
	sprintToFireSpeed: number,
}

export type GunConfig = {
	id: string,
	name: string,
	type: GunType,
	mode: { FiringMode },
	baseAttributes: GunAttributes,
	headshotMulti: number,
}

-- frequently changing values
export type GunState = {
	id: string,
	currentMode: FiringMode,
	ammoInMag: number,
	reserveAmmo: number,
	lastFireTime: number,
	isReloading: boolean,
	attachments: { [GunAttachmentType]: string? },
}

export type GunAttachmentConfig = {
	id: string,
	buff: { [string]: number },
	debuff: { [string]: number }?,
	allowed: { GunType },
}

export type ObtainedGuns = {
	[string]: {
		level: number,
		exp: number,
		attachments: { [GunAttachmentType]: string? },
	},
}

export type ObtainedAttachments = { [string]: boolean }

export type Equipped = {
	primary: string?,
	secondary: string?,
}

export type PlayerStats = {
	totalMatches: number,
	wins: number,
	totalKills: number,
	highestKillStreak: number,
	playTime: number,
}

-- check settings config from pet knights code
export type PlayerSettings = {
	values: { [string]: number | boolean },
	keybinds: { [string]: { keyboard: string, gamepad: string } },
}

export type PlayerData = {
	level: number,
	xp: number,
	equipped: Equipped,
	stats: PlayerStats,
	settings: PlayerSettings,
	obtainedGuns: ObtainedGuns,
	obtainedAttachments: ObtainedAttachments,
}

return Types
