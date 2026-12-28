--[[
	EnemyModels : apparence des créatures.
	Chaque créature est un Model : une pièce racine ancrée (déplacée par EnemyManager)
	et des pièces décoratives soudées dessus (yeux, pattes, ailes, cornes...).
	L'avant de la créature est la direction -Z de la racine.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)

local EnemyModels = {}

export type Built = {
	model: Model,
	root: BasePart,
	tint: { { part: BasePart, color: Color3 } },
	fill: Frame,
}

local rad = math.rad

local function basePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	if props.Shape then
		part.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" and key ~= "Tint" then
			(part :: any)[key] = value
		end
	end
	return part
end

-- Contexte de construction d'une créature
local function begin(name: string, rootProps: { [string]: any }, cframe: CFrame)
	local model = Instance.new("Model")
	model.Name = name
	local root = basePart(rootProps)
	root.Name = "Root"
	root.Anchored = true
	root.CFrame = cframe
	root.Parent = model
	model.PrimaryPart = root
	local built = { model = model, root = root, tint = {} }
	if rootProps.Tint ~= false then
		table.insert(built.tint, { part = root, color = root.Color })
	end

	-- Ajoute une pièce soudée à la racine, placée relativement à elle
	function built.add(props: { [string]: any }, offset: CFrame): Part
		local part = basePart(props)
		part.Anchored = false
		part.Massless = true
		part.CFrame = root.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		if props.Tint then
			table.insert(built.tint, { part = part, color = part.Color })
		end
		return part
	end

	function built.ball(size: number, offset: CFrame, props: { [string]: any }?): Part
		local p = table.clone(props or {})
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(size, size, size)
		return built.add(p, offset)
	end

	function built.block(size: Vector3, offset: CFrame, props: { [string]: any }?): Part
		local p = table.clone(props or {})
		p.Size = size
		return built.add(p, offset)
	end

	function built.eyes(spacing: number, y: number, z: number, size: number, color: Color3)
		for _, side in { -1, 1 } do
			built.ball(size, CFrame.new(side * spacing, y, z), { Material = Enum.Material.Neon, Color = color })
		end
	end

	return built
end

local function healthBar(built, width: number, height: number, offsetY: number, title: string?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromOffset(width, height + (if title then 22 else 0))
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = if title then 400 else 150
	gui.Parent = built.root
	if title then
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 0, 20)
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 180, 230)
		label.TextStrokeTransparency = 0.3
		label.Text = title
		label.Parent = gui
	end
	local back = Instance.new("Frame")
	back.Position = UDim2.new(0, 0, 1, -height)
	back.Size = UDim2.new(1, 0, 0, height)
	back.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if title then Color3.fromRGB(200, 60, 230) else Color3.fromRGB(240, 70, 70)
	fill.BorderSizePixel = 0
	fill.Parent = back
	built.fill = fill
end

local DARK = Color3.fromRGB(35, 28, 40)
local RED_EYE = Color3.fromRGB(255, 70, 70)

local builders = {}

function builders.Crawler(def, cf)
	local b = begin("Rampeur", { Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), Color = def.Color }, cf)
	b.ball(2.1, CFrame.new(0, -0.15, 1.7), { Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.12), Tint = true })
	b.ball(1.7, CFrame.new(0, -0.3, 3.1), { Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.24), Tint = true })
	b.eyes(0.5, 0.45, -1.0, 0.45, RED_EYE)
	for _, side in { -1, 1 } do
		b.block(Vector3.new(0.25, 0.25, 0.9), CFrame.new(side * 0.45, -0.45, -1.3) * CFrame.Angles(0, rad(side * -20), 0), { Color = Color3.fromRGB(230, 220, 200) })
		for _, z in { -0.2, 1.6, 3.0 } do
			b.block(Vector3.new(0.2, 1, 0.2), CFrame.new(side * 1.0, -0.95, z) * CFrame.Angles(0, 0, rad(side * 30)), { Color = DARK })
		end
	end
	healthBar(b, 50, 6, 2.2)
	return b
end

