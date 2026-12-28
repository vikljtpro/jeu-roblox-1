--[[
	Decor : tout ce qui est purement esthétique.
	- Terrain (prairie, chemins, étang, collines, rochers, zones corrompues des failles)
	- Structure de la serre (murs vitrés, arceaux, couronne, lustre)
	- Jardin intérieur (pas japonais, pots, bancs, lucioles)
	- Paysage extérieur (arbres, buissons, fleurs, lampadaires)
	- Éclairage et ambiances jour / nuit
	Aucune règle de jeu ici : on peut retoucher ce fichier sans risque pour le gameplay.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Build = require(script.Parent.Build)

local Decor = {}

local Map = Config.Map
local C = Map.Center
local R = Map.ArenaRadius
local WALL_HEIGHT = 14
local CROWN_RADIUS = 16
local CROWN_HEIGHT = 58

local LOBBY_HALF = Vector2.new(36, 32) -- demi-taille de la place du lobby (x, z)
local PATH_START_Z = -LOBBY_HALF.Y
local PATH_END_Z = C.Z + R
local POND = { center = Vector3.new(66, 0, -16), radius = 15 }
-- Les remplissages de terrain débordent d'un demi-voxel vers le haut : on les abaisse
-- pour que la surface du sol soit à y = 0, comme les pièces posées dessus.
local SINK = -2

local Palette = {
	Stone = Color3.fromRGB(150, 145, 135),
	DarkStone = Color3.fromRGB(95, 92, 88),
	Frame = Color3.fromRGB(240, 242, 236),
	Glass = Color3.fromRGB(200, 240, 228),
	Wood = Color3.fromRGB(120, 82, 52),
	DarkWood = Color3.fromRGB(84, 58, 40),
	Terracotta = Color3.fromRGB(196, 110, 72),
	Leaves = { Color3.fromRGB(76, 140, 62), Color3.fromRGB(58, 120, 58), Color3.fromRGB(96, 156, 70), Color3.fromRGB(70, 128, 84) },
	Blossom = { Color3.fromRGB(255, 176, 205), Color3.fromRGB(250, 150, 190) },
	Autumn = { Color3.fromRGB(230, 140, 60), Color3.fromRGB(210, 100, 50) },
	Flowers = {
		Color3.fromRGB(255, 120, 160),
		Color3.fromRGB(255, 220, 90),
		Color3.fromRGB(250, 250, 245),
		Color3.fromRGB(170, 120, 240),
		Color3.fromRGB(255, 110, 90),
		Color3.fromRGB(120, 180, 255),
	},
	Corruption = Color3.fromRGB(150, 60, 210),
}

local function openingAngles(): { number }
	local list = table.clone(Map.GateAngles)
	table.insert(list, Map.LobbyAngle)
	return list
end

local function gatePosition(angle: number): Vector3
	return C + Build.dir(angle) * (R + 10)
end

-- Un emplacement extérieur est-il libre pour un arbre / rocher ?
local function isFreeOutside(pos: Vector3, margin: number): boolean
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if (flat - C).Magnitude < R + 16 + margin then
		return false
	end
	if math.abs(pos.X) < LOBBY_HALF.X + 8 + margin and math.abs(pos.Z) < LOBBY_HALF.Y + 8 + margin then
		return false
	end
	if math.abs(pos.X) < 12 + margin and pos.Z < PATH_START_Z + 4 and pos.Z > PATH_END_Z - 20 then
		return false
	end
	if (flat - POND.center).Magnitude < POND.radius + 6 + margin then
		return false
	end
	for _, angle in Map.GateAngles do
		local gate = gatePosition(angle)
		if (flat - Vector3.new(gate.X, 0, gate.Z)).Magnitude < 26 + margin then
			return false
		end
	end
	local half = Map.TerrainSize / 2 - 30
	return math.abs(pos.X) < half and pos.Z < C.Z + 130 + half and pos.Z > C.Z + 130 - half
end

-- Terrain ---------------------------------------------------------------------------

-- Peint un disque au sol par bandes de 4 studs. FillCylinder soulève le sol ou ne peint
-- pas la couche de surface ; FillBlock (centre -4, hauteur 4) donne une surface à y = 0.
local function paintDisc(terrain: Terrain, center: Vector3, radius: number, material: Enum.Material)
	local z = -radius + 2
	while z < radius do
		local half = math.sqrt(math.max(radius * radius - z * z, 0))
		if half > 1 then
			terrain:FillBlock(CFrame.new(center.X, -2 + SINK, center.Z + z), Vector3.new(half * 2, 4, 4), material)
		end
		z += 4
	end
end

function Decor.buildTerrain(rng: Random)
	local terrain = Workspace.Terrain
	local size = Map.TerrainSize
	local mid = Vector3.new(0, 0, C.Z + 130)

	-- Sol de base : prairie de 8 studs d'épaisseur, dessus à y = 0
	terrain:FillBlock(CFrame.new(mid.X, -4 + SINK, mid.Z), Vector3.new(size, 8, size), Enum.Material.Grass)

	-- Collines et rochers à l'extérieur
	local placed = 0
	for _ = 1, 400 do
		if placed >= 46 then
			break
		end
		local angle = rng:NextNumber(0, 360)
		local distance = rng:NextNumber(R + 170, R + 380)
		local pos = C + Build.dir(angle) * distance
		local radius = rng:NextNumber(28, 62)
		if isFreeOutside(pos, radius * 0.6) then
			terrain:FillBall(Vector3.new(pos.X, -radius * 0.55 + SINK, pos.Z), radius, Enum.Material.Grass)
			placed += 1
		end
	end
	for _ = 1, 45 do
		local pos = Vector3.new(rng:NextNumber(-460, 460), 0, rng:NextNumber(C.Z - 330, 360))
		local radius = rng:NextNumber(2.5, 7)
		if isFreeOutside(pos, radius) then
			terrain:FillBall(Vector3.new(pos.X, -radius * 0.3 + SINK, pos.Z), radius, if rng:NextNumber() < 0.7 then Enum.Material.Rock else Enum.Material.Slate)
		end
	end

	-- Ceinture de montagnes en bordure : cache la fin du monde et ferme la vallée
	local halfSize = size / 2
	local step = 70
	for offset = -halfSize, halfSize, step do
		for _, edge in {
			Vector3.new(mid.X + offset, 0, mid.Z - halfSize),
			Vector3.new(mid.X + offset, 0, mid.Z + halfSize),
			Vector3.new(mid.X - halfSize, 0, mid.Z + offset),
			Vector3.new(mid.X + halfSize, 0, mid.Z + offset),
		} do
			local radius = rng:NextNumber(75, 115)
			local jitter = Vector3.new(rng:NextNumber(-15, 15), 0, rng:NextNumber(-15, 15))
			local material = if rng:NextNumber() < 0.25 then Enum.Material.Rock else Enum.Material.Grass
			terrain:FillBall(edge + jitter + Vector3.new(0, -radius * 0.25 + SINK, 0), radius, material)
		 end
		task.wait() -- laisse respirer le serveur pendant la génération
	end

	-- Intérieur de la serre : herbe dense, place centrale pavée
	paintDisc(terrain, C, R + 2, Enum.Material.LeafyGrass)
	paintDisc(terrain, C, 12, Enum.Material.Cobblestone)

	-- Couloirs des créatures : terre sombre depuis chaque faille jusqu'au centre
	for _, angle in Map.GateAngles do
		local direction = Build.dir(angle)
		local from = C + direction * 14
		local to = C + direction * (R + 34)
		local midpoint = (from + to) / 2
		terrain:FillBlock(CFrame.lookAt(midpoint + Vector3.new(0, -2 + SINK, 0), to + Vector3.new(0, -2 + SINK, 0)), Vector3.new(8, 4, (to - from).Magnitude), Enum.Material.Mud)
		-- Zone corrompue autour de la faille
		local gate = gatePosition(angle)
		paintDisc(terrain, gate, 13, Enum.Material.Basalt)
		local behind = gate + direction * 12
		terrain:FillBall(Vector3.new(behind.X, -6 + SINK, behind.Z), 16, Enum.Material.Basalt)
	end

	-- Lobby : place pavée, chemin de terre vers la serre
	terrain:FillBlock(CFrame.new(0, -2 + SINK, 0), Vector3.new(LOBBY_HALF.X * 2, 4, LOBBY_HALF.Y * 2), Enum.Material.Cobblestone)
	local pathLength = math.abs(PATH_END_Z - PATH_START_Z) + 8
	terrain:FillBlock(CFrame.new(0, -2 + SINK, (PATH_START_Z + PATH_END_Z) / 2), Vector3.new(12, 4, pathLength), Enum.Material.Ground)

	-- Étang
	paintDisc(terrain, POND.center, POND.radius + 4, Enum.Material.Sand)
	paintDisc(terrain, POND.center, POND.radius, Enum.Material.Air) -- l'eau ne remplace pas un sol plein : on creuse d'abord
	paintDisc(terrain, POND.center, POND.radius, Enum.Material.Water)

	-- Nuages légers (sans asset externe)
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
end

-- Structure de la serre ------------------------------------------------------------------

local function ribPoint(angle: number, t: number): Vector3
	local r = CROWN_RADIUS + (R - CROWN_RADIUS) * math.cos(t * math.pi / 2)
	local y = WALL_HEIGHT + (CROWN_HEIGHT - WALL_HEIGHT) * math.sin(t * math.pi / 2)
	return C + Build.dir(angle) * r + Vector3.new(0, y, 0)
end

function Decor.buildGreenhouse(root: Instance)
	local folder = Build.folder(root, "Greenhouse")
	local openings = openingAngles()
	local segments = 36
	local step = 360 / segments
	local chord = 2 * R * math.sin(math.rad(step / 2))
	local closed = {}

	for i = 0, segments - 1 do
		local angle = step / 2 + i * step
		local isOpen = false
		for _, opening in openings do
			if Build.angleDiff(angle, opening) < 9 then
				isOpen = true
				break
			end
		end
		closed[i] = not isOpen
		if not isOpen then
			local base = C + Build.dir(angle) * R
			local facing = CFrame.lookAt(base, C)
			local function at(y: number)
				return facing + Vector3.new(0, y, 0)
			end
			Build.part(folder, { Name = "Footing", Size = Vector3.new(chord + 0.3, 2.6, 1.8), CFrame = at(1.3), Material = Enum.Material.Cobblestone, Color = Palette.Stone })
			Build.part(folder, { Name = "Glass", Size = Vector3.new(chord, WALL_HEIGHT - 2.6, 0.3), CFrame = at(2.6 + (WALL_HEIGHT - 2.6) / 2), Material = Enum.Material.Glass, Transparency = 0.6, Color = Palette.Glass, CastShadow = false })
			Build.part(folder, { Name = "Rail", Size = Vector3.new(chord + 0.2, 0.7, 0.8), CFrame = at(WALL_HEIGHT), Material = Enum.Material.Metal, Color = Palette.Frame })
			Build.part(folder, { Name = "Mullion", Size = Vector3.new(chord, 0.35, 0.5), CFrame = at(8.5), Material = Enum.Material.Metal, Color = Palette.Frame, Decor = true })
		end
	end
	-- Montants entre deux panneaux (et en bord d'ouverture)
	for i = 0, segments - 1 do
		local nextIndex = (i + 1) % segments
		if closed[i] or closed[nextIndex] then
			local angle = (i + 1) * step
			Build.column(folder, C + Build.dir(angle) * R, WALL_HEIGHT + 0.4, 0.9, { Material = Enum.Material.Metal, Color = Palette.Frame })
		end
	end

	-- Arceaux en fer forgé blanc jusqu'à une couronne centrale
	local ribs = 18
	local ribStep = 360 / ribs
	for k = 0, ribs - 1 do
		local angle = k * ribStep
		for s = 0, 7 do
			Build.beam(folder, ribPoint(angle, s / 8), ribPoint(angle, (s + 1) / 8), 1.1, { Material = Enum.Material.Metal, Color = Palette.Frame, CanCollide = false, CanQuery = false, CanTouch = false })
		end
		for _, t in { 0.35, 0.7 } do
			Build.beam(folder, ribPoint(angle, t), ribPoint(angle + ribStep, t), 0.55, { Material = Enum.Material.Metal, Color = Palette.Frame, Decor = true })
		end
		Build.beam(folder, ribPoint(angle, 1), ribPoint(angle + ribStep, 1), 1.4, { Material = Enum.Material.Metal, Color = Palette.Frame, Decor = true })
	end
	Build.disc(folder, C + Vector3.new(0, CROWN_HEIGHT, 0), 0.4, CROWN_RADIUS * 2, { Material = Enum.Material.Glass, Transparency = 0.5, Color = Palette.Glass, Decor = true })

	-- Lustre suspendu au-dessus du cœur (éclaire la place la nuit)
	local lampY = 30
	Build.beam(folder, C + Vector3.new(0, CROWN_HEIGHT, 0), C + Vector3.new(0, lampY + 1.5, 0), 0.3, { Material = Enum.Material.Metal, Color = Palette.DarkStone, Decor = true })
	Build.disc(folder, C + Vector3.new(0, lampY + 1.5, 0), 0.5, 7, { Material = Enum.Material.Metal, Color = Palette.Frame, Decor = true })
	for k = 0, 5 do
		local pos = C + Build.dir(k * 60) * 3 + Vector3.new(0, lampY, 0)
		local bulb = Build.ball(folder, pos, 1.3, { Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 225, 160), Decor = true })
		if k % 2 == 0 then
			Build.light(bulb, Color3.fromRGB(255, 215, 160), 40, 0.8)
		end
	end
end

-- Mobilier et ornements -------------------------------------------------------------

local function tree(parent: Instance, rng: Random, pos: Vector3, scale: number)
	local model = Instance.new("Model")
	model.Name = "Tree"
	local roll = rng:NextNumber()
	local colors = if roll < 0.15 then Palette.Blossom elseif roll < 0.25 then Palette.Autumn else Palette.Leaves
	local height = 11 * scale
	Build.column(model, pos - Vector3.new(0, 1, 0), height + 1, 1.8 * scale, { Material = Enum.Material.Wood, Color = Palette.DarkWood })
	local top = pos + Vector3.new(0, height + 2 * scale, 0)
	Build.ball(model, top, 10 * scale, { Material = Enum.Material.Grass, Color = colors[rng:NextInteger(1, #colors)], CanCollide = false, CanQuery = false })
	for k = 0, 2 do
		local offset = Build.dir(k * 120 + rng:NextNumber(0, 60)) * 3.6 * scale
		Build.ball(model, top + offset - Vector3.new(0, 1.8 * scale, 0), 7 * scale, { Material = Enum.Material.Grass, Color = colors[rng:NextInteger(1, #colors)], Decor = true })
	end
	model.Parent = parent
end

local function bush(parent: Instance, rng: Random, pos: Vector3)
	local size = rng:NextNumber(3, 5.5)
	local color = Palette.Leaves[rng:NextInteger(1, #Palette.Leaves)]
	Build.ball(parent, pos + Vector3.new(0, size * 0.3, 0), size, { Material = Enum.Material.Grass, Color = color, Decor = true })
	Build.ball(parent, pos + Vector3.new(size * 0.45, size * 0.2, size * 0.2), size * 0.7, { Material = Enum.Material.Grass, Color = color, Decor = true })
end

local function flowerPatch(parent: Instance, rng: Random, pos: Vector3, count: number)
	local color = Palette.Flowers[rng:NextInteger(1, #Palette.Flowers)]
	for _ = 1, count do
		local offset = Vector3.new(rng:NextNumber(-2.2, 2.2), 0.45, rng:NextNumber(-2.2, 2.2))
		Build.ball(parent, pos + offset, rng:NextNumber(0.6, 0.95), { Color = color, Decor = true })
	end
end

local function lamp(parent: Instance, pos: Vector3)
	Build.column(parent, pos, 9, 0.5, { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 45, 50) })
	Build.disc(parent, pos + Vector3.new(0, 0.2, 0), 0.4, 1.4, { Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 45, 50), Decor = true })
	local lantern = Build.part(parent, { Size = Vector3.new(1.3, 1.7, 1.3), CFrame = CFrame.new(pos + Vector3.new(0, 9.7, 0)), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 214, 150), Decor = true })
	Build.part(parent, { Size = Vector3.new(1.8, 0.35, 1.8), CFrame = CFrame.new(pos + Vector3.new(0, 10.7, 0)), Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 45, 50), Decor = true })
	Build.light(lantern, Color3.fromRGB(255, 205, 140), 18, 1.1)
end

local function bench(parent: Instance, cf: CFrame)
	Build.part(parent, { Size = Vector3.new(6, 0.5, 1.8), CFrame = cf * CFrame.new(0, 1.5, 0), Material = Enum.Material.WoodPlanks, Color = Palette.Wood })
	Build.part(parent, { Size = Vector3.new(6, 1.6, 0.4), CFrame = cf * CFrame.new(0, 2.6, 0.75), Material = Enum.Material.WoodPlanks, Color = Palette.Wood, Decor = true })
	for _, x in { -2.5, 2.5 } do
		Build.part(parent, { Size = Vector3.new(0.4, 1.3, 1.6), CFrame = cf * CFrame.new(x, 0.65, 0), Material = Enum.Material.Metal, Color = Color3.fromRGB(45, 50, 55), Decor = true })
	end
end

local function pottedPlant(parent: Instance, rng: Random, pos: Vector3)
	Build.column(parent, pos, 2.6, 3, { Material = Enum.Material.Slate, Color = Palette.Terracotta })
	Build.disc(parent, pos + Vector3.new(0, 2.6, 0), 0.4, 3.4, { Material = Enum.Material.Slate, Color = Palette.Terracotta, Decor = true })
	local leaf = Palette.Leaves[rng:NextInteger(1, #Palette.Leaves)]
	Build.ball(parent, pos + Vector3.new(0, 4.2, 0), 3.8, { Material = Enum.Material.Grass, Color = leaf, Decor = true })
	if rng:NextNumber() < 0.6 then
		flowerPatch(parent, rng, pos + Vector3.new(0, 4.3, 0), 3)
	end
end

local function fence(parent: Instance, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	local count = math.max(1, math.floor(length / 6))
	for i = 0, count do
		local p = from:Lerp(to, i / count)
		Build.part(parent, { Size = Vector3.new(0.6, 3, 0.6), CFrame = CFrame.new(p + Vector3.new(0, 1.5, 0)), Material = Enum.Material.Wood, Color = Palette.Wood })
	end
	for _, y in { 1.2, 2.4 } do
		Build.beam(parent, from + Vector3.new(0, y, 0), to + Vector3.new(0, y, 0), 0.35, { Material = Enum.Material.Wood, Color = Palette.Wood, Decor = true })
	end
end

local function fireflies(parent: Instance, rng: Random, count: number)
	local holder = Build.part(parent, { Name = "Fireflies", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(C + Vector3.new(0, -5, 0)), Transparency = 1, Decor = true })
	for _ = 1, count do
		local attachment = Instance.new("Attachment")
		local offset = Build.dir(rng:NextNumber(0, 360)) * rng:NextNumber(20, R - 8)
		attachment.WorldPosition = C + offset + Vector3.new(0, 4, 0)
		attachment.Parent = holder
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(220, 255, 140))
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.35)
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(3, 5)
		emitter.Rate = 3
		emitter.Speed = NumberRange.new(0.5, 1.5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = attachment
	end
end

-- Jardin intérieur -------------------------------------------------------------------

function Decor.buildGarden(root: Instance, rng: Random)
	local folder = Build.folder(root, "Garden")
	local openings = openingAngles()

	-- Allée circulaire en pas japonais entre les anneaux de parcelles
	local ringRadius = 37
	local stones = 48
	for i = 0, stones - 1 do
		local angle = i * 360 / stones
		local pos = C + Build.dir(angle) * ringRadius + Vector3.new(0, 0.12, 0)
		Build.disc(folder, pos, 0.3, rng:NextNumber(2.8, 3.4), { Material = Enum.Material.Slate, Color = Palette.Stone:Lerp(Palette.DarkStone, rng:NextNumber(0, 0.4)), Decor = true })
	end
	-- Allée d'entrée depuis le lobby
	local entryDir = Build.dir(Map.LobbyAngle)
	for r = 52, R + 2, 5 do
		local pos = C + entryDir * r + Vector3.new(0, 0.12, 0)
		Build.disc(folder, pos, 0.3, 3.6, { Material = Enum.Material.Slate, Color = Palette.Stone, Decor = true })
	end

	-- Pots le long des vitres
	for angle = 0, 350, 15 do
		local nearOpening = false
		for _, opening in openings do
			if Build.angleDiff(angle, opening) < 14 then
				nearOpening = true
				break
			end
		end
		if not nearOpening then
			pottedPlant(folder, rng, C + Build.dir(angle) * (R - 5))
		end
	end

	-- Bancs autour de la place centrale
	for _, angle in { 45, 135, 225, 315 } do
		local pos = C + Build.dir(angle) * 22
		bench(folder, CFrame.lookAt(pos, C) * CFrame.Angles(0, math.rad(180), 0))
	end

	-- Massifs de fleurs entre les parcelles
	for i = 0, 17 do
		local angle = i * 20 + 10
		local pos = C + Build.dir(angle) * rng:NextNumber(54, 60)
		local onLane = false
		for _, gateAngle in Map.GateAngles do
			if Build.angleDiff(angle, gateAngle) < 8 then
				onLane = true
			end
		end
		if not onLane then
			flowerPatch(folder, rng, pos, 7)
		end
	end

	-- Buissons et massifs entre les parcelles et les vitres (hors couloirs, champignons et allée)
	local function insideFree(angle: number, radius: number): boolean
		for _, gateAngle in Map.GateAngles do
			if Build.angleDiff(angle, gateAngle) < 9 then
				return false
			end
		end
		if Build.angleDiff(angle, Map.LobbyAngle) < 5 then
			return false
		end
		local ring = Map.NodeRing
		if math.abs(radius - ring.Radius) < 8 then
			for i = 0, ring.Count - 1 do
				if Build.angleDiff(angle, ring.Offset + i * 360 / ring.Count) < 9 then
					return false
				end
			end
		end
		return true
	end
	for _ = 1, 120 do
		local angle = rng:NextNumber(0, 360)
		local radius = rng:NextNumber(52, R - 12)
		if insideFree(angle, radius) then
			local pos = C + Build.dir(angle) * radius
			if rng:NextNumber() < 0.55 then
				bush(folder, rng, pos)
			else
				flowerPatch(folder, rng, pos, 6)
			end
		end
	end

	fireflies(folder, rng, 10)
end

-- Paysage extérieur --------------------------------------------------------------------

function Decor.buildLandscape(root: Instance, rng: Random)
	local folder = Build.folder(root, "Landscape")
	local trees = Build.folder(folder, "Trees")

	-- Arbres : un anneau de forêt autour de la serre + quelques-uns près du lobby
	local function scatter(count: number, minDist: number, maxDist: number, origin: Vector3, margin: number, place: (Vector3) -> ())
		local placed = 0
		for _ = 1, count * 25 do
			if placed >= count then
				break
			end
			local pos = origin + Build.dir(rng:NextNumber(0, 360)) * rng:NextNumber(minDist, maxDist)
			if isFreeOutside(pos, margin) then
				place(pos)
				placed += 1
			end
		end
	end
	scatter(70, R + 22, R + 170, C, 4, function(pos)
		tree(trees, rng, pos, rng:NextNumber(0.9, 1.6))
	end)
	scatter(22, 50, 120, Vector3.zero, 4, function(pos)
		tree(trees, rng, pos, rng:NextNumber(0.8, 1.3))
	end)
	scatter(70, R + 18, R + 150, C, 2, function(pos)
		bush(folder, rng, pos)
	end)
	scatter(45, R + 18, R + 160, C, 1, function(pos)
		flowerPatch(folder, rng, pos, 8)
	end)
	scatter(18, 42, 90, Vector3.zero, 1, function(pos)
		flowerPatch(folder, rng, pos, 8)
	end)

	-- Lampadaires le long du chemin
	for z = PATH_START_Z - 8, PATH_END_Z + 6, -16 do
		for _, x in { -8, 8 } do
			lamp(folder, Vector3.new(x, 0, z))
		end
	end

	-- Cristaux corrompus autour des failles
	for _, angle in Map.GateAngles do
		local gate = gatePosition(angle)
		for k = 1, 5 do
			local offset = Build.dir(angle + rng:NextNumber(-80, 80)) * rng:NextNumber(8, 15)
			local height = rng:NextNumber(3, 7)
			local base = gate + offset
			Build.part(folder, {
				Size = Vector3.new(1.4, height, 1.4),
				CFrame = CFrame.new(base + Vector3.new(0, height / 2 - 0.5, 0)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)),
				Material = Enum.Material.Neon,
				Color = Palette.Corruption,
				Transparency = 0.15,
				Decor = true,
			})
		end
	end

	-- Bord de l'étang : roseaux
	for k = 0, 13 do
		local pos = POND.center + Build.dir(k * 360 / 14 + rng:NextNumber(-8, 8)) * (POND.radius + 1)
		for j = 0, 2 do
			Build.column(folder, pos + Vector3.new(j * 0.6, 0, j * 0.4), rng:NextNumber(3, 5), 0.25, { Color = Color3.fromRGB(110, 150, 70), Decor = true })
		end
	end
end

-- Lobby -------------------------------------------------------------------------------

function Decor.buildLobby(root: Instance, rng: Random)
	local folder = Build.folder(root, "LobbyDecor")
	local hx, hz = LOBBY_HALF.X, LOBBY_HALF.Y

	-- Clôture autour de la place (ouverture vers la serre et vers l'étang)
	fence(folder, Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz))
	fence(folder, Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, hz))
	fence(folder, Vector3.new(hx, 0, 6), Vector3.new(hx, 0, hz))
	fence(folder, Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, -10))
	fence(folder, Vector3.new(-hx, 0, -hz), Vector3.new(-9, 0, -hz))
	fence(folder, Vector3.new(9, 0, -hz), Vector3.new(hx, 0, -hz))

	-- Bancs et massifs surélevés
	for _, x in { -24, 24 } do
		bench(folder, CFrame.new(x, 0, 14))
		local bed = Vector3.new(x, 0, -8)
		Build.part(folder, { Size = Vector3.new(10, 1.4, 6), CFrame = CFrame.new(bed + Vector3.new(0, 0.7, 0)), Material = Enum.Material.WoodPlanks, Color = Palette.Wood })
		Build.part(folder, { Size = Vector3.new(9.2, 0.3, 5.2), CFrame = CFrame.new(bed + Vector3.new(0, 1.45, 0)), Material = Enum.Material.Ground, Color = Color3.fromRGB(95, 65, 40), Decor = true })
		flowerPatch(folder, rng, bed + Vector3.new(-2.2, 1.2, 0), 7)
		flowerPatch(folder, rng, bed + Vector3.new(2.2, 1.2, 0), 7)
	end
	for _, pos in { Vector3.new(-hx + 3, 0, hz - 3), Vector3.new(hx - 3, 0, hz - 3), Vector3.new(-hx + 3, 0, -hz + 3), Vector3.new(hx - 3, 0, -hz + 3) } do
		lamp(folder, pos)
	end

	-- Arche d'entrée vers la serre
	local archZ = -hz
	for _, x in { -7, 7 } do
		Build.part(folder, { Size = Vector3.new(2, 14, 2), CFrame = CFrame.new(x, 7, archZ), Material = Enum.Material.Cobblestone, Color = Palette.Stone })
		Build.ball(folder, Vector3.new(x, 14.6, archZ), 2, { Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 255, 170), Decor = true })
	end
	local banner = Build.part(folder, { Size = Vector3.new(16, 3, 0.6), CFrame = CFrame.new(0, 12.5, archZ), Material = Enum.Material.Wood, Color = Palette.DarkWood })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = banner
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(170, 255, 180)
	text.Text = Strings.get("Sign_Arch")
	text.Parent = gui
	-- Lierre sur l'arche
	for k = 0, 8 do
		Build.ball(folder, Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(10.5, 14.5), archZ + rng:NextNumber(-0.6, 0.6)), rng:NextNumber(1, 1.8), { Material = Enum.Material.Grass, Color = Palette.Leaves[1 + k % #Palette.Leaves], Decor = true })
	end

	-- Points d'apparition existants : on les habille d'un cercle de pierre fleuri
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SpawnLocation") and not item:IsDescendantOf(root) then
			item.Transparency = 1
			for _, child in item:GetChildren() do
				if child:IsA("Decal") then
					child.Transparency = 1
				end
			end
			local center = Vector3.new(item.Position.X, 0, item.Position.Z)
			Build.disc(folder, center + Vector3.new(0, 0.1, 0), 0.25, 14, { Material = Enum.Material.Slate, Color = Palette.Stone, Decor = true })
			Build.disc(folder, center + Vector3.new(0, 0.16, 0), 0.25, 9, { Material = Enum.Material.Grass, Color = Palette.Leaves[3], Decor = true })
			for k = 0, 11 do
				flowerPatch(folder, rng, center + Build.dir(k * 30) * 6.2, 2)
			end
		end
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		-- Le terrain remplace visuellement la plaque de base (qui reste comme filet de sécurité)
		baseplate.Transparency = 1
		for _, child in baseplate:GetChildren() do
			if child:IsA("Texture") or child:IsA("Decal") then
				child.Transparency = 1
			end
		end
	end
end

-- Éclairage -----------------------------------------------------------------------------

local effects: { atmosphere: Atmosphere?, color: ColorCorrectionEffect?, bloom: BloomEffect? } = {}

local PRESETS = {
	Day = {
		lighting = { ClockTime = 14.5, Brightness = 2.6, Ambient = Color3.fromRGB(70, 72, 70), OutdoorAmbient = Color3.fromRGB(140, 142, 130) },
		atmosphere = { Color = Color3.fromRGB(199, 218, 225), Decay = Color3.fromRGB(110, 130, 110), Density = 0.34, Haze = 1.6, Glare = 0.25 },
		color = { TintColor = Color3.fromRGB(255, 250, 238), Saturation = 0.15, Contrast = 0.05, Brightness = 0 },
	},
	Night = {
		lighting = { ClockTime = 0.3, Brightness = 1.6, Ambient = Color3.fromRGB(48, 48, 85), OutdoorAmbient = Color3.fromRGB(85, 85, 145) },
		atmosphere = { Color = Color3.fromRGB(70, 72, 125), Decay = Color3.fromRGB(45, 28, 75), Density = 0.36, Haze = 2, Glare = 0 },
		color = { TintColor = Color3.fromRGB(205, 212, 255), Saturation = 0.1, Contrast = 0.1, Brightness = 0.02 },
	},
}

function Decor.setupLighting()
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Offset = 0.1
	atmosphere.Parent = Lighting
	local color = Lighting:FindFirstChild("SerreColor") or Instance.new("ColorCorrectionEffect")
	color.Name = "SerreColor"
	color.Parent = Lighting
	local bloom = Lighting:FindFirstChild("SerreBloom") or Instance.new("BloomEffect")
	bloom.Name = "SerreBloom"
	bloom.Intensity = 0.45
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity = 0.06
	end
	effects = { atmosphere = atmosphere, color = color, bloom = bloom }
	Decor.setTimeOfDay("Day", 0)
end

function Decor.setTimeOfDay(name: string, duration: number?)
	local preset = PRESETS[name]
	if not preset then
		return
	end
	local info = TweenInfo.new(duration or 3, Enum.EasingStyle.Sine)
	local function apply(target: Instance?, goal)
		if not target then
			return
		end
		if (duration or 3) <= 0 then
			for key, value in goal do
				(target :: any)[key] = value
			end
		else
			TweenService:Create(target, info, goal):Play()
		end
	end
	apply(Lighting, preset.lighting)
	apply(effects.atmosphere, preset.atmosphere)
	apply(effects.color, preset.color)
end

return Decor
