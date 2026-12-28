--[[
	Point d'entrée serveur de "La Serre assiégée".
	L'ordre compte : réseau et état d'abord, puis le monde, puis les systèmes.
]]

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Server = script.Parent

local Net = require(Server.Net)
local RoundState = require(Server.RoundState)
local World = require(Server.World)
local Progression = require(Server.Progression)
local Monetization = require(Server.Monetization)
local Shop = require(Server.Shop)
local EnemyManager = require(Server.EnemyManager)
local PlantManager = require(Server.PlantManager)
local ResourceManager = require(Server.ResourceManager)
local RoundManager = require(Server.RoundManager)

Net.init()
RoundState.init()

local world = World.build()
RoundState.bindHeart(world.heart, world.heartFill, world.heartLabel)

Progression.init()
Monetization.init()
Shop.init()
EnemyManager.init(world)
PlantManager.init(world)
ResourceManager.init(world)
RoundManager.init(world)
Monetization.setReviveHandler({ canRevive = RoundManager.canRevive, revive = RoundManager.revive })
RoundManager.start()

-- Outil de test, UNIQUEMENT dans Studio : ServerStorage.SerreDebug:Invoke("spawn", "Queen", 1)
if RunService:IsStudio() then
	local debugHook = Instance.new("BindableFunction")
	debugHook.Name = "SerreDebug"
	debugHook.OnInvoke = function(command, a, b)
		if command == "spawn" then
			for i = 1, b or 1 do
				EnemyManager.spawn(a, 1, world.spawnPoints[math.random(#world.spawnPoints)])
			end
			return EnemyManager.count()
		elseif command == "heart" then
			RoundState.setHeart(a)
			return true
		elseif command == "clear" then
			EnemyManager.clear()
			return true
		elseif command == "spores" then
			for _, profile in Progression.all() do
				profile.data.Spores += a
				Progression.pushState(profile.player)
			end
			return true
		end
		return nil
	end
	debugHook.Parent = ServerStorage
end

print("[La Serre assiégée] Serveur prêt.")
