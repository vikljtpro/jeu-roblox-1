--[[
	Hud : interface principale (phase, minuterie, vague, cœur, monnaies, graines,
	actions, notifications, tutoriel, résultats). Chaque bouton visible déclenche
	une vraie action ; les boutons inutiles dans la phase en cours sont masqués.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local UiKit = require(script.Parent.UiKit)

local C = UiKit.Colors
local make, label, button, panel = UiKit.make, UiKit.label, UiKit.button, UiKit.panel

local Hud = {}
Hud.__index = Hud

local PHASE_COLORS = {
	Waiting = C.Muted,
	Intermission = C.Muted,
	Prep = C.Gold,
	Night = C.Night,
	Victory = Color3.fromRGB(120, 230, 140),
	Defeat = C.Danger,
}

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function Hud.new(gui: ScreenGui, actions)
	local self = setmetatable({}, Hud)
	self.gui = gui
	self.actions = actions
	self.scales = {}
	self.seedButtons = {}
	self.state = nil
	self.round = {}
	self.touch = false

	self:buildTop()
	self:buildCurrencies()
	self:buildMenu()
	self:buildSeeds()
	self:buildActions()
	self:buildToasts()
	self:buildTutorial()
	self:buildResults()
	self:buildRevive()
	-- Voile rouge bref quand le joueur est blessé
	self.vignette = make("Frame", { Name = "HurtFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(200, 20, 20), BackgroundTransparency = 1, ZIndex = 0, Active = false, Parent = gui })
	return self
end

-- Conteneur avec sa propre UIScale (l'échelle s'applique autour du point d'ancrage)
function Hud:container(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Parent = props.Parent or self.gui
	local frame = make("Frame", props)
	table.insert(self.scales, make("UIScale", { Parent = frame }))
	return frame
end

function Hud:setScale(scale: number)
	for _, uiScale in self.scales do
		uiScale.Scale = scale
	end
end

-- Haut de l'écran ---------------------------------------------------------------

function Hud:buildTop()
	local top = self:container({ Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(440, 96) })
	local box = panel({ Size = UDim2.fromScale(1, 1), Parent = top })
	self.phaseLabel = label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -140, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 26, Parent = box })
	self.timerLabel = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(120, 30), TextXAlignment = Enum.TextXAlignment.Right, MaxTextSize = 26, Parent = box })
	self.infoLabel = label({ Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Muted, Font = Enum.Font.Gotham, MaxTextSize = 18, Parent = box })

	local bar = make("Frame", { Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -24, 0, 26), BackgroundColor3 = Color3.fromRGB(40, 40, 40), Parent = box }, { UiKit.corner(8) })
	self.heartFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 220, 120), Parent = bar }, { UiKit.corner(8) })
	self.heartLabel = label({ Size = UDim2.fromScale(1, 1), ZIndex = 2, MaxTextSize = 18, Parent = bar })

	local objective = panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.fromOffset(600, 54), BackgroundColor3 = C.PanelSoft, Parent = top })
	self.objectiveLabel = label({ Size = UDim2.fromScale(1, 1), Font = Enum.Font.Gotham, MaxTextSize = 17, Parent = objective })
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = self.objectiveLabel })
end

function Hud:buildCurrencies()
	local box = self:container({ Name = "Currencies", Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(200, 130) })
	local inner = panel({ Size = UDim2.fromOffset(200, 104), Parent = box })
	self.sporesLabel = label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, MaxTextSize = 22, Parent = inner })
	self.sapLabel = label({ Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Sap, MaxTextSize = 22, Parent = inner })
	-- Barre de vie du joueur
	local hpBar = make("Frame", { Name = "HealthBar", Position = UDim2.fromOffset(12, 68), Size = UDim2.new(1, -24, 0, 26), BackgroundColor3 = Color3.fromRGB(40, 40, 40), Parent = inner }, { UiKit.corner(8) })
	self.hpFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(235, 80, 90), Parent = hpBar }, { UiKit.corner(8) })
	self.hpLabel = label({ Size = UDim2.fromScale(1, 1), ZIndex = 2, MaxTextSize = 16, Text = "", Parent = hpBar })
	self.saveWarning = label({ Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 0, 18), Text = Strings.get("Hud_NoSave"), TextColor3 = C.Danger, Font = Enum.Font.Gotham, MaxTextSize = 14, Visible = false, Parent = box })
