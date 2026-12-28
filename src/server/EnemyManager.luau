--[[
	EnemyManager : créatures déplacées par le serveur (une seule boucle à 20 Hz,
	déplacement groupé des racines avec BulkMoveTo). Pas de physique ni de pathfinding.

	Comportements :
	- Mêlée : avancent vers le cœur et le mordent.
	- À distance (Ranged) : s'arrêtent à StopDistance et crachent sur le cœur.
	- Attaques spéciales (Config.Enemies[].Abilities) contre les JOUEURS :
	  Spit (projectile esquivable), Charge (ruée), Slam (cercle rouge puis frappe), Summon.
	La vie des créatures et tous les dégâts sont gérés uniquement ici, côté serveur.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Net)
local RoundState = require(script.Parent.RoundState)
local Progression = require(script.Parent.Progression)
local EnemyModels = require(script.Parent.EnemyModels)

local EnemyManager = {}

export type Enemy = {
	typeId: string,
	def: any,
	model: Model,
	root: BasePart,
	tint: { { part: BasePart, color: Color3 } },
	fill: Frame,
	hp: number,
	maxHp: number,
	healthMultiplier: number,
	pos: Vector3,
	reach: number,
	nextAttack: number,
	slowUntil: number,
	slowFactor: number,
	slowed: boolean,
	flashing: boolean,
	dead: boolean,
	phase: number,
	ready: { number },
	goal: Vector3,
	charge: any,
	windup: any,
}

local TICK = 1 / 20
local SLOW_TINT = Color3.fromRGB(120, 230, 140)
local HIT_COLOR = Color3.fromRGB(255, 255, 255)

local enemies: { Enemy } = {}
local folder: Folder
local fxFolder: Folder
local heartCenter = Vector3.zero
local countListeners: { (number) -> () } = {}
local paused = false
local speedMultiplier = 1

local function notifyCount()
	for _, listener in countListeners do
		listener(#enemies)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Couleurs : ralenti (teinte verte) et éclair blanc à l'impact
local function applyTint(enemy: Enemy)
	for _, entry in enemy.tint do
		local color = entry.color
		if enemy.flashing then
			color = HIT_COLOR
		elseif enemy.slowed then
			color = color:Lerp(SLOW_TINT, 0.55)
		end
		entry.part.Color = color
	end
end

local function removeEnemy(enemy: Enemy)
	if enemy.dead then
		return
	end
	enemy.dead = true
	local index = table.find(enemies, enemy)
	if index then
		table.remove(enemies, index)
	end
	if enemy.windup and enemy.windup.ring then
		enemy.windup.ring:Destroy()
	end
	enemy.model:Destroy()
	notifyCount()
end

-- Effets visuels ------------------------------------------------------------------------

local function fxPart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	if props.Shape then
		part.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" then
			(part :: any)[key] = value
		end
	end
	part.Parent = fxFolder
	return part
end

-- Petit trait lumineux (attaque d'une plante ou d'un joueur)
function EnemyManager.flash(from: Vector3, to: Vector3, color: Color3)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	local beam = fxPart({ Color = color, Size = Vector3.new(0.25, 0.25, distance), CFrame = CFrame.lookAt((from + to) / 2, to) })
	Debris:AddItem(beam, 0.12)
end

-- Projectile visible ; onArrive est appelé à l'impact (la cible a pu esquiver)
local function projectile(from: Vector3, to: Vector3, color: Color3, size: number, onArrive: () -> ())
	local flight = math.clamp((to - from).Magnitude / 60, 0.25, 0.7)
	local ball = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(size, size, size), Color = color, CFrame = CFrame.new(from) })
	TweenService:Create(ball, TweenInfo.new(flight, Enum.EasingStyle.Linear), { Position = to }):Play()
	Debris:AddItem(ball, flight + 0.05)
	task.delay(flight, onArrive)
end

local function groundRing(center: Vector3, radius: number, color: Color3, transparency: number): Part
	return fxPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, radius * 2, radius * 2),
		CFrame = CFrame.new(flat(center) + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = transparency,
	})
end

-- Joueurs -------------------------------------------------------------------------------

type Target = { player: Player, humanoid: Humanoid, root: BasePart }

