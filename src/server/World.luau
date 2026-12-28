--[[
	World : construit les éléments de JEU de la carte (cœur, parcelles, champignons,
	failles, panneau du lobby) et délègue l'esthétique à Decor.
	La disposition se règle dans Config.Map.

	Si Workspace contient déjà un dossier "SerreAssiegee" (décor retouché dans Studio
	puis sauvegardé), il est réutilisé tel quel. Pour régénérer la carte, supprimer ce
	dossier (et le terrain si besoin).
	Structure attendue : Plots (parcelles + ProximityPrompt), Nodes (modèles avec une
	pièce "Cap" + prompt), Heart (pièce + BillboardGui "HealthGui"), Gates (failles).
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Build = require(script.Parent.Build)
local Decor = require(script.Parent.Decor)

local World = {}

local ROOT_NAME = "SerreAssiegee"
local Map = Config.Map
local C = Map.Center
local R = Map.ArenaRadius

local SOIL = Color3.fromRGB(105, 70, 42)
local WOOD = Color3.fromRGB(125, 86, 55)

-- Lobby : panneau d'explications + point d'apparition si aucun n'existe ------------------

local function buildLobby(root: Instance)
	local lobby = Build.folder(root, "Lobby")

	local board = Build.part(lobby, { Name = "Sign", Size = Vector3.new(24, 9, 0.6), CFrame = CFrame.new(-24, 9, 26), Material = Enum.Material.Wood, Color = Color3.fromRGB(70, 50, 36) })
	board.CFrame = CFrame.lookAt(board.Position, Vector3.new(0, 9, 0)) -- tourné vers le centre de la place
	-- Cadre et petit toit
	Build.part(lobby, { Size = Vector3.new(25.5, 0.8, 2.2), CFrame = board.CFrame * CFrame.new(0, 5, 0), Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(150, 60, 50) })
	for _, x in { -11.5, 11.5 } do
		Build.part(lobby, { Size = Vector3.new(0.9, 14, 0.9), CFrame = board.CFrame * CFrame.new(x, -2, 0), Material = Enum.Material.Wood, Color = Color3.fromRGB(80, 58, 42) })
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.3)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(150, 255, 160)
	title.Text = Strings.get("Sign_Title")
	title.Parent = gui
	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.04, 0.32)
	body.Size = UDim2.fromScale(0.92, 0.64)
	body.Font = Enum.Font.GothamBold
	body.TextScaled = true
	body.TextColor3 = Color3.fromRGB(250, 245, 230)
	body.Text = Strings.get("Sign_Body")
	body.Parent = gui

	local hasSpawn = false
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SpawnLocation") then
			hasSpawn = true
			break
		end
	end
	if not hasSpawn then
		local spawn = Instance.new("SpawnLocation")
		spawn.Anchored = true
		spawn.Size = Vector3.new(10, 1, 10)
		spawn.CFrame = CFrame.new(0, 0.5, 4)
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn.Duration = 0
		spawn.Parent = lobby
	end
end

-- Cœur de la serre : fleur lumineuse sur un socle de pierre ------------------------------

local function buildHeart(root: Instance)
	local heartFolder = Build.folder(root, "HeartDecor")
	local radius = Config.Heart.Radius
	Build.disc(heartFolder, C + Vector3.new(0, 0.75, 0), 1.5, radius * 2, { Material = Enum.Material.Cobblestone, Color = Color3.fromRGB(150, 145, 135) })
	Build.disc(heartFolder, C + Vector3.new(0, 2.25, 0), 1.5, radius * 2 - 4, { Material = Enum.Material.Marble, Color = Color3.fromRGB(225, 225, 215) })
	Build.column(heartFolder, C + Vector3.new(0, 3, 0), 3, 2.2, { Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(70, 150, 80) })
	for k = 0, 7 do
		Build.ball(heartFolder, C + Build.dir(k * 45) * (radius - 0.8) + Vector3.new(0, 1.7, 0), 1, { Material = Enum.Material.Neon, Color = Color3.fromRGB(120, 255, 200), Decor = true })
	end
	-- Pétales
	for k = 0, 5 do
		Build.part(heartFolder, {
			Size = Vector3.new(2.8, 0.4, 6),
			CFrame = CFrame.new(C + Vector3.new(0, 6.2, 0)) * CFrame.Angles(0, math.rad(k * 60), 0) * CFrame.new(0, 0, -3.4) * CFrame.Angles(math.rad(35), 0, 0),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(255, 150, 190),
			Decor = true,
		})
	end

	local heart = Build.part(root, {
		Name = "Heart",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(7, 7, 7),
		CFrame = CFrame.new(C + Vector3.new(0, 9, 0)),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(90, 255, 140),
		CanCollide = false,
	})
	Build.light(heart, Color3.fromRGB(140, 255, 170), 28, 2)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthGui"
	billboard.Size = UDim2.fromOffset(180, 30)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 300
	billboard.Parent = heart
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 230, 120)
	fill.BorderSizePixel = 0
	fill.Parent = back
	corner:Clone().Parent = fill
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.ZIndex = 2
	label.Parent = back