end

function Hud:setHealth(health: number, maxHealth: number)
	local ratio = if maxHealth > 0 then math.clamp(health / maxHealth, 0, 1) else 0
	self.hpFill.Size = UDim2.fromScale(ratio, 1)
	self.hpFill.BackgroundColor3 = Color3.fromRGB(120, 30, 40):Lerp(Color3.fromRGB(235, 80, 90), ratio)
	self.hpLabel.Text = Strings.get("Hud_Health", math.ceil(health), math.floor(maxHealth))
end

function Hud:hurtFlash()
	self.vignette.BackgroundTransparency = 0.7
	TweenService:Create(self.vignette, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
end

function Hud:buildMenu()
	local box = self:container({ Name = "Menu", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(160, 170) })
	make("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Parent = box })
	self.shopButton = button({ Name = "ShopButton", Text = Strings.get("Button_Shop"), Size = UDim2.fromOffset(160, 48), BackgroundColor3 = C.Gold, TextColor3 = Color3.fromRGB(40, 30, 10), LayoutOrder = 1, Parent = box })
	self.helpButton = button({ Text = Strings.get("Button_Help"), Size = UDim2.fromOffset(160, 40), BackgroundColor3 = C.Blue, LayoutOrder = 2, Parent = box })
	self.readyButton = button({ Text = Strings.get("Button_Ready"), Size = UDim2.fromOffset(160, 48), LayoutOrder = 3, Visible = false, Parent = box })

	self.shopButton.Activated:Connect(function()
		self.actions.toggleShop()
	end)
	self.helpButton.Activated:Connect(function()
		self:showTutorial()
	end)
	self.readyButton.Activated:Connect(function()
		self.actions.setReady(not (self.state and self.state.Ready))
	end)
end

-- Graines -----------------------------------------------------------------------

function Hud:buildSeeds()
	self.seedBar = self:container({ Name = "Seeds", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(480, 96) })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.seedBar })
end

function Hud:rebuildSeeds()
	for _, item in self.seedButtons do
		item.button:Destroy()
	end
	self.seedButtons = {}
	if not self.state then
		return
	end
	for index, plantId in self.state.Loadout do
		local def = Config.PlantsById[plantId]
		if def then
			local seed = make("TextButton", { Text = "", Size = UDim2.fromOffset(88, 92), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.1, AutoButtonColor = true, LayoutOrder = index, Parent = self.seedBar }, { UiKit.corner(12) })
			local stroke = UiKit.stroke(C.Stroke, 2)
			stroke.Parent = seed
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = def.Color, Parent = seed }, { UiKit.corner(14) })
			local rarity = Config.Rarities[def.Rarity or "Common"]
			label({ Position = UDim2.fromOffset(4, 38), Size = UDim2.new(1, -8, 0, 30), Text = Strings.get(def.NameKey), TextColor3 = if def.Rarity == "Uncommon" then rarity.Color else C.Text, MaxTextSize = 15, Parent = seed })
			label({ Position = UDim2.fromOffset(4, 68), Size = UDim2.new(1, -8, 0, 18), Text = Strings.get("Hud_SeedCost", def.Cost), TextColor3 = C.Sap, Font = Enum.Font.Gotham, MaxTextSize = 14, Parent = seed })
			local key = label({ Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(18, 18), Text = tostring(index), TextColor3 = C.Muted, MaxTextSize = 14, Visible = not self.touch, Parent = seed })
			seed.Activated:Connect(function()
				self.actions.selectSeed(plantId)
			end)
			table.insert(self.seedButtons, { button = seed, stroke = stroke, def = def, key = key })
		end
	end
	self:refreshSeeds()