function builders.Swarmling(def, cf)
	local b = begin("Grouillant", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), Color = def.Color }, cf)
	b.eyes(0.3, 0.25, -0.5, 0.3, Color3.fromRGB(255, 230, 80))
	for _, side in { -1, 1 } do
		b.block(Vector3.new(0.08, 0.08, 0.9), CFrame.new(side * 0.25, 0.7, -0.45) * CFrame.Angles(rad(35), rad(side * 15), 0), { Color = DARK })
	end
	for k = -1, 1 do
		b.block(Vector3.new(0.2, 0.6, 0.2), CFrame.new(k * 0.3, 0.6, 0.25) * CFrame.Angles(rad(-20), 0, rad(k * 20)), { Color = DARK })
	end
	healthBar(b, 34, 5, 1.4)
	return b
end

function builders.Moth(def, cf)
	local b = begin("Phalène", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Color = def.Color }, cf)
	b.ball(1.2, CFrame.new(0, -0.1, 1.1), { Color = def.Color:Lerp(Color3.fromRGB(120, 80, 40), 0.4), Tint = true })
	for _, side in { -1, 1 } do
		b.block(Vector3.new(2.8, 0.08, 2), CFrame.new(side * 1.6, 0.25, 0.2) * CFrame.Angles(0, 0, rad(side * 18)), { Color = Color3.fromRGB(250, 210, 150), Transparency = 0.15, Tint = true })
		b.ball(0.6, CFrame.new(side * 1.9, 0.38, 0.2), { Material = Enum.Material.Neon, Color = Color3.fromRGB(120, 230, 255) })
		b.block(Vector3.new(0.06, 0.06, 1), CFrame.new(side * 0.25, 0.7, -0.7) * CFrame.Angles(rad(40), rad(side * 20), 0), { Color = DARK })
	end
	b.eyes(0.35, 0.2, -0.6, 0.35, Color3.fromRGB(120, 230, 255))
	healthBar(b, 42, 5, 1.8)
	return b
end

function builders.Spitter(def, cf)
	local b = begin("Cracheur", { Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Color = def.Color }, cf)
	local acid = Color3.fromRGB(170, 255, 80)
	b.add({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.9, 0.9), Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.25) }, CFrame.new(0, 0.2, -1.7) * CFrame.Angles(0, rad(90), 0))
	b.ball(0.8, CFrame.new(0, 0.2, -2.5), { Material = Enum.Material.Neon, Color = acid })
	for k = 0, 4 do
		local angle = rad(k * 72 + 20)
		b.ball(0.5, CFrame.new(math.cos(angle) * 1.25, 0.8, math.sin(angle) * 1.0 + 0.3), { Material = Enum.Material.Neon, Color = acid })
	end
	for _, side in { -1, 1 } do
		for _, z in { -0.8, 0.9 } do
			b.block(Vector3.new(0.35, 2, 0.35), CFrame.new(side * 1.2, -1.4, z) * CFrame.Angles(0, 0, rad(side * 25)), { Color = DARK })
		end
	end
	b.eyes(0.4, 1.2, -1.0, 0.4, RED_EYE)
	local light = Instance.new("PointLight")
	light.Color = acid
	light.Range = 8
	light.Brightness = 1
	light.Parent = b.root
	healthBar(b, 54, 6, 2.6)
	return b
end

function builders.Beetle(def, cf)
	local b = begin("Scarabée", { Size = Vector3.new(3.4, 1.8, 4.4), Color = def.Color, Material = Enum.Material.Metal }, cf)
	b.block(Vector3.new(3, 0.5, 4), CFrame.new(0, 0.95, 0.2), { Color = def.Color:Lerp(Color3.fromRGB(150, 110, 220), 0.35), Material = Enum.Material.Metal, Tint = true })
	b.block(Vector3.new(0.15, 0.55, 4.05), CFrame.new(0, 1.0, 0.2), { Material = Enum.Material.Neon, Color = Color3.fromRGB(170, 90, 255) })
	b.block(Vector3.new(2.2, 1.3, 1.3), CFrame.new(0, -0.1, -2.7), { Color = DARK, Tint = true })
	b.block(Vector3.new(0.5, 0.5, 2.2), CFrame.new(0, 0.5, -3.7) * CFrame.Angles(rad(25), 0, 0), { Color = Color3.fromRGB(235, 225, 200) })
	b.eyes(0.65, 0.15, -3.3, 0.4, Color3.fromRGB(255, 150, 40))
	for _, side in { -1, 1 } do
		for _, z in { -1.3, 0.2, 1.7 } do
			b.block(Vector3.new(0.25, 1.4, 0.25), CFrame.new(side * 1.9, -0.8, z) * CFrame.Angles(0, 0, rad(side * 40)), { Color = DARK })
		end
	end
	healthBar(b, 64, 7, 2.4)
	return b