local function livingPlayers(): { Target }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health > 0 then
			table.insert(list, { player = player, humanoid = humanoid, root = root :: BasePart })
		end
	end
	return list
end

local function nearestPlayer(targets: { Target }, position: Vector3, range: number): Target?
	local best, bestDistance = nil, range
	for _, target in targets do
		local distance = flatDistance(target.root.Position, position)
		if distance <= bestDistance then
			best, bestDistance = target, distance
		end
	end
	return best
end

local function hurtPlayer(target: Target, amount: number)
	if target.humanoid.Health > 0 then
		target.humanoid:TakeDamage(amount)
	end
end

-- Apparition -----------------------------------------------------------------------------

function EnemyManager.spawn(typeId: string, healthMultiplier: number, spawnPoint: Vector3)
	local def = Config.Enemies[typeId]
	if not def then
		warn("[EnemyManager] Type inconnu : " .. tostring(typeId))
		return
	end
	local jitter = Vector3.new(math.random() * 6 - 3, 0, math.random() * 6 - 3)
	local pos = Vector3.new(spawnPoint.X, def.Height, spawnPoint.Z) + jitter
	local built = EnemyModels.build(typeId, def, CFrame.lookAt(pos, Vector3.new(heartCenter.X, def.Height, heartCenter.Z)))
	built.model.Parent = folder

	local now = os.clock()
	local ready = {}
	for i, ability in def.Abilities or {} do
		ready[i] = now + math.random() * (ability.Cooldown or 3)
	end
	-- Chaque créature vise sa propre place autour du cœur (évite qu'elles s'empilent)
	local reach = if def.StopDistance then def.StopDistance else Config.Heart.Radius + def.Radius + 0.5
	local fromHeart = flat(pos - heartCenter)
	local approach = if fromHeart.Magnitude > 0.1 then fromHeart.Unit else Vector3.new(0, 0, 1)
	local spread = math.rad(math.random(-55, 55))
	local rotated = Vector3.new(approach.X * math.cos(spread) - approach.Z * math.sin(spread), 0, approach.X * math.sin(spread) + approach.Z * math.cos(spread))
	local goal = flat(heartCenter) + rotated * reach
	local hp = def.Health * healthMultiplier
	table.insert(enemies, {
		typeId = typeId,
		def = def,
		model = built.model,
		root = built.root,
		tint = built.tint,
		fill = built.fill,
		hp = hp,
		maxHp = hp,
		healthMultiplier = healthMultiplier,
		pos = pos,
		reach = reach,
		goal = goal,
		nextAttack = 0,
		slowUntil = 0,
		slowFactor = 1,
		slowed = false,
		flashing = false,
		dead = false,
		phase = math.random() * 10,
		ready = ready,
		charge = nil,
		windup = nil,
	})
	if def.Boss then
		Net.notifyAll("Notify_BossArrives", Strings.get(def.NameKey))
	end
	notifyCount()
end

-- Dégâts ----------------------------------------------------------------------------------

-- Inflige des dégâts ; la participation est créditée au joueur source
function EnemyManager.damage(enemy: Enemy, amount: number, source: Player?, flashHit: boolean?)
	if enemy.dead or amount <= 0 then
		return
	end
	local dealt = math.min(amount, enemy.hp)
	enemy.hp -= amount
	Progression.addDamage(source, dealt)
	if enemy.hp <= 0 then
		removeEnemy(enemy)
		return
	end
	enemy.fill.Size = UDim2.fromScale(enemy.hp / enemy.maxHp, 1)
	if flashHit and not enemy.flashing then
		enemy.flashing = true
		applyTint(enemy)
		task.delay(0.1, function()
			if not enemy.dead then
				enemy.flashing = false
				applyTint(enemy)
			end
		end)
	end
end

-- Dégâts de zone (gaz toxique)
function EnemyManager.damageInRange(position: Vector3, range: number, amount: number, source: Player?)
	for _, enemy in table.clone(enemies) do
		if flatDistance(enemy.pos, position) <= range then
			EnemyManager.damage(enemy, amount, source, false)
		end
	end
end

function EnemyManager.findNearest(position: Vector3, range: number): Enemy?
	local best, bestDistance = nil, range
	for _, enemy in enemies do
		local distance = flatDistance(enemy.pos, position)
		if distance <= bestDistance then
			best, bestDistance = enemy, distance
		end
	end
	return best