end

function Hud:refreshSeeds()
	if not self.state then
		return
	end
	for _, item in self.seedButtons do
		local selected = self.state.Selected == item.def.Id
		local affordable = self.state.Sap >= item.def.Cost
		item.stroke.Color = if selected then C.Gold else C.Stroke
		item.stroke.Thickness = if selected then 4 else 2
		item.button.BackgroundTransparency = if affordable then 0.1 else 0.45
		item.key.Visible = not self.touch
	end
end

-- Actions -----------------------------------------------------------------------

function Hud:buildActions()
	self.actionBox = self:container({ Name = "Actions", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(120, 190) })
	self.strikeButton = button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(116, 116), Text = Strings.get("Button_Strike"), BackgroundColor3 = C.Danger, MaxTextSize = 22, Visible = false, Parent = self.actionBox })
	self.strikeButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	self.rescueButton = button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(120, 54), Text = "", BackgroundColor3 = Color3.fromRGB(80, 170, 150), MaxTextSize = 18, Visible = false, Parent = self.actionBox })

	self.strikeButton.Activated:Connect(function()
		self.actions.strike()
	end)
	self.rescueButton.Activated:Connect(function()
		self.actions.useRescue()
	end)
end

function Hud:pulseStrike()
	local b = self.strikeButton
	b.BackgroundColor3 = Color3.fromRGB(255, 200, 120)
	TweenService:Create(b, TweenInfo.new(0.35), { BackgroundColor3 = C.Danger }):Play()
end

function Hud:setTouch(isTouch: boolean)
	self.touch = isTouch
	-- Sur écran tactile, on laisse la place au bouton de saut de Roblox
	self.actionBox.Position = if isTouch then UDim2.new(1, -175, 1, -16) else UDim2.new(1, -16, 1, -16)
	self.strikeButton.Text = Strings.get("Button_Strike") .. (if isTouch then "" else "\n(F)")
	self:refreshSeeds()
end

-- Notifications -------------------------------------------------------------------

function Hud:buildToasts()
	self.toastBox = self:container({ Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.3, 0), Size = UDim2.fromOffset(520, 200) })
	make("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.toastBox })
	self.toastCount = 0
end

function Hud:toast(text: string)
	self.toastCount += 1
	local toasts = {}
	for _, child in self.toastBox:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(toasts, child)
		end
	end
	if #toasts >= 4 then
		table.sort(toasts, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		toasts[1]:Destroy()
	end
	local toast = label({
		Text = text,
		Size = UDim2.fromOffset(520, 38),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		MaxTextSize = 19,
		LayoutOrder = self.toastCount,
		Parent = self.toastBox,
	})
	UiKit.corner(10).Parent = toast
	task.delay(3.2, function()
		if toast.Parent then
			local info = TweenInfo.new(0.4)
			TweenService:Create(toast, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			task.wait(0.4)
			toast:Destroy()
		end
	end)
end

-- Fenêtres --------------------------------------------------------------------------

function Hud:modal(name: string, width: number, height: number)
	local box = self:container({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height), Visible = false, ZIndex = 10 })
	local inner = panel({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.04, Parent = box })
	return box, inner
end

function Hud:buildTutorial()
	local box, inner = self:modal("Tutorial", 620, 400)
	self.tutorial = box
	label({ Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 40), Text = Strings.get("Tutorial_Title"), TextColor3 = C.Gold, MaxTextSize = 28, Parent = inner })
	label({ Position = UDim2.fromOffset(24, 62), Size = UDim2.new(1, -48, 1, -140), Text = Strings.get("Tutorial_Body"), RichText = true, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 20, Parent = inner })
	local start = button({ Name = "StartButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(240, 54), Text = Strings.get("Button_Start"), MaxTextSize = 24, Parent = inner })
	start.Activated:Connect(function()
		box.Visible = false
	end)
end

function Hud:showTutorial()
	self.actions.closeShop()
	self.tutorial.Visible = true
end

function Hud:buildResults()
	local box, inner = self:modal("Results", 480, 300)
	self.results = box
	self.resultTitle = label({ Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 40), MaxTextSize = 28, Parent = inner })
	self.resultBody = label({ Position = UDim2.fromOffset(24, 62), Size = UDim2.new(1, -48, 1, -140), Font = Enum.Font.Gotham, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 20, Parent = inner })
	local close = button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(200, 50), Text = Strings.get("Button_Close"), Parent = inner })
	close.Activated:Connect(function()
		box.Visible = false
	end)
