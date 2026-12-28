--[[
	Net : crée les RemoteEvents et limite la fréquence des appels clients.
	Chaque handler client -> serveur a un délai minimal par joueur ; les appels
	trop rapprochés sont ignorés silencieusement.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local CLIENT_TO_SERVER = {
	"SelectSeed",
	"ToggleLoadout",
	"BuyUpgrade",
	"UnlockPlant",
	"Strike",
	"UseRescue",
	"BuyRescue",
	"PromptProduct",
	"SetReady",
	"RequestState",
	"ReviveWithSpores",
}

local SERVER_TO_CLIENT = {
	"PlayerState",
	"Notify",
	"RoundResult",
}

local remotes: { [string]: RemoteEvent } = {}
local lastCall: { [Player]: { [string]: number } } = {}

function Net.init()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, list in { CLIENT_TO_SERVER, SERVER_TO_CLIENT } do
		for _, name in list do
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
			remotes[name] = remote
		end
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

-- Renvoie true si l'action est autorisée (et enregistre l'appel).
function Net.allow(player: Player, actionName: string, cooldown: number): boolean
	local now = os.clock()
	local calls = lastCall[player]
	if not calls then
		calls = {}
		lastCall[player] = calls
	end
	local last = calls[actionName]
	if last and now - last < cooldown then
		return false
	end
	calls[actionName] = now
	return true
end

function Net.on(name: string, cooldown: number, handler: (Player, ...any) -> ())
	local remote = remotes[name]
	assert(remote, "Remote inconnu : " .. name)
	remote.OnServerEvent:Connect(function(player, ...)
		if not Net.allow(player, name, cooldown) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(string.format("[Net] Erreur dans %s pour %s : %s", name, player.Name, tostring(err)))
		end
	end)
end

function Net.fire(player: Player, name: string, ...)
	remotes[name]:FireClient(player, ...)
end

function Net.fireAll(name: string, ...)
	remotes[name]:FireAllClients(...)
end

function Net.notify(player: Player, key: string, ...)
	remotes.Notify:FireClient(player, key, ...)
end

function Net.notifyAll(key: string, ...)
	remotes.Notify:FireAllClients(key, ...)
end

-- Outils de validation communs -------------------------------------------------

function Net.getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Net.isWithin(player: Player, position: Vector3, maxDistance: number): boolean
	local root = Net.getRoot(player)
	if not root then
		return false
	end
	return (root.Position - position).Magnitude <= maxDistance
end

return Net
