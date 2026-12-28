--[[
	ShopPanel : boutique (graines, sacoche, améliorations, secours, et Robux
	uniquement si un produit est réellement activé dans Config.Products).
	Les boutons envoient une DEMANDE au serveur, qui vérifie et décide.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local UiKit = require(script.Parent.UiKit)
local Prices = require(script.Parent.Prices)

local C = UiKit.Colors
local make, label, button = UiKit.make, UiKit.label, UiKit.button

local ShopPanel = {}
ShopPanel.__index = ShopPanel

function ShopPanel.new(hud, remotes)
	local self = setmetatable({}, ShopPanel)
	self.remotes = remotes
	self.state = nil
	self.order = 0

	local box, inner = hud:modal("Shop", 700, 470)
	self.box = box
	label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -160, 0, 40), Text = Strings.get("Shop_Title"), TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 28, Parent = inner })
	local close = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(120, 40), Text = Strings.get("Button_Close"), BackgroundColor3 = C.Blue, Parent = inner })
	close.Activated:Connect(function()
		self:close()
	end)

	self.list = make("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 60),
		Size = UDim2.new(1, -28, 1, -74),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = inner,
	})
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.list })
	Prices.onChanged(function()
		if self:isOpen() then
			self:render()
		end
	end)
	return self
end

function ShopPanel:isOpen(): boolean
	return self.box.Visible
end

function ShopPanel:open()
	self.box.Visible = true
	self:render()
end

function ShopPanel:close()
	self.box.Visible = false
end

function ShopPanel:toggle()
	if self:isOpen() then
		self:close()
	else
		self:open()
	end
end

function ShopPanel:setState(state)
	self.state = state
	if self:isOpen() then
		self:render()
	end
end

-- Construction des lignes ---------------------------------------------------------

function ShopPanel:nextOrder(): number
	self.order += 1
	return self.order
end

function ShopPanel:header(text: string)
	label({ Size = UDim2.new(1, -10, 0, 34), Text = text, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, LayoutOrder = self:nextOrder(), Parent = self.list })
end

-- Une ligne : titre + description à gauche, bouton d'action à droite (ou texte d'état)
function ShopPanel:row(title: string, description: string, actionText: string?, enabled: boolean, onClick: (() -> ())?)
	local row = make("Frame", { Size = UDim2.new(1, -10, 0, 64), BackgroundColor3 = C.PanelSoft, BackgroundTransparency = 0.2, LayoutOrder = self:nextOrder(), Parent = self.list }, { UiKit.corner(10) })
	label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -230, 0, 24), Text = title, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 19, Parent = row })
	label({ Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -230, 0, 28), Text = description, TextColor3 = C.Muted, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, Parent = row })
	if actionText then
		if onClick then
			local action = button({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(200, 46),
				Text = actionText,
				BackgroundColor3 = if enabled then C.Accent else C.Disabled,
				MaxTextSize = 17,
				Parent = row,
			})
			action.Activated:Connect(onClick)
		else
			label({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(200, 40), Text = actionText, TextColor3 = C.Muted, MaxTextSize = 17, Parent = row })
		end
	end
end

local function plantStats(def): string
	if def.Role == "Attack" then
		return Strings.get("Shop_PlantStats_Attack", def.Damage, def.Range)
	elseif def.Role == "Heal" then
		return Strings.get("Shop_PlantStats_Heal", def.HealPerSecond)
	elseif def.Role == "Poison" then
		return Strings.get("Shop_PlantStats_Poison", def.DamagePerSecond, def.Range)
	elseif def.Role == "HealPlayers" then
		return Strings.get("Shop_PlantStats_HealPlayers", def.HealPerSecond, def.Range)
	else
		return Strings.get("Shop_PlantStats_Slow", math.round((1 - def.SlowFactor) * 100), def.Range)
	end
end

