--[[
	Monetization : achats Robux.
	- Packs de spores (Developer Products) : ajoutent des spores à la sauvegarde.
	- Secours (Developer Product) : +1 charge de secours.
	- Réanimation (Developer Product) : relève la serre quand le cœur est tombé.
	  Si la fenêtre de réanimation est déjà fermée quand le paiement arrive, l'achat
	  est converti en charge de secours : le joueur ne perd jamais ce qu'il a payé.
	- Game Passes : emplacement de sacoche, bonus de récolte plafonné, cosmétique.

	Tous les produits sont inactifs tant que Config.Products n'a pas d'ID réel et Enabled = true.

	Règles :
	- Le client peut seulement DEMANDER l'ouverture d'une fenêtre d'achat ; le serveur
	  vérifie que le produit est actif (et, pour la réanimation, qu'elle est possible).
	- Un achat n'est accordé que par des signaux serveur : ProcessReceipt (produits)
	  ou PromptGamePassPurchaseFinished côté serveur / UserOwnsGamePassAsync (passes).
	- Les reçus déjà traités sont mémorisés dans la sauvegarde (pas de double octroi) et
	  l'achat n'est validé qu'après une sauvegarde réussie.
	- Pas d'achats aléatoires, pas d'avantage contre d'autres joueurs.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(script.Parent.Net)
local Progression = require(script.Parent.Progression)

local Monetization = {}

-- Branché par Main : { canRevive = () -> boolean, revive = (Player) -> boolean }
local reviveHandler = nil

function Monetization.setReviveHandler(handler)
	reviveHandler = handler
end

local function activeProducts(kind: string)
	local list = {}
	for key, product in Config.Products do
		if product.Kind == kind and Config.isProductActive(product) then
			list[key] = product
		end
	end
	return list
end

local function refreshPasses(profile)
	for key, product in activeProducts("GamePass") do
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(profile.userId, product.Id)
		end)
		if ok then
			profile.session.Passes[key] = owns
		else
			warn("[Monetization] Vérification du pass impossible : " .. tostring(owns))
		end
	end
	Progression.pushState(profile.player)
end

-- Chaque octroi renvoie une fonction d'annulation (utilisée si la sauvegarde échoue)
-- et une clé de notification.
local function grant(profile, product): ((() -> ())?, string)
	local data = profile.data
	if product.Grant == "Spores" then
		local amount = product.Amount or 0
		data.Spores += amount
		return function()
			data.Spores -= amount
		end, "Notify_SporesBought"
	elseif product.Grant == "Revive" then
		if reviveHandler and reviveHandler.revive(profile.player) then
			-- La réanimation est un effet de manche : rien à annuler dans la sauvegarde
			return nil, "Notify_PurchaseThanks"
		end
		data.RescueCharges += 1
		return function()
			data.RescueCharges -= 1
		end, "Notify_ReviveConverted"
	else -- "Rescue"
		local charges = product.Charges or 1
		data.RescueCharges += charges
		return function()
			data.RescueCharges -= charges
		end, "Notify_PurchaseThanks"
	end
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and Progression.get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(profile.data.Receipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local product
	for _, candidate in activeProducts("DevProduct") do
		if candidate.Id == receipt.ProductId then
			product = candidate
		end
	end
	-- Sans sauvegarde possible, on ne valide pas : Roblox réessaiera plus tard
	if not product or not profile.canSave then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local undo, noticeKey = grant(profile, product)
	table.insert(profile.data.Receipts, purchaseId)
	while #profile.data.Receipts > Config.Data.MaxStoredReceipts do
		table.remove(profile.data.Receipts, 1)
	end
	Progression.markDirty(profile)

	if Progression.saveNow(profile) then
		Net.notify(player, noticeKey, product.Amount or 0)
		Progression.pushState(player)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- Échec de sauvegarde : on annule l'octroi, Roblox redemandera
	if undo then
		undo()
	end
	table.remove(profile.data.Receipts, table.find(profile.data.Receipts, purchaseId))
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function onPromptProduct(player: Player, key: any)
	local product = type(key) == "string" and Config.Products[key]
	if not Config.isProductActive(product) then
		Net.notify(player, "Notify_ProductDisabled")
		return
	end
	if product.Grant == "Revive" and not (reviveHandler and reviveHandler.canRevive()) then
		Net.notify(player, "Notify_ReviveUnavailable")
		return
	end
	if product.Kind == "GamePass" then
		MarketplaceService:PromptGamePassPurchase(player, product.Id)
	elseif product.Kind == "DevProduct" then
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end
end

function Monetization.init()
	Progression.onLoaded(refreshPasses)
	Net.on("PromptProduct", 1, onPromptProduct)

	-- Signal serveur (pas un message client) : on peut s'y fier
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local profile = Progression.get(player)
		if not profile then
			return
		end
		for key, product in activeProducts("GamePass") do
			if product.Id == passId then
				profile.session.Passes[key] = true
				Net.notify(player, "Notify_PurchaseThanks")
			end
		end
		Progression.pushState(player)
	end)

	if next(activeProducts("DevProduct")) ~= nil then
		MarketplaceService.ProcessReceipt = processReceipt
	end
end

return Monetization