end

function Hud:showResult(result)
	self.resultTitle.Text = Strings.get(if result.Victory then "Result_Victory" else "Result_Defeat")
	self.resultTitle.TextColor3 = if result.Victory then PHASE_COLORS.Victory else C.Danger
	local lines = {}
	if result.Participated then
		table.insert(lines, Strings.get("Result_Waves", result.Waves, result.WaveSpores))
		if result.VictorySpores > 0 then
			table.insert(lines, Strings.get("Result_VictoryBonus", result.VictorySpores))
		end
		table.insert(lines, Strings.get("Result_Participation", result.ParticipationSpores))
		table.insert(lines, "")
		table.insert(lines, Strings.get("Result_Total", result.Total))
	else
		table.insert(lines, Strings.get("Result_NoParticipation"))
	end
	self.resultBody.Text = table.concat(lines, "\n")
	self.tutorial.Visible = false
	self.results.Visible = true
end

-- Fenêtre de réanimation (affichée à tous quand le cœur tombe)
function Hud:buildRevive()
	local box, inner = self:modal("Revive", 520, 300)
	self.revive = box
	label({ Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 40), Text = Strings.get("Revive_Title"), TextColor3 = C.Danger, MaxTextSize = 30, Parent = inner })
	label({ Position = UDim2.fromOffset(24, 58), Size = UDim2.new(1, -48, 0, 50), Text = Strings.get("Revive_Body"), Font = Enum.Font.Gotham, MaxTextSize = 19, Parent = inner })
	self.reviveTimer = label({ Position = UDim2.fromOffset(24, 110), Size = UDim2.new(1, -48, 0, 34), Text = "", TextColor3 = C.Gold, MaxTextSize = 26, Parent = inner })
	self.reviveSpores = button({ Name = "ReviveSpores", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(320, 52), Text = Strings.get("Revive_Spores", Config.Revive.SporePrice), BackgroundColor3 = C.Accent, MaxTextSize = 22, Parent = inner })
	self.reviveRobux = button({ Name = "ReviveRobux", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(320, 52), Text = Strings.get("Revive_Robux"), BackgroundColor3 = Color3.fromRGB(40, 160, 90), MaxTextSize = 22, Parent = inner })
	-- Le bouton Robux n'existe que si le produit est réellement configuré
	self.reviveRobux.Visible = Config.isProductActive(Config.Products.ReviveProduct)
	if not self.reviveRobux.Visible then
		-- Fenêtre plus compacte quand seule l'option en spores existe
		box.Size = UDim2.fromOffset(520, 240)
		self.reviveSpores.Position = UDim2.new(0.5, 0, 1, -16)
	end
	self.reviveSpores.Activated:Connect(function()
		self.actions.reviveWithSpores()
	end)
	self.reviveRobux.Activated:Connect(function()
		self.actions.reviveWithRobux()
	end)
end

function Hud:setRobuxRevivePrice(price: number?)
	self.reviveRobux.Text = if price then Strings.get("Revive_RobuxPrice", price) else Strings.get("Revive_Robux")
end

-- Mises à jour ------------------------------------------------------------------------