function ShopPanel:render()
	for _, child in self.list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	self.order = 0
	local state = self.state
	if not state then
		return
	end
	local remotes = self.remotes

	-- Graines et sacoche
	self:header(Strings.get("Shop_SectionSeeds") .. "  —  " .. Strings.get("Shop_Pouch", #state.Loadout, state.Slots))
	for _, def in Config.Plants do
		local title = Strings.get(def.NameKey) .. "  (" .. Strings.get("Hud_SeedCost", def.Cost) .. ")"
		if def.Rarity and def.Rarity ~= "Common" then
			title ..= "  ·  " .. Strings.get(Config.Rarities[def.Rarity].NameKey)
		end
		local description = Strings.get(def.DescKey) .. " " .. plantStats(def)
		if table.find(state.Unlocked, def.Id) then
			local inBag = table.find(state.Loadout, def.Id) ~= nil
			self:row(title, description, Strings.get(if inBag then "Shop_InBag" else "Shop_AddToBag"), not inBag, function()
				remotes.ToggleLoadout:FireServer(def.Id)
			end)
		else
			self:row(title, description, Strings.get("Shop_Unlock", def.UnlockPrice), state.Spores >= def.UnlockPrice, function()
				remotes.UnlockPlant:FireServer(def.Id)
			end)
		end
	end

	-- Améliorations
	self:header(Strings.get("Shop_SectionUpgrades"))
	for _, upgrade in Config.Upgrades do
		local level = state.Upgrades[upgrade.Id] or 0
		local title = Strings.get(upgrade.NameKey) .. "  " .. Strings.get("Shop_Level", level, upgrade.MaxLevel)
		if level >= upgrade.MaxLevel then
			self:row(title, Strings.get(upgrade.DescKey), Strings.get("Shop_Max"), false, nil)
		else
			local price = Config.upgradePrice(upgrade, level)
			self:row(title, Strings.get(upgrade.DescKey), Strings.get("Shop_Buy", price), state.Spores >= price, function()
				remotes.BuyUpgrade:FireServer(upgrade.Id)
			end)
		end
	end

	-- Secours
	self:header(Strings.get("Shop_SectionRescue"))
	local rescueDesc = Strings.get("Shop_RescueDesc", math.round(Config.Rescue.HealFraction * 100), state.RescueCharges)
	if state.RescueCharges >= Config.Rescue.MaxChargesFromSpores then
		self:row(Strings.get("Product_Rescue_Name"), rescueDesc, Strings.get("Shop_Max"), false, nil)
	else
		self:row(Strings.get("Product_Rescue_Name"), rescueDesc, Strings.get("Shop_Buy", Config.Rescue.SporePrice), state.Spores >= Config.Rescue.SporePrice, function()
			remotes.BuyRescue:FireServer()
		end)
	end

	-- Robux : section affichée seulement si au moins un produit est réellement actif
	local robuxProducts = {}
	for key, product in Config.Products do
		if Config.isProductActive(product) and not product.HiddenInShop then
			table.insert(robuxProducts, { key = key, product = product })
		end
	end
	table.sort(robuxProducts, function(a, b)
		return (a.product.Order or 0) < (b.product.Order or 0)
	end)
	if #robuxProducts > 0 then
		self:header(Strings.get("Shop_SectionRobux"))
		for _, entry in robuxProducts do
			local product = entry.product
			local owned = product.Kind == "GamePass" and state.Passes[entry.key] == true
			if owned then
				self:row(Strings.get(product.NameKey), Strings.get(product.DescKey), Strings.get("Shop_Owned"), false, nil)
			else
				local price = Prices.get(product)
				local priceText = if price then Strings.get("Shop_RobuxPrice", price) else Strings.get("Shop_RobuxBuy")
				self:row(Strings.get(product.NameKey), Strings.get(product.DescKey), priceText, true, function()
					remotes.PromptProduct:FireServer(entry.key)
				end)
			end
		end
	end
end

return ShopPanel