end

-- Parcelles : bacs surélevés en bois -----------------------------------------------------

local function buildPlots(root: Instance)
	local plots = Build.folder(root, "Plots")
	local borders = Build.folder(root, "PlotBorders")
	local index = 0
	for _, ring in Map.PlotRings do
		for i = 0, ring.Count - 1 do
			index += 1
			local angle = ring.Offset + i * (360 / ring.Count)
			local pos = C + Build.dir(angle) * ring.Radius
			local facing = CFrame.lookAt(pos, C)
			local plot = Build.part(plots, {
				Name = "Plot" .. index,
				Size = Vector3.new(5, 0.6, 5),
				CFrame = facing + Vector3.new(0, 0.5, 0),
				Material = Enum.Material.Ground,
				Color = SOIL,
			})
			plot:SetAttribute("Index", index)
			Build.prompt(plot, Strings.get("Prompt_Plant"), Strings.get("Prompt_Plot"), 0, 10)
			for _, side in { { 0, 2.75, 6, 0.5 }, { 0, -2.75, 6, 0.5 }, { 2.75, 0, 0.5, 5 }, { -2.75, 0, 0.5, 5 } } do
				Build.part(borders, {
					Size = Vector3.new(side[3], 1.1, side[4]),
					CFrame = facing * CFrame.new(side[1], 0.45, side[2]),
					Material = Enum.Material.WoodPlanks,
					Color = WOOD,
					Decor = true,
				})
			end
		end
	end
end

-- Champignons à sève -----------------------------------------------------------------------

local function buildNodes(root: Instance, rng: Random)
	local nodes = Build.folder(root, "Nodes")
	local ring = Map.NodeRing
	for i = 0, ring.Count - 1 do
		local angle = ring.Offset + i * (360 / ring.Count)
		local base = C + Build.dir(angle) * ring.Radius
		local model = Instance.new("Model")
		model.Name = "Node" .. (i + 1)
		Build.column(model, base, 3.6, 1.5, { Name = "Stem", Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(235, 228, 210) })
		local cap = Build.ball(model, base + Vector3.new(0, 4.8, 0), 4.4, { Name = "Cap", Material = Enum.Material.Neon, Color = Color3.fromRGB(80, 200, 255) })
		Build.light(cap, Color3.fromRGB(110, 210, 255), 12, 1.2)
		Build.prompt(cap, Strings.get("Prompt_Harvest"), Strings.get("Prompt_Node"), Config.Sap.HarvestHold, 10)
		for k = 0, 4 do
			local dir = Build.dir(k * 72 + 20)
			Build.ball(model, base + Vector3.new(0, 5.6, 0) + dir * 1.6 + Vector3.new(0, 0.4, 0), 0.7, { Color = Color3.fromRGB(240, 250, 255), Decor = true })
		end
		-- Petits champignons autour
		for k = 0, 2 do
			local pos = base + Build.dir(angle + 90 + k * 110 + rng:NextNumber(-20, 20)) * rng:NextNumber(2.6, 3.6)
			Build.column(model, pos, 1, 0.4, { Color = Color3.fromRGB(235, 228, 210), Decor = true })
			Build.ball(model, pos + Vector3.new(0, 1.2, 0), 1.2, { Material = Enum.Material.Neon, Color = Color3.fromRGB(120, 215, 255), Decor = true })
		end
		model.PrimaryPart = cap
		model.Parent = nodes
	end
end

-- Failles : arches de pierre sombre et portail violet ------------------------------------------