end

-- Ralentissement : la valeur la plus forte s'applique, sans cumul
function EnemyManager.applySlow(position: Vector3, range: number, factor: number, duration: number)
	local now = os.clock()
	for _, enemy in enemies do
		if flatDistance(enemy.pos, position) <= range then
			if now < enemy.slowUntil then
				enemy.slowFactor = math.min(enemy.slowFactor, factor)
			else
				enemy.slowFactor = factor
			end
			enemy.slowUntil = now + duration
		end
	end
end

function EnemyManager.count(): number
	return #enemies
end

function EnemyManager.onCountChanged(listener: (number) -> ())
	table.insert(countListeners, listener)
end

function EnemyManager.clear()
	for _, enemy in table.clone(enemies) do
		removeEnemy(enemy)
	end
	fxFolder:ClearAllChildren()
end

-- Onde de choc (réanimation) : élimine les créatures proches, sans récompense
function EnemyManager.clearNear(position: Vector3, radius: number)
	for _, enemy in table.clone(enemies) do
		if flatDistance(enemy.pos, position) <= radius then
			removeEnemy(enemy)
		end
	end
	local ring = groundRing(position, radius, Color3.fromRGB(140, 255, 170), 0.3)
	TweenService:Create(ring, TweenInfo.new(0.8), { Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.9)
end

function EnemyManager.setPaused(value: boolean)
	paused = value
end

function EnemyManager.setSpeedMultiplier(value: number)
	speedMultiplier = value
end

-- Attaques spéciales ------------------------------------------------------------------------

local function resolveSlam(enemy: Enemy, targets: { Target })
	local windup = enemy.windup
	enemy.windup = nil
	local ability = windup.ability
	for _, target in targets do
		if flatDistance(target.root.Position, enemy.pos) <= ability.Range then
			hurtPlayer(target, ability.Damage)
		end
	end
	local ring = windup.ring
	ring.Color = Color3.fromRGB(255, 200, 120)
	ring.Transparency = 0.2
	TweenService:Create(ring, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.45)
end

-- Renvoie true si la créature est occupée (immobile) ce tick
local function useAbilities(enemy: Enemy, now: number, targets: { Target }, summons: { any }): boolean
	if enemy.windup then
		if now >= enemy.windup.at then
			resolveSlam(enemy, targets)
		end
		return true
	end
	if enemy.charge then
		return false
	end
	for i, ability in enemy.def.Abilities or {} do
		if now >= enemy.ready[i] then
			if ability.Kind == "Slam" then
				if nearestPlayer(targets, enemy.pos, ability.Range) then
					enemy.ready[i] = now + ability.Cooldown
					enemy.windup = {
						ability = ability,
						at = now + ability.Windup,
						ring = groundRing(enemy.pos, ability.Range, Color3.fromRGB(255, 50, 50), 0.6),
					}
					return true
				end
			elseif ability.Kind == "Spit" then
				local target = nearestPlayer(targets, enemy.pos, ability.Range)
				if target then
					enemy.ready[i] = now + ability.Cooldown
					local aim = target.root.Position
					projectile(enemy.root.Position, aim, Color3.fromRGB(170, 255, 80), 0.9, function()
						-- Esquivable : il faut encore être près du point visé à l'impact
						if target.root.Parent and (target.root.Position - aim).Magnitude <= 5 then
							hurtPlayer(target, ability.Damage)
						end
					end)
				end
			elseif ability.Kind == "Charge" then
				local target = nearestPlayer(targets, enemy.pos, ability.Range)
				if target then
					enemy.ready[i] = now + ability.Cooldown
					local aim = flat(target.root.Position)
					local direction = (aim - flat(enemy.pos))
					if direction.Magnitude > 0.5 then
						enemy.charge = {
							ability = ability,
							goal = aim + direction.Unit * 4, -- traverse un peu au-delà de la cible
							untilTime = now + ability.Duration,
							hit = {},
						}
					end
				end
			elseif ability.Kind == "Summon" then
				enemy.ready[i] = now + ability.Cooldown
				for _ = 1, ability.Count do
					table.insert(summons, { typeId = ability.Type, multiplier = enemy.healthMultiplier, at = enemy.pos })
				end
			end
		end
	end
	return false
end

-- Boucle principale ----------------------------------------------------------------------------

local function step(dt: number)
	if paused then
		return
	end
	local now = os.clock()
	local targets = livingPlayers()
	local roots, cframes = {}, {}
	local summons = {}
	local heartTop = heartCenter + Vector3.new(0, 9, 0)

	for _, enemy in enemies do
		local def = enemy.def
		local slowed = now < enemy.slowUntil
		if slowed ~= enemy.slowed then
			enemy.slowed = slowed
			applyTint(enemy)
		end

		local busy = useAbilities(enemy, now, targets, summons)
		local y = def.Height
		if def.Flying then
			y += math.sin(now * 5 + enemy.phase) * 0.6
		end
		local moved = false
		local facing = Vector3.new(heartCenter.X, enemy.pos.Y, heartCenter.Z) - enemy.pos

		if enemy.charge then
			local charge = enemy.charge
			local offset = Vector3.new(charge.goal.X, enemy.pos.Y, charge.goal.Z) - enemy.pos
			local distance = offset.Magnitude
			if now > charge.untilTime or distance < 1 then
				enemy.charge = nil
			else
				local direction = offset / distance
				enemy.pos += direction * math.min(charge.ability.Speed * dt, distance)
				facing = direction
				moved = true
				for _, target in targets do
					if not charge.hit[target.player] and flatDistance(target.root.Position, enemy.pos) <= def.Radius + 2.5 then
						charge.hit[target.player] = true
						hurtPlayer(target, charge.ability.Damage)
					end
				end
			end
		elseif not busy then
			local offset = Vector3.new(enemy.goal.X, enemy.pos.Y, enemy.goal.Z) - enemy.pos
			local distance = offset.Magnitude
			if distance > 0.3 then
				local speed = def.Speed * speedMultiplier * (if slowed then enemy.slowFactor else 1)
				local direction = offset / distance
				enemy.pos += direction * math.min(speed * dt, distance)
				facing = direction
				moved = true
			elseif now >= enemy.nextAttack then
				enemy.nextAttack = now + def.AttackCooldown
				if def.Ranged then
					projectile(enemy.root.Position, heartTop, Color3.fromRGB(170, 255, 80), 1, function()
						RoundState.damageHeart(def.Damage)
					end)
				else
					RoundState.damageHeart(def.Damage)
				end
			end
		end

		-- Petite animation : trottinement au sol, vol ondulant
		local bob = if def.Flying then 0 elseif moved then math.abs(math.sin(now * 10 + enemy.phase)) * 0.25 else 0
		local position = Vector3.new(enemy.pos.X, y + bob, enemy.pos.Z)
		enemy.pos = Vector3.new(enemy.pos.X, def.Height, enemy.pos.Z)
		if facing.Magnitude > 0.01 then
			table.insert(roots, enemy.root)
			table.insert(cframes, CFrame.lookAt(position, position + Vector3.new(facing.X, 0, facing.Z)))
		end
	end

	if #roots > 0 then
		Workspace:BulkMoveTo(roots, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, summon in summons do
		if #enemies < Config.Difficulty.MaxAliveEnemies then
			EnemyManager.spawn(summon.typeId, summon.multiplier, summon.at)
		end
	end
end

function EnemyManager.init(world)
	heartCenter = world.center
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = world.root
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "CreatureEffects"
	fxFolder.Parent = world.root

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		if #enemies == 0 then
			accumulator = 0
			return
		end
		accumulator += dt
		if accumulator >= TICK then
			step(math.min(accumulator, 0.25))
			accumulator = 0
		end
	end)

	-- Attaque du joueur : le serveur choisit la cible la plus proche à portée
	Net.on("Strike", Config.Player.StrikeCooldown, function(player)
		if not RoundState.isPhase("Night") then
			return
		end
		local root = Net.getRoot(player)
		if not root then
			return
		end
		local target = EnemyManager.findNearest(root.Position, Config.Player.StrikeRange)
		if not target then
			Net.notify(player, "Notify_NoTarget")
			return
		end
		EnemyManager.flash(root.Position, target.root.Position, Color3.fromRGB(255, 240, 150))
		EnemyManager.damage(target, Config.Player.StrikeDamage, player, true)
	end)
end

return EnemyManager
