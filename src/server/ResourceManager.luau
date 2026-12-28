--[[
	ResourceManager : champignons à sève. Récolte validée côté serveur
	(phase, distance, champignon disponible), puis repousse après un délai.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(script.Parent.Net)
local RoundState = require(script.Parent.RoundState)
local Progression = require(script.Parent.Progression)

local ResourceManager = {}

local READY_COLOR = Color3.fromRGB(80, 200, 255)
local EMPTY_COLOR = Color3.fromRGB(90, 100, 110)

type Node = { cap: BasePart, prompt: ProximityPrompt, ready: boolean, generation: number }

local nodes: { Node } = {}

local function setReady(node: Node, ready: boolean)
	node.ready = ready
	node.prompt.Enabled = ready
	node.cap.Color = if ready then READY_COLOR else EMPTY_COLOR
	node.cap.Material = if ready then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local light = node.cap:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = ready
	end
end

local function harvest(player: Player, node: Node)
	local profile = Progression.get(player)
	if not profile then
		return
	end
	if not RoundState.isPhase("Prep", "Night") then
		Net.notify(player, "Notify_WrongPhaseHarvest")
		return
	end
	if not node.ready then
		Net.notify(player, "Notify_NodeEmpty")
		return
	end
	if not Net.isWithin(player, node.cap.Position, Config.Player.InteractDistance) then
		Net.notify(player, "Notify_TooFar")
		return
	end

	local before = math.floor(profile.session.Sap)
	Progression.addSap(profile, Progression.harvestAmount(profile))
	profile.session.Harvests += 1
	Net.notify(player, "Notify_Harvested", math.floor(profile.session.Sap) - before)
	Progression.pushState(player)

	setReady(node, false)
	node.generation += 1
	local generation = node.generation
	task.delay(Config.Sap.NodeCooldown, function()
		if node.generation == generation then
			setReady(node, true)
		end
	end)
end

function ResourceManager.reset()
	for _, node in nodes do
		node.generation += 1
		setReady(node, true)
	end
end

function ResourceManager.init(world)
	for _, cap in world.nodes do
		local node: Node = {
			cap = cap,
			prompt = cap:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt,
			ready = true,
			generation = 0,
		}
		table.insert(nodes, node)
		node.prompt.Triggered:Connect(function(player)
			harvest(player, node)
		end)
	end
end

return ResourceManager
