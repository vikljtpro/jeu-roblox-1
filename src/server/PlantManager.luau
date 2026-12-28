--[[
	PlantManager : parcelles, plantation (validée côté serveur) et effets des plantes.
	Les plantes sont retirées à la fin de chaque manche.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Net)
local RoundState = require(script.Parent.RoundState)
local Progression = require(script.Parent.Progression)
local EnemyManager = require(script.Parent.EnemyManager)

local PlantManager = {}

type Plant = {
	def: any,
	owner: Player?,
	model: Model,
	origin: Vector3,
	tip: Vector3,
	nextAttack: number,
	damageMultiplier: number,
	healMultiplier: number,
}

type Plot = {
	index: number,
	part: BasePart,
	prompt: ProximityPrompt,
	plant: Plant?,
}

local TICK = 0.2
local plots: { Plot } = {}
local folder: Folder

local function decorPart(model: Model, props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" and key ~= "CFrame" then
			(part :: any)[key] = value
		end
	end
	part.CFrame = props.CFrame
	part.Parent = model
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cylindre vertical
local STEM_COLOR = Color3.fromRGB(70, 140, 70)

-- Visuels simples : chaque fonction renvoie la position de la "pointe" (origine des tirs)
local builders = {}

function builders.Thorn(model: Model, base: CFrame, def): Vector3
	decorPart(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.6, 0.6), CFrame = base * CFrame.new(0, 1.5, 0) * UPRIGHT, Color = STEM_COLOR })
	local head = decorPart(model, { Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = base * CFrame.new(0, 3.3, 0), Color = def.Color })
	for k = 0, 5 do
		decorPart(model, {
			Size = Vector3.new(0.3, 0.3, 1.6),
			CFrame = base * CFrame.new(0, 3.3, 0) * CFrame.Angles(0, math.rad(k * 60), 0) * CFrame.new(0, 0, -1.1) * CFrame.Angles(math.rad(-20), 0, 0),
			Color = Color3.fromRGB(255, 190, 210),
			Material = Enum.Material.Neon,
		})
	end
	return head.Position
end

function builders.Lantern(model: Model, base: CFrame, def): Vector3
	decorPart(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 0.5, 0.5), CFrame = base * CFrame.new(0, 2, 0) * UPRIGHT, Color = STEM_COLOR })
	for _, side in { -1, 1 } do
		decorPart(model, {
			Size = Vector3.new(1.6, 0.15, 0.8),
			CFrame = base * CFrame.new(side * 0.9, 1.4, 0) * CFrame.Angles(0, 0, math.rad(side * 20)),
			Color = Color3.fromRGB(90, 170, 80),
		})
	end
	local lamp = decorPart(model, { Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), CFrame = base * CFrame.new(0, 4.6, 0), Color = def.Color, Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Range = 12
	light.Brightness = 1.5
	light.Color = def.Color
	light.Parent = lamp
	return lamp.Position
end

function builders.Vine(model: Model, base: CFrame, def): Vector3
	for k = 0, 4 do
		decorPart(model, {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.2, 0.45, 0.45),
			CFrame = base * CFrame.Angles(0, math.rad(k * 72), 0) * CFrame.new(0, 1.4, -0.7) * CFrame.Angles(math.rad(-25), 0, 0) * UPRIGHT,
			Color = def.Color,
		})
	end
	local flower = decorPart(model, { Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CFrame = base * CFrame.new(0, 2.8, 0), Color = Color3.fromRGB(180, 110, 230), Material = Enum.Material.Neon })
	return flower.Position
end