function Hud:setPlayerState(state)
	local previous = self.state
	self.state = state
	self.sporesLabel.Text = Strings.get("Hud_Spores", state.Spores)
	self.sapLabel.Text = Strings.get("Hud_Sap", state.Sap)
	self.saveWarning.Visible = not state.CanSave

	local loadoutChanged = not previous or table.concat(previous.Loadout, ",") ~= table.concat(state.Loadout, ",")
	if loadoutChanged then
		self:rebuildSeeds()
	else
		self:refreshSeeds()
	end
	self:refreshButtons()
end

function Hud:setRound(round)
	local phaseChanged = self.round.Phase ~= round.Phase
	self.round = round
	local phase = round.Phase or "Waiting"
	self.phaseLabel.Text = Strings.get("Phase_" .. phase)
	self.phaseLabel.TextColor3 = PHASE_COLORS[phase] or C.Text
	local objective = Strings.get("Objective_" .. phase)
	-- Modificateur de nuit annoncé dès la pause, jusqu'à la fin de la nuit
	if round.Modifier and round.Modifier ~= "" and (phase == "Intermission" or phase == "Prep" or phase == "Night") then
		for _, modifier in Config.NightModifiers.List do
			if modifier.Id == round.Modifier then
				objective = "🌙 " .. Strings.get(modifier.NameKey) .. "\n" .. objective
			end
		end
	end
	self.objectiveLabel.Text = objective

	local info
	if phase == "Night" then
		info = Strings.get("Hud_Wave", round.Wave or 0, round.WaveCount or 0) .. "   •   " .. Strings.get("Hud_Enemies", round.EnemiesLeft or 0)
	else
		info = Strings.get("Hud_WavesPlanned", round.WaveCount or 0)
	end
	self.infoLabel.Text = info .. "   •   " .. Strings.get("Hud_Level", round.Level or 1)

	local health, max = round.HeartHealth or 0, math.max(round.HeartMax or 1, 1)
	local ratio = math.clamp(health / max, 0, 1)
	self.heartFill.Size = UDim2.fromScale(ratio, 1)
	self.heartFill.BackgroundColor3 = Color3.fromRGB(230, 70, 70):Lerp(Color3.fromRGB(90, 220, 120), ratio)
	self.heartLabel.Text = Strings.get("Hud_Heart", math.ceil(health), max)

	if phaseChanged and phase == "Intermission" then
		self.results.Visible = false
	end
	local downed = round.Downed == true and phase == "Night"
	if downed and not self.revive.Visible then
		self.actions.closeShop()
		self.tutorial.Visible = false
	end
	self.revive.Visible = downed
	self:refreshButtons()
end

function Hud:updateTimer(now: number)
	local endsAt = self.round.PhaseEndsAt or 0
	self.timerLabel.Text = if self.round.Phase == "Waiting" then "" else formatTime(endsAt - now)
	if self.revive.Visible then
		self.reviveTimer.Text = Strings.get("Revive_Timer", math.max(0, math.ceil((self.round.ReviveEndsAt or 0) - now)))
	end
end

function Hud:refreshButtons()
	local phase = self.round.Phase
	local state = self.state
	self.readyButton.Visible = phase == "Prep" and state ~= nil
	if state then
		self.readyButton.Text = Strings.get(if state.Ready then "Button_ReadyDone" else "Button_Ready")
		self.readyButton.BackgroundColor3 = if state.Ready then C.Disabled else C.Accent
	end
	self.strikeButton.Visible = phase == "Night"
	local canRescue = phase == "Night" and state ~= nil and state.RescueCharges > 0 and not self.round.RescueUsed
	self.rescueButton.Visible = canRescue
	if state then
		self.rescueButton.Text = Strings.get("Button_Rescue", state.RescueCharges)
	end
	self.seedBar.Visible = phase == "Intermission" or phase == "Prep" or phase == "Night"
end

function Hud:seedAt(index: number): string?
	return self.state and self.state.Loadout[index]
end

return Hud
