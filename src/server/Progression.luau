--[[
	Progression : données persistantes (spores, plantes débloquées, améliorations,
	sacoche, charges de secours) + données de session (sève, graine choisie,
	participation de la manche, passes possédés).

	Sauvegarde : DataStoreService, clé "player_<UserId>".
	- Si le chargement échoue, le joueur joue SANS sauvegarde pour la session
	  (on n'écrase jamais des données existantes avec des valeurs par défaut).
	- Sauvegarde au départ du joueur, à la fermeture du serveur, après chaque
	  manche et périodiquement, uniquement si quelque chose a changé.
	Limite connue du MVP : pas de verrou de session entre serveurs.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(script.Parent.Net)

local Progression = {}

export type Session = {
	Sap: number,
	Selected: string?,
	Harvests: number,
	Plants: number,
	Damage: number,
	Ready: boolean,
	Passes: { [string]: boolean },
	LastPlantAt: number,
}

export type Profile = {
	player: Player,
	userId: number,
	data: any,
	session: Session,
	canSave: boolean,
	dirty: boolean,
	pushQueued: boolean,
}

local profiles: { [Player]: Profile } = {}
local loadedCallbacks: { (Profile) -> () } = {}
local store: DataStore? = nil

local function defaultData()
	local unlocked, loadout = {}, {}
	for _, plant in Config.Plants do
		if plant.UnlockPrice == 0 then
			unlocked[plant.Id] = true
			if #loadout < Config.Loadout.BaseSlots then
				table.insert(loadout, plant.Id)
			end
		end
	end
	return {
		Version = Config.Data.SchemaVersion,
		Spores = 0,
		Unlocked = unlocked,
		Upgrades = {},
		Loadout = loadout,
		RescueCharges = 0,
		Receipts = {},
		Stats = { Rounds = 0, Victories = 0, BestLevel = 1 },
	}
end

-- Ne garde que des valeurs valides : protège contre des données corrompues ou anciennes
local function sanitize(raw: any)
	local data = defaultData()
	if type(raw) ~= "table" then
		return data
	end
	if type(raw.Spores) == "number" then
		data.Spores = math.max(0, math.floor(raw.Spores))
	end
	if type(raw.Unlocked) == "table" then
		for id, value in raw.Unlocked do
			if Config.PlantsById[id] and value == true then
				data.Unlocked[id] = true
			end
		end
	end
	if type(raw.Upgrades) == "table" then
		for id, level in raw.Upgrades do
			local upgrade = Config.UpgradesById[id]
			if upgrade and type(level) == "number" then
				data.Upgrades[id] = math.clamp(math.floor(level), 0, upgrade.MaxLevel)
			end
		end
	end
	if type(raw.Loadout) == "table" then
		local loadout = {}
		for _, id in raw.Loadout do
			if type(id) == "string" and data.Unlocked[id] and not table.find(loadout, id) then
				table.insert(loadout, id)
			end
		end
		if #loadout > 0 then
			data.Loadout = loadout
		end
	end
	if type(raw.RescueCharges) == "number" then
		data.RescueCharges = math.max(0, math.floor(raw.RescueCharges))
	end
	if type(raw.Receipts) == "table" then
		for _, receipt in raw.Receipts do
			if type(receipt) == "string" then
				table.insert(data.Receipts, receipt)
			end
		end
	end
	if type(raw.Stats) == "table" then
		for key, value in raw.Stats do
			if data.Stats[key] ~= nil and type(value) == "number" then
				data.Stats[key] = value
			end
		end
	end
	return data
end

local function isPermanentError(message: string): boolean
	message = string.lower(message)
	return string.find(message, "publish") ~= nil
		or string.find(message, "studioaccesstoapisnotallowed") ~= nil
		or string.find(message, "api services") ~= nil
		or string.find(message, "403") ~= nil
end

local function loadData(userId: number): (any, boolean)
	if not store then
		return nil, false
	end
	local key = Config.Data.KeyPrefix .. userId
	for attempt = 1, Config.Data.LoadRetries do
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key)
		end)
		if ok then
			return result, true
		end
		warn(string.format("[Progression] Échec du chargement (%d/%d) pour %d : %s", attempt, Config.Data.LoadRetries, userId, tostring(result)))
		if isPermanentError(tostring(result)) then
			break
		end
		task.wait(attempt * 1.5)
	end
	return nil, false
end

-- Statistiques dérivées des améliorations et passes ------------------------------

function Progression.upgradeLevel(profile: Profile, id: string): number
	return profile.data.Upgrades[id] or 0
end

function Progression.upgradeEffect(profile: Profile, id: string): number
	return Progression.upgradeLevel(profile, id) * Config.UpgradesById[id].Effect
end

function Progression.hasPass(profile: Profile, key: string): boolean
	return profile.session.Passes[key] == true
end

function Progression.loadoutSlots(profile: Profile): number
	local slots = Config.Loadout.BaseSlots + Progression.upgradeEffect(profile, "SeedPouch")
	if Progression.hasPass(profile, "ExtraSlotPass") then
		slots += 1
	end
	return math.min(slots, Config.Loadout.MaxSlots)
end

function Progression.activeLoadout(profile: Profile): { string }
	local active = {}
	for _, id in profile.data.Loadout do
		if #active >= Progression.loadoutSlots(profile) then
			break
		end
		if profile.data.Unlocked[id] then
			table.insert(active, id)
		end
	end
	return active
end

function Progression.harvestAmount(profile: Profile): number
	local amount = Config.Sap.HarvestAmount + Progression.upgradeEffect(profile, "RichHarvest")
	if Progression.hasPass(profile, "HarvestBonusPass") then
		local bonus = math.min(Config.Products.HarvestBonusPass.Bonus, Config.Limits.MaxPaidHarvestBonus)
		amount *= 1 + bonus
	end
	return amount
end

function Progression.thornDamageMultiplier(profile: Profile): number
	return 1 + Progression.upgradeEffect(profile, "SharpThorns")
end

function Progression.lanternHealMultiplier(profile: Profile): number
	return 1 + Progression.upgradeEffect(profile, "BrightLantern")
end

function Progression.startSap(profile: Profile): number
	return Config.Sap.StartAmount + Progression.upgradeEffect(profile, "SeedReserve")
end

function Progression.hasPetals(profile: Profile): boolean
	return Progression.upgradeLevel(profile, "GoldenPetals") > 0 or Progression.hasPass(profile, "PetalsPass")
end

function Progression.maxHealth(profile: Profile?): number
	local base = Config.Player.BaseMaxHealth
	if not profile then
		return base
	end
	return base + Progression.upgradeEffect(profile, "ToughBark")
end

-- Applique la vie maximale au personnage. refill = true : remet la vie au maximum (apparition).
function Progression.applyMaxHealth(player: Player, refill: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local newMax = Progression.maxHealth(profiles[player])
	local gained = newMax - humanoid.MaxHealth
	humanoid.MaxHealth = newMax
	if refill then
		humanoid.Health = newMax
	elseif gained > 0 and humanoid.Health > 0 then
		humanoid.Health = math.min(newMax, humanoid.Health + gained)
	end
end

-- Session de manche ---------------------------------------------------------------

function Progression.resetRound(profile: Profile)
	local s = profile.session
	s.Sap = Progression.startSap(profile)
	s.Harvests = 0
	s.Plants = 0
	s.Damage = 0
	s.Ready = false
	local active = Progression.activeLoadout(profile)
	if not s.Selected or not table.find(active, s.Selected) then
		s.Selected = active[1]
	end
end

function Progression.addSap(profile: Profile, amount: number)
	profile.session.Sap = math.min(profile.session.Sap + amount, Config.Sap.Max)
end

function Progression.addDamage(player: Player?, amount: number)
	if not player then
		return
	end
	local profile = profiles[player]
	if profile then
		profile.session.Damage += amount
	end
end

-- Accès et état client --------------------------------------------------------------

function Progression.get(player: Player): Profile?
	return profiles[player]
end

function Progression.all(): { [Player]: Profile }
	return profiles
end

function Progression.onLoaded(callback: (Profile) -> ())
	table.insert(loadedCallbacks, callback)
	for _, profile in profiles do
		task.spawn(callback, profile)
	end
end

function Progression.markDirty(profile: Profile)
	profile.dirty = true
end

local function buildState(profile: Profile)
	local unlocked = {}
	for id in profile.data.Unlocked do
		table.insert(unlocked, id)
	end
	local passes = {}
	for key, owned in profile.session.Passes do
		passes[key] = owned
	end
	return {
		Spores = profile.data.Spores,
		Sap = math.floor(profile.session.Sap),
		Selected = profile.session.Selected,
		Loadout = Progression.activeLoadout(profile),
		Slots = Progression.loadoutSlots(profile),
		Unlocked = unlocked,
		Upgrades = table.clone(profile.data.Upgrades),
		RescueCharges = profile.data.RescueCharges,
		Passes = passes,
		Ready = profile.session.Ready,
		CanSave = profile.canSave,
	}
end

-- Regroupe les envois : au plus un envoi d'état par image serveur et par joueur
function Progression.pushState(player: Player)
	local profile = profiles[player]
	if not profile or profile.pushQueued then
		return
	end
	profile.pushQueued = true
	task.defer(function()
		profile.pushQueued = false
		if profiles[player] == profile and player.Parent then
			Net.fire(player, "PlayerState", buildState(profile))
		end
	end)
end

-- Sauvegarde ----------------------------------------------------------------------

function Progression.saveNow(profile: Profile): boolean
	if not profile.canSave or not store then
		return false
	end
	local key = Config.Data.KeyPrefix .. profile.userId
	for attempt = 1, Config.Data.SaveRetries do
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function()
				-- Le UserId accompagne la donnée : facilite les demandes RGPD (RTBF)
				return profile.data, { profile.userId }
			end)
		end)
		if ok then
			profile.dirty = false
			return true
		end
		warn(string.format("[Progression] Échec de sauvegarde (%d/%d) pour %d : %s", attempt, Config.Data.SaveRetries, profile.userId, tostring(err)))
		if isPermanentError(tostring(err)) then
			break
		end
		task.wait(attempt)
	end
	return false