-- Vesse toxique : champignon boursouflé qui libère un nuage de gaz vert
function builders.Toxic(model: Model, base: CFrame, def): Vector3
	decorPart(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1.2, 1.2), CFrame = base * CFrame.new(0, 0.8, 0) * UPRIGHT, Color = Color3.fromRGB(210, 200, 170) })
	local cap = decorPart(model, { Shape = Enum.PartType.Ball, Size = Vector3.new(3, 2.4, 3), CFrame = base * CFrame.new(0, 2.2, 0), Color = Color3.fromRGB(120, 70, 140) })
	for k = 0, 5 do
		local angle = math.rad(k * 60)
		decorPart(model, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.6, 0.6, 0.6),
			CFrame = base * CFrame.new(math.cos(angle) * 1.2, 2.7, math.sin(angle) * 1.2),
			Color = def.Color,
			Material = Enum.Material.Neon,
		})
	end
	local gas = Instance.new("ParticleEmitter")
	gas.Texture = "rbxasset://textures/particles/smoke_main.dds"
	gas.Color = ColorSequence.new(def.Color, Color3.fromRGB(90, 140, 40))
	gas.LightEmission = 0.4
	gas.Size = NumberSequence.new(2, 6)
	gas.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
	gas.Lifetime = NumberRange.new(2.5, 3.5)
	gas.Rate = 10
	gas.Speed = NumberRange.new(def.Range / 3.5, def.Range / 2.5) -- le nuage couvre à peu près la zone d'effet
	gas.SpreadAngle = Vector2.new(180, 15)
	gas.Drag = 1
	gas.Parent = cap
	return cap.Position
end

-- Fleur de rosée (peu commune) : corolle bleue et goutte lumineuse qui soigne les joueurs
function builders.Dew(model: Model, base: CFrame, def): Vector3
	decorPart(model, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.45, 0.45), CFrame = base * CFrame.new(0, 1.5, 0) * UPRIGHT, Color = Color3.fromRGB(80, 160, 110) })
	for k = 0, 5 do
		decorPart(model, {
			Size = Vector3.new(1.2, 0.25, 2.6),
			CFrame = base * CFrame.new(0, 3, 0) * CFrame.Angles(0, math.rad(k * 60), 0) * CFrame.new(0, 0, -1.2) * CFrame.Angles(math.rad(30), 0, 0),
			Color = Color3.fromRGB(235, 245, 255),
		})
	end
	local drop = decorPart(model, { Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = base * CFrame.new(0, 3.4, 0), Color = def.Color, Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Color = def.Color
	light.Range = def.Range
	light.Brightness = 1.2
	light.Parent = drop
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(def.Color)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.4)
	sparkles.Lifetime = NumberRange.new(1.5, 2.5)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(2, 4)
	sparkles.SpreadAngle = Vector2.new(180, 30)
	sparkles.Parent = drop
	return drop.Position
end

local function rangeDisc(model: Model, base: CFrame, def)
	if not def.Range then
		return
	end
	decorPart(model, {
		Name = "Range",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.05, def.Range * 2, def.Range * 2),
		CFrame = base * CFrame.new(0, -0.15, 0) * UPRIGHT,
		Color = def.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.92,
	})
end

local function setPlotEnabled(plot: Plot, enabled: boolean)
	plot.prompt.Enabled = enabled
	plot.part.Color = if enabled then Color3.fromRGB(110, 75, 45) else Color3.fromRGB(80, 55, 35)
end

