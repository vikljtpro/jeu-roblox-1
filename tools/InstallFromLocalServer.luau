--[[
	Installation SANS Rojo (alternative de secours).
	1. Dans un terminal, à la racine du projet :  ruby -run -e httpd src -p 8765 -b 127.0.0.1
	2. Dans Roblox Studio, coller ce script dans la barre de commande (View > Command Bar) et Entrée.
	Il recrée les scripts aux mêmes emplacements que default.project.json (Rojo).
]]

local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8765/"

local FILES = {
	shared = { "Config", "Strings" },
	server = { "Main.server", "Net", "RoundState", "Build", "Decor", "World", "Progression", "Monetization", "Shop", "EnemyModels", "EnemyManager", "PlantManager", "ResourceManager", "RoundManager" },
	client = { "Main.client", "UiKit", "Prices", "Hud", "ShopPanel" },
}

local function folderAt(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local targets = {
	shared = folderAt(game:GetService("ReplicatedStorage"), "Shared"),
	server = folderAt(game:GetService("ServerScriptService"), "Server"),
	client = folderAt(game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "Client"),
}

local count = 0
for dir, names in FILES do
	for _, fileName in names do
		local source = HttpService:GetAsync(BASE .. dir .. "/" .. fileName .. ".luau")
		local className, name = "ModuleScript", fileName
		if string.sub(fileName, -7) == ".server" then
			className, name = "Script", string.sub(fileName, 1, -8)
		elseif string.sub(fileName, -7) == ".client" then
			className, name = "LocalScript", string.sub(fileName, 1, -8)
		end
		local script = Instance.new(className)
		script.Name = name
		script.Source = source
		script.Parent = targets[dir]
		count += 1
	end
end
print(string.format("[La Serre assiégée] %d scripts installés.", count))
return count