end

function Progression.saveIfDirty(profile: Profile)
	if profile.dirty then
		Progression.saveNow(profile)
	end
end

function Progression.saveAllDirty()
	for _, profile in profiles do
		task.spawn(Progression.saveIfDirty, profile)
	end
end

-- Cycle de vie des joueurs -----------------------------------------------------------

local function onPlayerAdded(player: Player)
	local raw, ok = loadData(player.UserId)
	if not player.Parent then
		return
	end
	local profile: Profile = {
		player = player,
		userId = player.UserId,
		data = sanitize(raw),
		session = {
			Sap = 0,
			Selected = nil,
			Harvests = 0,
			Plants = 0,
			Damage = 0,
			Ready = false,
			Passes = {},
			LastPlantAt = 0,
		},
		canSave = ok and store ~= nil,
		dirty = false,
		pushQueued = false,
	}
	Progression.resetRound(profile)
	profiles[player] = profile

	if not profile.canSave then
		Net.notify(player, if store then "Notify_DataLoadFailed" else "Notify_SaveUnavailable")
	end
	for _, callback in loadedCallbacks do
		task.spawn(callback, profile)
	end
	Progression.pushState(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	Progression.saveIfDirty(profile)
	profiles[player] = nil
end

function Progression.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.Data.StoreName)
	end)
	if ok then
		store = result
	else
		warn("[Progression] DataStore indisponible : " .. tostring(result))
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Net.on("RequestState", 1, function(player)
		Progression.pushState(player)
	end)

	-- Sauvegarde périodique (seulement les profils modifiés)
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveInterval)
			Progression.saveAllDirty()
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, profile in profiles do
			if profile.dirty then
				pending += 1
				task.spawn(function()
					Progression.saveNow(profile)
					pending -= 1
				end)
			end
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Progression