local function buildGates(root: Instance)
	local gates = Build.folder(root, "Gates")
	local frames = Build.folder(root, "GateFrames")
	for i, angle in Map.GateAngles do
		local pos = C + Build.dir(angle) * (R + 10)
		local facing = CFrame.lookAt(pos, C)
		local portal = Build.part(gates, {
			Name = "Gate" .. i,
			Size = Vector3.new(9, 13, 0.8),
			CFrame = facing + Vector3.new(0, 6.5, 0),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(120, 40, 170),
			Transparency = 0.25,
			CanCollide = false,
			CastShadow = false,
		})
		Build.light(portal, Color3.fromRGB(170, 80, 255), 22, 1.5)
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(150, 70, 220), Color3.fromRGB(40, 10, 60))
		smoke.LightEmission = 0.6
		smoke.Size = NumberSequence.new(3, 7)
		smoke.Transparency = NumberSequence.new(0.5, 1)
		smoke.Lifetime = NumberRange.new(2, 3)
		smoke.Rate = 6
		smoke.Speed = NumberRange.new(2, 4)
		smoke.SpreadAngle = Vector2.new(25, 25)
		smoke.Parent = portal
		for _, x in { -5.6, 5.6 } do
			Build.part(frames, { Size = Vector3.new(2.4, 15, 2.6), CFrame = facing * CFrame.new(x, 7.5, 0) * CFrame.Angles(0, 0, math.rad(x > 0 and -4 or 4)), Material = Enum.Material.Basalt, Color = Color3.fromRGB(55, 48, 62) })
		end
		Build.part(frames, { Size = Vector3.new(14, 2.6, 3), CFrame = facing * CFrame.new(0, 14.5, 0), Material = Enum.Material.Basalt, Color = Color3.fromRGB(55, 48, 62) })
	end
end

-- Construction et collecte ------------------------------------------------------------------

local function sortedByNumber(folder: Instance): { Instance }
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		local ai = tonumber(string.match(a.Name, "%d+")) or 0
		local bi = tonumber(string.match(b.Name, "%d+")) or 0
		return ai < bi
	end)
	return list
end

function World.build()
	Decor.setupLighting()

	local root = Workspace:FindFirstChild(ROOT_NAME)
	if not root then
		local rng = Random.new(20261210) -- graine fixe : la carte est identique à chaque lancement
		Decor.buildTerrain(rng)
		root = Instance.new("Folder")
		root.Name = ROOT_NAME
		buildLobby(root)
		buildHeart(root)
		buildPlots(root)
		buildNodes(root, rng)
		buildGates(root)
		Decor.buildGreenhouse(root)
		Decor.buildGarden(root, rng)
		Decor.buildLandscape(root, rng)
		Decor.buildLobby(root, rng)
		root.Parent = Workspace
	end

	local heart = root:WaitForChild("Heart") :: BasePart
	local back = heart:WaitForChild("HealthGui"):WaitForChild("Back")

	local plots = {}
	for _, plot in sortedByNumber(root:WaitForChild("Plots")) do
		if plot:IsA("BasePart") and plot:FindFirstChildOfClass("ProximityPrompt") then
			table.insert(plots, plot)
		end
	end

	local nodes = {}
	for _, model in sortedByNumber(root:WaitForChild("Nodes")) do
		local cap = model:FindFirstChild("Cap")
		if cap and cap:FindFirstChildOfClass("ProximityPrompt") then
			table.insert(nodes, cap)
		end
	end

	local center = Vector3.new(heart.Position.X, 0, heart.Position.Z)
	local spawnPoints = {}
	for _, gate in root:WaitForChild("Gates"):GetChildren() do
		if gate:IsA("BasePart") then
			local flat = Vector3.new(gate.Position.X, 0, gate.Position.Z)
			local inward = (center - flat).Unit
			table.insert(spawnPoints, flat + inward * 3)
		end
	end

	return {
		root = root,
		center = center,
		radius = R,
		entry = center + Build.dir(Map.LobbyAngle) * Map.EntryDistance,
		heart = heart,
		heartFill = back:WaitForChild("Fill"),
		heartLabel = back:WaitForChild("Label"),
		plots = plots,
		nodes = nodes,
		spawnPoints = spawnPoints,
	}
end

return World
