--[[
	Point d'entrée client : construit l'interface et la relie au serveur.
	Le client n'envoie que des intentions (choisir une graine, frapper, acheter...).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)
local Config = require(Shared.Config)
local Hud = require(script.Parent.Hud)
local ShopPanel = require(script.Parent.ShopPanel)
local UiKit = require(script.Parent.UiKit)
local Prices = require(script.Parent.Prices)

local player = Players.LocalPlayer
local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local roundFolder = ReplicatedStorage:WaitForChild("RoundState")

local remotes = {}
for _, name in { "SelectSeed", "ToggleLoadout", "BuyUpgrade", "UnlockPlant", "Strike", "UseRescue", "BuyRescue", "PromptProduct", "SetReady", "RequestState", "ReviveWithSpores", "PlayerState", "Notify", "RoundResult" } do
	remotes[name] = remotesFolder:WaitForChild(name)
end

local gui = Instance.new("ScreenGui")
gui.Name = "SerreHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local shop
local lastStrike = 0

local hud = Hud.new(gui, {
	selectSeed = function(plantId)
		remotes.SelectSeed:FireServer(plantId)
	end,
	strike = function()
		-- Petit délai local pour éviter d'inonder le serveur (qui vérifie de son côté)
		local now = os.clock()
		if now - lastStrike < 0.45 then
			return
		end
		lastStrike = now
		remotes.Strike:FireServer()
	end,
	useRescue = function()
		remotes.UseRescue:FireServer()
	end,
	setReady = function(ready)
		remotes.SetReady:FireServer(ready)
	end,
	toggleShop = function()
		shop:toggle()
	end,
	closeShop = function()
		if shop then
			shop:close()
		end
	end,
	reviveWithSpores = function()
		remotes.ReviveWithSpores:FireServer()
	end,
	reviveWithRobux = function()
		remotes.PromptProduct:FireServer("ReviveProduct")
	end,
})
shop = ShopPanel.new(hud, remotes)

-- Échelle selon la taille d'écran
local camera = Workspace.CurrentCamera
local function rescale()
	hud:setScale(UiKit.computeScale(camera.ViewportSize))
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

-- Disposition selon le mode d'entrée préféré (tactile / clavier-souris / manette)
local function updateInputMode()
	hud:setTouch(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateInputMode)
updateInputMode()

-- État du joueur et de la manche
remotes.PlayerState.OnClientEvent:Connect(function(state)
	hud:setPlayerState(state)
	shop:setState(state)
end)

remotes.Notify.OnClientEvent:Connect(function(key, ...)
	if type(key) == "string" then
		hud:toast(Strings.get(key, ...))
	end
end)

remotes.RoundResult.OnClientEvent:Connect(function(result)
	if type(result) == "table" then
		shop:close()
		hud:showResult(result)
	end
end)

local function pushRound()
	hud:setRound(roundFolder:GetAttributes())
end
roundFolder.AttributeChanged:Connect(pushRound)
pushRound()

-- Raccourcis clavier (les boutons à l'écran restent la référence sur mobile)
local SEED_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local seedIndex = SEED_KEYS[input.KeyCode]
	if seedIndex then
		local plantId = hud:seedAt(seedIndex)
		if plantId then
			remotes.SelectSeed:FireServer(plantId)
		end
	elseif input.KeyCode == Enum.KeyCode.F and hud.strikeButton.Visible then
		hud:pulseStrike()
		hud.actions.strike()
	elseif input.KeyCode == Enum.KeyCode.B then
		shop:toggle()
	end
end)

-- Minuterie affichée (calculée localement à partir de l'heure serveur)
task.spawn(function()
	while true do
		hud:updateTimer(Workspace:GetServerTimeNow())
		task.wait(0.2)
	end
end)

-- Vie du joueur : notre barre remplace celle de Roblox
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)
local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	local last = humanoid.Health
	local function update()
		hud:setHealth(humanoid.Health, humanoid.MaxHealth)
		if humanoid.Health < last - 0.5 then
			hud:hurtFlash()
		end
		last = humanoid.Health
	end
	humanoid.HealthChanged:Connect(update)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
	humanoid.Died:Connect(function()
		hud:toast(Strings.get("Notify_PlayerDown"))
	end)
	update()
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

-- Prix Robux réel de la réanimation (si le produit est configuré)
local function refreshRevivePrice()
	hud:setRobuxRevivePrice(Prices.get(Config.Products.ReviveProduct))
end
Prices.onChanged(refreshRevivePrice)
refreshRevivePrice()

remotes.RequestState:FireServer()
hud:showTutorial()
