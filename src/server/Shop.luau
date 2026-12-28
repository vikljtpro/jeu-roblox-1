--[[
	Shop : achats en spores (améliorations, déblocage de graines, charges de secours)
	et gestion de la sacoche. Tout est vérifié ici : le client n'envoie qu'un identifiant.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Net)
local RoundState = require(script.Parent.RoundState)
local Progression = require(script.Parent.Progression)

local Shop = {}

local function spend(profile, price: number): boolean
	if profile.data.Spores < price then
		Net.notify(profile.player, "Notify_NotEnoughSpores")
		return false
	end
	profile.data.Spores -= price
	Progression.markDirty(profile)
	return true
end

local function onBuyUpgrade(player: Player, upgradeId: any)
	local upgrade = type(upgradeId) == "string" and Config.UpgradesById[upgradeId]
	local profile = Progression.get(player)
	if not upgrade or not profile then
		return
	end
	local level = Progression.upgradeLevel(profile, upgrade.Id)
	if level >= upgrade.MaxLevel then
		Net.notify(player, "Notify_MaxLevel")
		return
	end
	if not spend(profile, Config.upgradePrice(upgrade, level)) then
		return
	end
	profile.data.Upgrades[upgrade.Id] = level + 1
	if upgrade.Id == "ToughBark" then
		Progression.applyMaxHealth(player, false)
	end
	Net.notify(player, "Notify_Bought", Strings.get(upgrade.NameKey))
	Progression.pushState(player)
end

local function onUnlockPlant(player: Player, plantId: any)
	local plant = type(plantId) == "string" and Config.PlantsById[plantId]
	local profile = Progression.get(player)
	if not plant or not profile or profile.data.Unlocked[plant.Id] then
		return
	end
	if not spend(profile, plant.UnlockPrice) then
		return
	end
	profile.data.Unlocked[plant.Id] = true
	if #profile.data.Loadout < Progression.loadoutSlots(profile) then
		table.insert(profile.data.Loadout, plant.Id)
	end
	Net.notify(player, "Notify_Unlocked", Strings.get(plant.NameKey))
	Progression.pushState(player)
end

local function onToggleLoadout(player: Player, plantId: any)
	local plant = type(plantId) == "string" and Config.PlantsById[plantId]
	local profile = Progression.get(player)
	if not plant or not profile or not profile.data.Unlocked[plant.Id] then
		return
	end
	if RoundState.isPhase("Night") then
		Net.notify(player, "Notify_LoadoutLocked")
		return
	end
	local loadout = profile.data.Loadout
	local active = Progression.activeLoadout(profile)
	if table.find(active, plant.Id) then
		if #active <= 1 then
			Net.notify(player, "Notify_LoadoutMin")
			return
		end
		table.remove(loadout, table.find(loadout, plant.Id))
	else
		-- Retire d'abord les graines hors emplacements (ex. après la fin d'un pass)
		for i = #loadout, 1, -1 do
			if not table.find(active, loadout[i]) then
				table.remove(loadout, i)
			end
		end
		if #loadout >= Progression.loadoutSlots(profile) then
			Net.notify(player, "Notify_LoadoutFull")
			return
		end
		table.insert(loadout, plant.Id)
	end
	Progression.markDirty(profile)
	local newActive = Progression.activeLoadout(profile)
	if not table.find(newActive, profile.session.Selected) then
		profile.session.Selected = newActive[1]
	end
	Progression.pushState(player)
end

local function onBuyRescue(player: Player)
	local profile = Progression.get(player)
	if not profile then
		return
	end
	if profile.data.RescueCharges >= Config.Rescue.MaxChargesFromSpores then
		Net.notify(player, "Notify_RescueMax")
		return
	end
	if not spend(profile, Config.Rescue.SporePrice) then
		return
	end
	profile.data.RescueCharges += 1
	Net.notify(player, "Notify_Bought", Strings.get("Product_Rescue_Name"))
	Progression.pushState(player)
end

function Shop.init()
	Net.on("BuyUpgrade", 0.3, onBuyUpgrade)
	Net.on("UnlockPlant", 0.3, onUnlockPlant)
	Net.on("ToggleLoadout", 0.2, onToggleLoadout)
	Net.on("BuyRescue", 0.5, onBuyRescue)
end

return Shop
