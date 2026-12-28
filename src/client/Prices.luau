--[[
	Prices : récupère le prix Robux réel des produits configurés (Creator Dashboard),
	pour l'afficher sur les boutons. Rien n'est codé en dur : sans réponse de Roblox,
	le bouton affiche simplement « Acheter ».
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Prices = {}

local cache: { [string]: number | false } = {}
local pending: { [string]: boolean } = {}
local listeners: { () -> () } = {}

local function fetch(product): number?
	local infoType = if product.Kind == "GamePass" then Enum.InfoType.GamePass else Enum.InfoType.Product
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(product.Id, infoType)
	end)
	if not ok then
		ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(product.Id, infoType)
		end)
	end
	if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
		return info.PriceInRobux
	end
	return nil
end

-- Renvoie le prix s'il est connu ; sinon lance la récupération et prévient les écouteurs
function Prices.get(product): number?
	if not Config.isProductActive(product) then
		return nil
	end
	local key = product.Kind .. ":" .. product.Id
	local cached = cache[key]
	if cached ~= nil then
		return cached or nil
	end
	if not pending[key] then
		pending[key] = true
		task.spawn(function()
			cache[key] = fetch(product) or false
			for _, listener in listeners do
				task.spawn(listener)
			end
		end)
	end
	return nil
end

function Prices.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

return Prices