end

function builders.Brute(def, cf)
	local b = begin("Golem", { Size = Vector3.new(4.6, 4.8, 3.4), Color = def.Color, Material = Enum.Material.Slate, CastShadow = true }, cf)
	local bark = Color3.fromRGB(85, 62, 45)
	b.ball(2.6, CFrame.new(0, 3.2, -0.6), { Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.Slate, Tint = true })
	b.eyes(0.55, 3.35, -1.75, 0.5, Color3.fromRGB(255, 140, 30))
	for _, side in { -1, 1 } do
		b.block(Vector3.new(1.6, 4.4, 1.8), CFrame.new(side * 3.2, -0.3, -0.3) * CFrame.Angles(rad(-10), 0, rad(side * 8)), { Color = bark, Material = Enum.Material.Wood, Tint = true })
		b.ball(2.3, CFrame.new(side * 3.35, -2.6, -0.8), { Color = def.Color, Material = Enum.Material.Slate, Tint = true })
		b.block(Vector3.new(1.6, 2.2, 1.6), CFrame.new(side * 1.3, -3.3, 0), { Color = bark, Material = Enum.Material.Wood })
	end
	for k = 0, 5 do
		local x = (k % 3 - 1) * 1.4
		local y = 1.6 - math.floor(k / 3) * 2
		b.block(Vector3.new(0.35, 1.5, 0.35), CFrame.new(x, y, 1.9) * CFrame.Angles(rad(55), 0, rad((k % 3 - 1) * 20)), { Material = Enum.Material.Neon, Color = Color3.fromRGB(230, 60, 60) })
	end
	for k = 0, 3 do
		b.ball(1.4, CFrame.new((k - 1.5) * 1.1, 2.5, 0.6), { Material = Enum.Material.Grass, Color = Color3.fromRGB(90, 140, 60) })
	end
	healthBar(b, 90, 9, 5.4, Strings.get(def.NameKey))
	return b
end

function builders.Queen(def, cf)
	local b = begin("Reine", { Shape = Enum.PartType.Ball, Size = Vector3.new(8, 8, 8), Color = def.Color, CastShadow = true }, cf)
	local glow = Color3.fromRGB(230, 90, 255)
	b.ball(6, CFrame.new(0, -1.2, 3), { Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.3), Tint = true })
	b.ball(1.6, CFrame.new(0, -1.4, 6.2), { Material = Enum.Material.Neon, Color = glow })
	for k = 0, 7 do
		local angle = rad(k * 45)
		b.block(Vector3.new(0.7, 3.4, 0.7), CFrame.new(math.cos(angle) * 2.5, 4.4, math.sin(angle) * 2.5) * CFrame.Angles(math.sin(angle) * rad(25), 0, -math.cos(angle) * rad(25)), { Material = Enum.Material.Neon, Color = glow })
	end
	for _, pos in { Vector3.new(-1.2, 0.9, -3.6), Vector3.new(1.2, 0.9, -3.6), Vector3.new(-0.6, 1.8, -3.4), Vector3.new(0.6, 1.8, -3.4) } do
		b.ball(0.8, CFrame.new(pos), { Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 60, 200) })
	end
	for _, side in { -1, 1 } do
		b.block(Vector3.new(0.6, 0.6, 3), CFrame.new(side * 1.3, -1.8, -4.2) * CFrame.Angles(0, rad(side * -25), 0), { Color = Color3.fromRGB(235, 225, 200) })
		for _, z in { -2, 0.5, 3 } do
			b.block(Vector3.new(0.9, 6.5, 0.9), CFrame.new(side * 4.3, -3.4, z) * CFrame.Angles(0, 0, rad(side * 35)), { Color = DARK })
		end
	end
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 22
	light.Brightness = 2
	light.Parent = b.root
	healthBar(b, 240, 14, 8, Strings.get(def.NameKey))
	return b
end

function EnemyModels.build(typeId: string, def, cframe: CFrame): Built
	local builder = builders[typeId] or builders.Crawler
	local built = builder(def, cframe)
	built.add = nil
	built.ball = nil
	built.block = nil
	built.eyes = nil
	return built
end

return EnemyModels
