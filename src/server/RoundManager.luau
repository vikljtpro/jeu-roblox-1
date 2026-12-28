--[[
	RoundManager : boucle de jeu.
	Waiting -> Intermission -> Prep (jour) -> Night (vagues) -> Victory / Defeat -> ...
	Fonctionne dès 1 joueur. Les récompenses sont calculées ici, côté serveur.

	Réanimation : quand le cœur tombe pendant la nuit, le jeu se met en pause et une
	fenêtre s'ouvre (Config.Revive). Un joueur peut relever la serre avec des spores
	ou en Robux (validé par ProcessReceipt). Sinon, c'est la défaite.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Net)
local RoundState = require(script.Parent.RoundState)
local Progression = require(script.Parent.Progression)
local EnemyManager = require(script.Parent.EnemyManager)
local PlantManager = require(script.Parent.PlantManager)
local ResourceManager = require(script.Parent.ResourceManager)
local Decor = require(script.Parent.Decor)

local RoundManager = {}

local world
local toSpawn = 0
local currentModifier = nil

-- État de la réanimation pour la nuit en cours
local downed = false
local revivesUsed = 0
local revivedBy: Player? = nil

local function setLighting(name: string)
	Decor.setTimeOfDay(name, 4)
end

local function updateEnemiesLeft()
	RoundState.set("EnemiesLeft", toSpawn + EnemyManager.count())
end

-- Attend la fin de la phase ; PhaseEndsAt peut être avancé (ex. tout le monde prêt)
local function waitForPhaseEnd()
	while RoundState.now() < RoundState.get("PhaseEndsAt") do
		task.wait(0.25)
	end
end

local function forEachProfile(callback)
	for _, profile in Progression.all() do
		callback(profile)
	end
end

local function waveCountForLevel(level: number): number
	local extra = math.floor((level - 1) / Config.Difficulty.ExtraWaveEveryLevels)
	return math.min(Config.Difficulty.BaseWaves + extra, #Config.Waves)
end

local function buildWaveQueue(waveIndex: number, playerCount: number, countMultiplier: number): { string }
	local scale = (1 + Config.Difficulty.CountPerExtraPlayer * math.max(playerCount - 1, 0)) * countMultiplier
	local queue = {}
	for _, group in Config.Waves[waveIndex] do
		local def = Config.Enemies[group.Type]
		-- Les boss ne sont jamais multipliés
		local count = if def and def.Boss then group.Count else math.max(1, math.round(group.Count * scale))
		for _ = 1, count do
			table.insert(queue, group.Type)
		end
	end
	-- Mélange pour varier l'ordre d'arrivée, mais les boss arrivent en dernier
	for i = #queue, 2, -1 do
		local j = math.random(i)
		queue[i], queue[j] = queue[j], queue[i]
	end
	table.sort(queue, function(a, b)
		local aBoss = Config.Enemies[a].Boss == true
		local bBoss = Config.Enemies[b].Boss == true
		return (not aBoss) and bBoss
	end)
	return queue
end

local function spawnCFrame(): CFrame
	local offset = Vector3.new(math.random(-8, 8), 4, math.random(-4, 4))
	return CFrame.lookAt(world.entry + offset, world.center + Vector3.new(0, 4, 0))
end

local function teleportIntoArena()
	for _, player in Players:GetPlayers() do
		local root = Net.getRoot(player)
		if root then
			local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
			if (flat - world.center).Magnitude > world.radius - 2 then
				player.Character:PivotTo(spawnCFrame())
			end
		end
	end
end

local function allReady(): boolean
	local any = false
	for _, player in Players:GetPlayers() do
		local profile = Progression.get(player)
		if not profile or not profile.session.Ready then
			return false
		end
		any = true
	end
	return any
end

local function pickModifier(level: number)
	local settings = Config.NightModifiers
	if level >= settings.MinLevel and math.random() < settings.Chance then
		return settings.List[math.random(#settings.List)]
	end
	return nil
end

-- Phases ---------------------------------------------------------------------------------

local function runIntermission()
	PlantManager.clearAll()
	ResourceManager.reset()
	EnemyManager.clear()
	local level = RoundState.get("Level")
	currentModifier = pickModifier(level)
	RoundState.set("Modifier", if currentModifier then currentModifier.Id else "")
	RoundState.set("Round", RoundState.get("Round") + 1)
	RoundState.set("Wave", 0)
	RoundState.set("WaveCount", waveCountForLevel(level))
	RoundState.set("RescueUsed", false)
	RoundState.set("EnemiesLeft", 0)
	RoundState.set("Downed", false)
	local playerCount = math.max(#Players:GetPlayers(), 1)
	local maxHealth = Config.Heart.BaseHealth + Config.Heart.HealthPerExtraPlayer * (playerCount - 1)
	RoundState.setHeart(maxHealth, maxHealth)
	forEachProfile(function(profile)
		Progression.resetRound(profile)
		Progression.pushState(profile.player)
	end)
	RoundState.setPhase("Intermission", Config.Rounds.IntermissionTime)
	waitForPhaseEnd()
end

local function runPrep()
	-- Le cœur s'adapte aux joueurs présents au lever du jour
	local playerCount = math.max(#Players:GetPlayers(), 1)
	local maxHealth = Config.Heart.BaseHealth + Config.Heart.HealthPerExtraPlayer * (playerCount - 1)
	RoundState.setHeart(maxHealth, maxHealth)
	setLighting("Day")
	teleportIntoArena()
	Net.notifyAll("Notify_DayStart")
	RoundState.setPhase("Prep", Config.Rounds.PrepTime)
	waitForPhaseEnd()
	forEachProfile(function(profile)
		profile.session.Ready = false
		Progression.pushState(profile.player)
	end)
end

-- Renvoie (victoire, vagues terminées)
local function runNight(): (boolean, number)
	setLighting("Night")
	Net.notifyAll("Notify_NightStart")
	if currentModifier then
		Net.notifyAll("Notify_Modifier", Strings.get(currentModifier.NameKey))
	end
	RoundState.setPhase("Night", Config.Rounds.NightMaxTime)
	local nightEndsAt = RoundState.get("PhaseEndsAt")
	downed = false
	revivesUsed = 0
	revivedBy = nil

	-- Cœur à zéro : fenêtre de réanimation. Renvoie true si la nuit est perdue.
	local function heartFallen(): boolean
		if not RoundState.isHeartDead() then
			return false
		end
		if revivesUsed >= Config.Revive.MaxPerNight then
			return true
		end
		downed = true
		EnemyManager.setPaused(true)
		local endsAt = RoundState.now() + Config.Revive.WindowSeconds
		RoundState.set("ReviveEndsAt", endsAt)
		RoundState.set("Downed", true)
		Net.notifyAll("Notify_HeartDown")
		while downed and RoundState.now() < endsAt do
			task.wait(0.1)
		end
		RoundState.set("Downed", false)
		if downed then
			-- Personne n'a relevé la serre
			downed = false
			EnemyManager.setPaused(false)
			return true
		end
		local _, maxHealth = RoundState.getHeart()
		RoundState.setHeart(maxHealth * Config.Revive.HeartFraction)
		EnemyManager.clearNear(world.center, Config.Revive.ClearRadius)
		EnemyManager.setPaused(false)
		-- La pause ne compte pas dans la durée de la nuit
		nightEndsAt += Config.Revive.WindowSeconds
		RoundState.set("PhaseEndsAt", nightEndsAt)
		Net.notifyAll("Notify_Revived", if revivedBy then revivedBy.DisplayName else "")
		return false
	end

	local function over()
		return heartFallen() or RoundState.now() >= nightEndsAt
	end

	local level = RoundState.get("Level")
	local waveCount = RoundState.get("WaveCount")
	local modifier = currentModifier or {}
	local healthMultiplier = (1 + Config.Difficulty.HealthPerLevel * (level - 1)) * (modifier.HealthMultiplier or 1)
	EnemyManager.setSpeedMultiplier(modifier.SpeedMultiplier or 1)
	local wavesCompleted = 0

	for wave = 1, waveCount do
		if over() then
			break
		end
		RoundState.set("Wave", wave)
		Net.notifyAll("Notify_WaveStart", wave, waveCount)

		local queue = buildWaveQueue(wave, #Players:GetPlayers(), modifier.CountMultiplier or 1)
		toSpawn = #queue
		updateEnemiesLeft()
		for _, enemyType in queue do
			while EnemyManager.count() >= Config.Difficulty.MaxAliveEnemies and not over() do
				task.wait(0.25)
			end
			if over() then
				break
			end
			local spawnPoint = world.spawnPoints[math.random(#world.spawnPoints)]
			EnemyManager.spawn(enemyType, healthMultiplier, spawnPoint)
			toSpawn -= 1
			updateEnemiesLeft()
			task.wait(Config.Difficulty.SpawnInterval)
		end
		while EnemyManager.count() > 0 and not over() do
			task.wait(0.25)
		end
		if toSpawn > 0 or EnemyManager.count() > 0 or RoundState.isHeartDead() then
			break
		end
		wavesCompleted = wave
		Net.notifyAll("Notify_WaveCleared", wave)
		if wave < waveCount then
			local breakEnds = RoundState.now() + Config.Rounds.WaveBreakTime
			while RoundState.now() < breakEnds and not over() do
				task.wait(0.25)
			end
		end
	end

	toSpawn = 0
	EnemyManager.setSpeedMultiplier(1)
	local victory = not RoundState.isHeartDead()
	if victory and wavesCompleted < waveCount then
		Net.notifyAll("Notify_Dawn")
	elseif not victory then
		Net.notifyAll("Notify_HeartFallen")
	end
	EnemyManager.clear()
	return victory, wavesCompleted
end

local function waveSpores(wavesCompleted: number): number
	local rewards = Config.Rewards
	local total = 0
	for wave = 1, wavesCompleted do
		total += rewards.SporesPerWave + (wave - 1) * rewards.SporesPerWaveIndex
	end
	return total
end

local function giveRewards(victory: boolean, wavesCompleted: number)
	local rewards = Config.Rewards
	local level = RoundState.get("Level")
	local multiplier = if currentModifier then currentModifier.RewardMultiplier or 1 else 1
	forEachProfile(function(profile)
		local s = profile.session
		local participation = s.Harvests * rewards.ParticipationPerHarvest
			+ s.Plants * rewards.ParticipationPerPlant
			+ s.Damage * rewards.ParticipationPerDamage
		local result = {
			Victory = victory,
			Waves = wavesCompleted,
			WaveSpores = 0,
			VictorySpores = 0,
			ParticipationSpores = 0,
			Total = 0,
			Participated = participation >= rewards.MinParticipation,
		}
		if result.Participated then
			result.WaveSpores = math.floor(waveSpores(wavesCompleted) * multiplier)
			result.VictorySpores = if victory then rewards.VictoryBonus + rewards.VictoryBonusPerLevel * level else 0
			result.ParticipationSpores = math.min(math.floor(participation), rewards.ParticipationMax)
			result.Total = result.WaveSpores + result.VictorySpores + result.ParticipationSpores
		end

		local data = profile.data
		data.Spores += result.Total
		data.Stats.Rounds += 1
		if victory then
			data.Stats.Victories += 1
			data.Stats.BestLevel = math.max(data.Stats.BestLevel, level)
		end
		Progression.markDirty(profile)
		Net.fire(profile.player, "RoundResult", result)
		Progression.pushState(profile.player)
	end)
end

local function runResults(victory: boolean, wavesCompleted: number)
	setLighting("Day")
	RoundState.setPhase(if victory then "Victory" else "Defeat", Config.Rounds.ResultsTime)
	giveRewards(victory, wavesCompleted)

	local level = RoundState.get("Level")
	if victory and level < Config.Rounds.MaxLevel then
		RoundState.set("Level", level + 1)
		Net.notifyAll("Notify_LevelUp", level + 1)
	elseif not victory and level > 1 then
		RoundState.set("Level", level - 1)
		Net.notifyAll("Notify_LevelDown", level - 1)
	end

	-- Une sauvegarde par manche au maximum pour chaque joueur modifié
	Progression.saveAllDirty()
	waitForPhaseEnd()
end

-- Réanimation --------------------------------------------------------------------------------

function RoundManager.canRevive(): boolean
	return downed and revivesUsed < Config.Revive.MaxPerNight
end

-- Appelé par le serveur uniquement (spores validées ici, Robux validés par ProcessReceipt)
function RoundManager.revive(player: Player?): boolean
	if not RoundManager.canRevive() then
		return false
	end
	revivesUsed += 1
	revivedBy = player
	downed = false
	return true
end

local function onReviveWithSpores(player: Player)
	local profile = Progression.get(player)
	if not profile then
		return
	end
	if not RoundManager.canRevive() then
		Net.notify(player, "Notify_ReviveUnavailable")
		return
	end
	local price = Config.Revive.SporePrice
	if profile.data.Spores < price then
		Net.notify(player, "Notify_NotEnoughSpores")
		return
	end
	if RoundManager.revive(player) then
		profile.data.Spores -= price
		Progression.markDirty(profile)
		Progression.pushState(player)
	end
end

-- Actions joueur liées à la manche -------------------------------------------------------

local function onSetReady(player: Player, ready: any)
	if type(ready) ~= "boolean" or not RoundState.isPhase("Prep") then
		return
	end
	local profile = Progression.get(player)
	if not profile then
		return
	end
	profile.session.Ready = ready
	Progression.pushState(player)
	if allReady() then
		local skipAt = RoundState.now() + Config.Rounds.ReadySkipDelay
		if skipAt < RoundState.get("PhaseEndsAt") then
			RoundState.set("PhaseEndsAt", skipAt)
			Net.notifyAll("Notify_AllReady")
		end
	end
end

local function onUseRescue(player: Player)
	local profile = Progression.get(player)
	if not profile then
		return
	end
	if not RoundState.isPhase("Night") or RoundState.get("Downed") then
		Net.notify(player, "Notify_RescueNotNow")
		return
	end
	if RoundState.get("RescueUsed") then
		Net.notify(player, "Notify_RescueAlreadyUsed")
		return
	end
	if profile.data.RescueCharges <= 0 then
		Net.notify(player, "Notify_NoRescue")
		return
	end
	profile.data.RescueCharges -= 1
	Progression.markDirty(profile)
	RoundState.set("RescueUsed", true)
	local _, maxHealth = RoundState.getHeart()
	RoundState.healHeart(maxHealth * Config.Rescue.HealFraction)
	Net.notifyAll("Notify_RescueUsed", player.DisplayName)
	Progression.pushState(player)
end

-- Réapparition : près de la serre pendant le jour et la nuit, avec la vie maximale du joueur
local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		Progression.applyMaxHealth(player, true)
	end
	if RoundState.isPhase("Prep", "Night") then
		task.wait(0.1)
		if character.Parent then
			character:PivotTo(spawnCFrame())
		end
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
end

function RoundManager.init(worldInfo)
	world = worldInfo
	Players.RespawnTime = Config.Player.RespawnTime
	RoundState.set("Level", Config.Rounds.StartLevel)
	RoundState.set("Modifier", "")
	RoundState.set("Downed", false)
	RoundState.set("ReviveEndsAt", 0)
	EnemyManager.onCountChanged(updateEnemiesLeft)
	Net.on("SetReady", 0.3, onSetReady)
	Net.on("UseRescue", 1, onUseRescue)
	Net.on("ReviveWithSpores", 1, onReviveWithSpores)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Progression.onLoaded(function(profile)
		Progression.applyMaxHealth(profile.player, true)
	end)
end

function RoundManager.start()
	task.spawn(function()
		while true do
			if #Players:GetPlayers() == 0 then
				RoundState.setPhase("Waiting", 0)
				repeat
					task.wait(1)
				until #Players:GetPlayers() > 0
			end
			runIntermission()
			runPrep()
			local victory, wavesCompleted = runNight()
			runResults(victory, wavesCompleted)
		end
	end)
end

return RoundManager