function PlantManager.tryPlant(player: Player, plot: Plot)
	local profile = Progression.get(player)
	if not profile then
		return
	end
	local session = profile.session
	local now = os.clock()
	if now - session.LastPlantAt < Config.Player.ActionCooldown then
		return
	end
	session.LastPlantAt = now

	if not RoundState.isPhase("Prep", "Night") then
		Net.notify(player, "Notify_WrongPhasePlant")
		return
	end
	if plot.plant then
		Net.notify(player, "Notify_PlotTaken")
		return
	end
	if not Net.isWithin(player, plot.part.Position, Config.Player.InteractDistance) then
		Net.notify(player, "Notify_TooFar")
		return
	end
	local plantId = session.Selected
	local def = plantId and Config.PlantsById[plantId]
	if not def or not profile.data.Unlocked[plantId] or not table.find(Progression.activeLoadout(profile), plantId) then
		Net.notify(player, "Notify_NoSeedSelected")
		return
	end
	if session.Sap < def.Cost then
		Net.notify(player, "Notify_NotEnoughSap", def.Cost)
		return
	end

	session.Sap -= def.Cost
	session.Plants += 1

	local base = CFrame.new(plot.part.Position + Vector3.new(0, plot.part.Size.Y / 2, 0))
	local model = Instance.new("Model")
	model.Name = def.Id
	local tip = builders[def.Id](model, base, def)
	rangeDisc(model, base, def)
	if Progression.hasPetals(profile) then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 215, 90)
		sparkles.Parent = model:FindFirstChildWhichIsA("BasePart")
	end
	model:SetAttribute("Owner", player.Name)
	model.Parent = folder

	plot.plant = {
		def = def,
		owner = player,
		model = model,
		origin = plot.part.Position,
		tip = tip,
		nextAttack = 0,
		-- Les bonus du propriétaire sont figés au moment de planter
		damageMultiplier = Progression.thornDamageMultiplier(profile),
		healMultiplier = Progression.lanternHealMultiplier(profile),
	}
	setPlotEnabled(plot, false)
	Net.notify(player, "Notify_Planted", Strings.get(def.NameKey))
	Progression.pushState(player)
end

function PlantManager.clearAll()
	for _, plot in plots do
		if plot.plant then
			plot.plant.model:Destroy()
			plot.plant = nil
		end
		setPlotEnabled(plot, true)
	end
end

local function tick(dt: number)
	if not RoundState.isPhase("Night") then
		return
	end
	local now = os.clock()
	local totalHeal = 0
	for _, plot in plots do
		local plant = plot.plant
		if plant then
			local def = plant.def
			if def.Role == "Attack" then
				if now >= plant.nextAttack then
					local target = EnemyManager.findNearest(plant.origin, def.Range)
					if target then
						plant.nextAttack = now + def.Cooldown
						EnemyManager.flash(plant.tip, target.root.Position, def.Color)
						EnemyManager.damage(target, def.Damage * plant.damageMultiplier, plant.owner, true)
					end
				end
			elseif def.Role == "Heal" then
				totalHeal += def.HealPerSecond * plant.healMultiplier * dt
			elseif def.Role == "Slow" then
				EnemyManager.applySlow(plant.origin, def.Range, def.SlowFactor, TICK * 2.5)
			elseif def.Role == "Poison" then
				EnemyManager.damageInRange(plant.origin, def.Range, def.DamagePerSecond * dt, plant.owner)
			elseif def.Role == "HealPlayers" then
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					local root = character and character:FindFirstChild("HumanoidRootPart")
					if humanoid and root and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth then
						local offset = root.Position - plant.origin
						if Vector3.new(offset.X, 0, offset.Z).Magnitude <= def.Range then
							humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + def.HealPerSecond * dt)
						end
					end
				end
			end
		end
	end
	if totalHeal > 0 then
		RoundState.healHeart(math.min(totalHeal, Config.Heart.MaxHealPerSecond * dt))
	end
end

function PlantManager.init(world)
	folder = Instance.new("Folder")
	folder.Name = "Plants"
	folder.Parent = world.root

	for index, part in world.plots do
		local plot: Plot = {
			index = index,
			part = part,
			prompt = part:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt,
			plant = nil,
		}
		plots[index] = plot
		plot.prompt.Triggered:Connect(function(player)
			PlantManager.tryPlant(player, plot)
		end)
	end

	Net.on("SelectSeed", 0.1, function(player, plantId)
		if type(plantId) ~= "string" then
			return
		end
		local profile = Progression.get(player)
		if not profile then
			return
		end
		if table.find(Progression.activeLoadout(profile), plantId) then
			profile.session.Selected = plantId
			Progression.pushState(player)
		end
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= TICK then
			tick(accumulator)
			accumulator = 0
		end
	end)
end

return PlantManager
