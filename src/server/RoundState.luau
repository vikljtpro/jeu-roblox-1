--[[
	RoundState : état public de la manche, répliqué aux clients via les attributs
	du dossier ReplicatedStorage.RoundState (lecture seule pour les clients).
	Gère aussi la vie du cœur de la serre.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RoundState = {}

local folder: Folder
local heartPart: BasePart?
local heartFill: Frame?
local heartLabel: TextLabel?

local HEALTHY = Color3.fromRGB(90, 255, 140)
local HURT = Color3.fromRGB(255, 80, 70)

local DEFAULTS = {
	Phase = "Waiting",
	PhaseEndsAt = 0,
	Wave = 0,
	WaveCount = 0,
	HeartHealth = 0,
	HeartMax = 1,
	Level = 1,
	EnemiesLeft = 0,
	RescueUsed = false,
	Round = 0,
	Modifier = "",
	Downed = false,
	ReviveEndsAt = 0,
}

function RoundState.init()
	folder = Instance.new("Folder")
	folder.Name = "RoundState"
	for key, value in DEFAULTS do
		folder:SetAttribute(key, value)
	end
	folder.Parent = ReplicatedStorage
end

function RoundState.set(key: string, value: any)
	folder:SetAttribute(key, value)
end

function RoundState.get(key: string): any
	return folder:GetAttribute(key)
end

function RoundState.now(): number
	return Workspace:GetServerTimeNow()
end

function RoundState.isPhase(...: string): boolean
	local phase = folder:GetAttribute("Phase")
	for _, name in { ... } do
		if phase == name then
			return true
		end
	end
	return false
end

function RoundState.setPhase(phase: string, duration: number)
	folder:SetAttribute("Phase", phase)
	folder:SetAttribute("PhaseEndsAt", RoundState.now() + duration)
end

-- Cœur ---------------------------------------------------------------------------

function RoundState.bindHeart(part: BasePart, fill: Frame, label: TextLabel)
	heartPart, heartFill, heartLabel = part, fill, label
end

function RoundState.setHeart(health: number, maxHealth: number?)
	local max = maxHealth or folder:GetAttribute("HeartMax")
	health = math.clamp(health, 0, max)
	-- Arrondi au dixième pour limiter la réplication de micro-variations
	health = math.floor(health * 10 + 0.5) / 10
	if maxHealth then
		folder:SetAttribute("HeartMax", max)
	end
	if folder:GetAttribute("HeartHealth") == health then
		return
	end
	folder:SetAttribute("HeartHealth", health)

	local ratio = if max > 0 then health / max else 0
	if heartFill then
		heartFill.Size = UDim2.fromScale(ratio, 1)
	end
	if heartLabel then
		heartLabel.Text = string.format("%d / %d", math.ceil(health), max)
	end
	if heartPart then
		heartPart.Color = HURT:Lerp(HEALTHY, ratio)
	end
end

function RoundState.getHeart(): (number, number)
	return folder:GetAttribute("HeartHealth"), folder:GetAttribute("HeartMax")
end

function RoundState.damageHeart(amount: number)
	if not RoundState.isPhase("Night") then
		return
	end
	local health = RoundState.getHeart()
	RoundState.setHeart(health - amount)
end

function RoundState.healHeart(amount: number)
	local health, max = RoundState.getHeart()
	if health <= 0 or health >= max then
		return
	end
	RoundState.setHeart(health + amount)
end

function RoundState.isHeartDead(): boolean
	return (folder:GetAttribute("HeartHealth") or 0) <= 0
end

return RoundState
