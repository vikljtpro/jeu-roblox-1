--[[
	Config : TOUTES les valeurs d'équilibrage du jeu sont ici.
	Durées en secondes, distances en studs, prix en spores.
	Ce module est partagé (lu par le serveur ET par l'interface), il ne contient aucun secret.
]]

local Config = {}

-- Déroulement d'une manche (~6 minutes au total)
Config.Rounds = {
	IntermissionTime = 15, -- pause avant la journée (choix des graines, boutique)
	PrepTime = 180, -- journée : récolte + plantation (3 minutes)
	ReadySkipDelay = 3, -- si tous les joueurs sont prêts, la journée se termine après ce délai
	NightMaxTime = 330, -- durée maximale de la nuit ; à l'aube, la serre a tenu
	WaveBreakTime = 7, -- pause entre deux vagues
	ResultsTime = 10, -- écran de victoire / défaite
	StartLevel = 1,
	MaxLevel = 15, -- le niveau monte après une victoire, baisse après une défaite
}

-- Cœur de la serre
Config.Heart = {
	BaseHealth = 450,
	HealthPerExtraPlayer = 140, -- plus de joueurs = plus de créatures, donc un cœur plus solide
	MaxHealPerSecond = 8, -- plafond de soin cumulé des fleurs-lanternes
	Radius = 7, -- rayon du socle : les créatures s'arrêtent à cette distance
}

-- Carte : disposition de l'arène (angles en degrés, 90 = direction du lobby)
Config.Map = {
	Center = Vector3.new(0, 0, -210),
	ArenaRadius = 100,
	LobbyAngle = 90,
	GateAngles = { -90, -40, -140, 10, 170 },
	PlotRings = {
		{ Radius = 15, Count = 6, Offset = 0 },
		{ Radius = 29, Count = 10, Offset = 18 },
		{ Radius = 45, Count = 12, Offset = 7.5 },
	},
	NodeRing = { Radius = 68, Count = 10, Offset = 0 },
	EntryDistance = 55, -- point d'arrivée dans l'arène au lever du jour (et à la réapparition)
	TerrainSize = 1200,
}

-- Sève : ressource de manche (remise à zéro à chaque manche), sert à planter
Config.Sap = {
	StartAmount = 6,
	HarvestAmount = 2,
	NodeCooldown = 12, -- un champignon repousse après ce délai
	HarvestHold = 0.5, -- durée d'appui pour récolter
	Max = 80,
}

-- Joueur (actions vérifiées côté serveur)
Config.Player = {
	BaseMaxHealth = 100,
	RespawnTime = 5, -- délai de réapparition après avoir été mis K.-O. par une créature
	InteractDistance = 14, -- distance max pour planter / récolter (le prompt est à 10, marge pour la latence)
	ActionCooldown = 0.25, -- délai minimal entre deux plantations
	StrikeDamage = 12,
	StrikeRange = 12,
	StrikeCooldown = 0.5,
}

--[[
	Plantes.
	Role : "Attack" (épines), "Heal" (soigne le cœur), "Slow" (ralentit),
	       "Poison" (gaz : dégâts continus en zone), "HealPlayers" (soigne les joueurs dans sa zone).
	Rarity : "Common" ou "Uncommon" (plus chère à débloquer et à planter).
]]
Config.Plants = {
	{
		Id = "Thorn",
		NameKey = "Plant_Thorn_Name",
		DescKey = "Plant_Thorn_Desc",
		Role = "Attack",
		Rarity = "Common",
		Cost = 3, -- en sève
		UnlockPrice = 0, -- en spores (0 = disponible dès le départ)
		Range = 15,
		Damage = 12,
		Cooldown = 0.8,
		Color = Color3.fromRGB(220, 70, 110),
	},
	{
		Id = "Lantern",
		NameKey = "Plant_Lantern_Name",
		DescKey = "Plant_Lantern_Desc",
		Role = "Heal",
		Rarity = "Common",
		Cost = 4,
		UnlockPrice = 0,
		HealPerSecond = 2,
		Color = Color3.fromRGB(255, 210, 90),
	},
	{
		Id = "Vine",
		NameKey = "Plant_Vine_Name",
		DescKey = "Plant_Vine_Desc",
		Role = "Slow",
		Rarity = "Common",
		Cost = 3,
		UnlockPrice = 30,
		Range = 13,
		SlowFactor = 0.5, -- vitesse multipliée par 0,5 (ne se cumule pas)
		Color = Color3.fromRGB(90, 200, 120),
	},
	{
		Id = "Toxic",
		NameKey = "Plant_Toxic_Name",
		DescKey = "Plant_Toxic_Desc",
		Role = "Poison",
		Rarity = "Common",
		Cost = 4,
		UnlockPrice = 45,
		Range = 11,
		DamagePerSecond = 7, -- à chaque créature dans le nuage
		Color = Color3.fromRGB(150, 220, 60),
	},
	{
		Id = "Dew",
		NameKey = "Plant_Dew_Name",
		DescKey = "Plant_Dew_Desc",
		Role = "HealPlayers",
		Rarity = "Uncommon",
		Cost = 6,
		UnlockPrice = 80,
		Range = 13,
		HealPerSecond = 8, -- PV rendus par seconde à chaque joueur dans la zone
		Color = Color3.fromRGB(120, 220, 255),
	},
}

Config.Rarities = {
	Common = { NameKey = "Rarity_Common", Color = Color3.fromRGB(200, 210, 200) },
	Uncommon = { NameKey = "Rarity_Uncommon", Color = Color3.fromRGB(90, 200, 255) },
}

--[[
	Créatures.
	Radius : rayon utilisé pour s'arrêter devant le cœur. Height : hauteur du centre du corps.
	StopDistance : les créatures à distance s'arrêtent à cette distance du cœur.
	Abilities : attaques spéciales.
	  Spit   : crache sur le joueur le plus proche à portée.
	  Charge : fonce sur un joueur proche et le percute.
	  Slam   : frappe le sol après un temps d'alerte (cercle rouge) : dégâts aux joueurs proches.
	  Summon : invoque des créatures.
]]
Config.Enemies = {
	Crawler = {
		NameKey = "Enemy_Crawler",
		Health = 60,
		Speed = 8,
		Damage = 6,
		AttackCooldown = 1,
		Radius = 1.4,
		Height = 1.6,
		Color = Color3.fromRGB(140, 70, 190),
	},
	Swarmling = {
		NameKey = "Enemy_Swarmling",
		Health = 20,
		Speed = 13,
		Damage = 2,
		AttackCooldown = 0.7,
		Radius = 0.8,
		Height = 1,
		Color = Color3.fromRGB(170, 40, 60),
	},
	Moth = {
		NameKey = "Enemy_Moth",
		Health = 32,
		Speed = 12.5,
		Damage = 3,
		AttackCooldown = 0.8,
		Radius = 1.2,
		Height = 5,
		Flying = true,
		Color = Color3.fromRGB(235, 190, 70),
	},
	Spitter = {
		NameKey = "Enemy_Spitter",
		Health = 90,
		Speed = 6,
		Damage = 7, -- crachat sur le cœur
		AttackCooldown = 2,
		Radius = 1.8,
		Height = 2.4,
		StopDistance = 24,
		Ranged = true,
		Color = Color3.fromRGB(150, 190, 60),
		Abilities = {
			{ Kind = "Spit", Range = 28, Damage = 9, Cooldown = 2.4 },
		},
	},
	Beetle = {
		NameKey = "Enemy_Beetle",
		Health = 200,
		Speed = 5.5,
		Damage = 10,
		AttackCooldown = 1.2,
		Radius = 2.6,
		Height = 1.8,
		Color = Color3.fromRGB(60, 50, 90),
		Abilities = {
			{ Kind = "Charge", Range = 16, Damage = 16, Cooldown = 5, Speed = 26, Duration = 1.2 },
		},
	},
	Brute = {
		NameKey = "Enemy_Brute",
		Health = 500,
		Speed = 4,
		Damage = 20,
		AttackCooldown = 1.6,
		Radius = 3.4,
		Height = 4.2,
		Elite = true,
		Color = Color3.fromRGB(80, 100, 60),
		Abilities = {
			{ Kind = "Slam", Range = 13, Damage = 24, Cooldown = 3.5, Windup = 0.9 },
		},
	},
	Queen = {
		NameKey = "Enemy_Queen",
		Health = 2200,
		Speed = 3.2,
		Damage = 35,
		AttackCooldown = 2,
		Radius = 5.5,
		Height = 6.5,
		Boss = true,
		Color = Color3.fromRGB(90, 30, 110),
		Abilities = {
			{ Kind = "Slam", Range = 17, Damage = 30, Cooldown = 4.5, Windup = 1.1 },
			{ Kind = "Summon", Type = "Swarmling", Count = 4, Cooldown = 9 },
			{ Kind = "Spit", Range = 34, Damage = 12, Cooldown = 3 },
		},
	},
}

-- Composition des vagues (pour 1 joueur, niveau 1). On joue les N premières selon le niveau.
Config.Waves = {
	{ { Type = "Crawler", Count = 6 } },
	{ { Type = "Crawler", Count = 7 }, { Type = "Swarmling", Count = 6 } },
	{ { Type = "Crawler", Count = 6 }, { Type = "Moth", Count = 4 }, { Type = "Beetle", Count = 2 } },
	{ { Type = "Spitter", Count = 3 }, { Type = "Crawler", Count = 8 }, { Type = "Swarmling", Count = 8 } },
	{ { Type = "Brute", Count = 1 }, { Type = "Crawler", Count = 8 }, { Type = "Moth", Count = 5 } },
	{ { Type = "Beetle", Count = 4 }, { Type = "Spitter", Count = 4 }, { Type = "Swarmling", Count = 10 } },
	{ { Type = "Moth", Count = 10 }, { Type = "Crawler", Count = 10 }, { Type = "Spitter", Count = 3 } },
	{ { Type = "Brute", Count = 2 }, { Type = "Beetle", Count = 4 }, { Type = "Swarmling", Count = 12 } },
	{ { Type = "Spitter", Count = 6 }, { Type = "Moth", Count = 8 }, { Type = "Beetle", Count = 4 }, { Type = "Crawler", Count = 8 } },
	{ { Type = "Queen", Count = 1 }, { Type = "Swarmling", Count = 10 }, { Type = "Crawler", Count = 8 } },
	{ { Type = "Brute", Count = 3 }, { Type = "Spitter", Count = 6 }, { Type = "Moth", Count = 10 } },
	{ { Type = "Queen", Count = 1 }, { Type = "Brute", Count = 2 }, { Type = "Beetle", Count = 6 }, { Type = "Swarmling", Count = 14 } },
}

Config.Difficulty = {
	BaseWaves = 4, -- vagues au niveau 1
	ExtraWaveEveryLevels = 1, -- +1 vague par niveau (max = nombre de vagues définies)
	HealthPerLevel = 0.12, -- +12 % de vie des créatures par niveau
	CountPerExtraPlayer = 0.35, -- +35 % de créatures par joueur supplémentaire
	SpawnInterval = 1,
	MaxAliveEnemies = 35, -- plafond pour rester fluide sur téléphone
}

-- Modificateurs de nuit : un seul tiré au hasard par nuit à partir du niveau MinLevel
Config.NightModifiers = {
	MinLevel = 2,
	Chance = 0.6,
	List = {
		{ Id = "Mist", NameKey = "Modifier_Mist", SpeedMultiplier = 1.2 },
		{ Id = "FullMoon", NameKey = "Modifier_FullMoon", HealthMultiplier = 1.25 },
		{ Id = "Swarm", NameKey = "Modifier_Swarm", CountMultiplier = 1.4 },
		{ Id = "Calm", NameKey = "Modifier_Calm", CountMultiplier = 0.85, RewardMultiplier = 0.9 },
	},
}

-- Récompenses (accordées par le serveur en fin de manche)
Config.Rewards = {
	SporesPerWave = 4,
	SporesPerWaveIndex = 1, -- la vague n rapporte SporesPerWave + (n - 1) * SporesPerWaveIndex
	VictoryBonus = 8,
	VictoryBonusPerLevel = 2,
	ParticipationMax = 8,
	ParticipationPerHarvest = 0.5,
	ParticipationPerPlant = 1,
	ParticipationPerDamage = 1 / 40,
	MinParticipation = 1, -- un joueur totalement inactif ne gagne rien (anti-AFK)
}

-- Sacoche de graines : nombre de types de graines emportés dans une manche
Config.Loadout = {
	BaseSlots = 3,
	MaxSlots = 5,
}

-- Améliorations permanentes achetées avec des spores.
-- Prix d'un niveau = BasePrice + PriceStep * niveau actuel.
Config.Upgrades = {
	{ Id = "SharpThorns", NameKey = "Upgrade_SharpThorns_Name", DescKey = "Upgrade_SharpThorns_Desc", MaxLevel = 5, BasePrice = 20, PriceStep = 15, Effect = 0.10 },
	{ Id = "RichHarvest", NameKey = "Upgrade_RichHarvest_Name", DescKey = "Upgrade_RichHarvest_Desc", MaxLevel = 3, BasePrice = 25, PriceStep = 20, Effect = 1 },
	{ Id = "SeedReserve", NameKey = "Upgrade_SeedReserve_Name", DescKey = "Upgrade_SeedReserve_Desc", MaxLevel = 5, BasePrice = 15, PriceStep = 10, Effect = 2 },
	{ Id = "BrightLantern", NameKey = "Upgrade_BrightLantern_Name", DescKey = "Upgrade_BrightLantern_Desc", MaxLevel = 3, BasePrice = 25, PriceStep = 20, Effect = 0.25 },
	{ Id = "ToughBark", NameKey = "Upgrade_ToughBark_Name", DescKey = "Upgrade_ToughBark_Desc", MaxLevel = 3, BasePrice = 30, PriceStep = 20, Effect = 20 },
	{ Id = "SeedPouch", NameKey = "Upgrade_SeedPouch_Name", DescKey = "Upgrade_SeedPouch_Desc", MaxLevel = 1, BasePrice = 60, PriceStep = 0, Effect = 1 },
	{ Id = "GoldenPetals", NameKey = "Upgrade_GoldenPetals_Name", DescKey = "Upgrade_GoldenPetals_Desc", MaxLevel = 1, BasePrice = 120, PriceStep = 0, Effect = 0, Cosmetic = true },
}

-- Secours : soigne le cœur, une seule fois par manche pour toute la serre.
-- Les charges s'achètent avec des spores (gratuit) ou en Robux.
Config.Rescue = {
	SporePrice = 45,
	HealFraction = 0.35,
	MaxPerRound = 1,
	MaxChargesFromSpores = 3, -- on ne peut pas stocker plus de 3 charges achetées en spores
}

-- Réanimation : quand le cœur tombe, une fenêtre s'ouvre pour relever la serre
-- et continuer la nuit (pas de défaite, pas de perte de niveau).
-- Payable en spores (gratuit) ou en Robux. Une seule fois par nuit.
Config.Revive = {
	WindowSeconds = 15,
	HeartFraction = 0.5, -- vie du cœur après réanimation
	ClearRadius = 30, -- onde de choc : élimine les créatures proches du cœur
	SporePrice = 120,
	MaxPerNight = 1,
}

--[[
	Achats Robux : points d'intégration, TOUS DÉSACTIVÉS tant qu'un ID réel n'est pas saisi.
	Pour activer : créer le pass / produit dans Creator Dashboard
	(Expérience > Monetization > Passes ou Developer Products), copier son ID ici,
	puis mettre Enabled = true. Ne jamais inventer d'ID.
	Grant (produits) : "Spores" (ajoute Amount spores), "Rescue" (ajoute Charges secours),
	"Revive" (réanime le cœur ; converti en charge de secours si plus possible).
]]
Config.Products = {
	ExtraSlotPass = { Kind = "GamePass", Id = 0, Enabled = false, Order = 10, NameKey = "Product_ExtraSlot_Name", DescKey = "Product_ExtraSlot_Desc" },
	HarvestBonusPass = { Kind = "GamePass", Id = 0, Enabled = false, Order = 11, Bonus = 0.10, NameKey = "Product_HarvestBonus_Name", DescKey = "Product_HarvestBonus_Desc" },
	PetalsPass = { Kind = "GamePass", Id = 0, Enabled = false, Order = 12, NameKey = "Product_Petals_Name", DescKey = "Product_Petals_Desc" },
	SporePackSmall = { Kind = "DevProduct", Grant = "Spores", Amount = 100, Id = 3747369767, Enabled = true, Order = 1, NameKey = "Product_SporesSmall_Name", DescKey = "Product_Spores_Desc" },
	SporePackMedium = { Kind = "DevProduct", Grant = "Spores", Amount = 320, Id = 3747369826, Enabled = true, Order = 2, NameKey = "Product_SporesMedium_Name", DescKey = "Product_Spores_Desc" },
	SporePackLarge = { Kind = "DevProduct", Grant = "Spores", Amount = 900, Id = 3747369834, Enabled = true, Order = 3, NameKey = "Product_SporesLarge_Name", DescKey = "Product_Spores_Desc" },
	RescueProduct = { Kind = "DevProduct", Grant = "Rescue", Charges = 1, Id = 0, Enabled = false, Order = 4, NameKey = "Product_Rescue_Name", DescKey = "Product_Rescue_Desc" },
	-- Affiché uniquement dans la fenêtre de réanimation, pas dans la boutique
	ReviveProduct = { Kind = "DevProduct", Grant = "Revive", Id = 3747369841, Enabled = true, Order = 99, HiddenInShop = true, NameKey = "Product_Revive_Name", DescKey = "Product_Revive_Desc" },
}

Config.Limits = {
	MaxPaidHarvestBonus = 0.10, -- plafond dur du bonus de récolte payant
}

-- Sauvegarde
Config.Data = {
	StoreName = "SerreAssiegee_Joueurs_v1",
	KeyPrefix = "player_",
	SchemaVersion = 1,
	LoadRetries = 3,
	SaveRetries = 3,
	AutosaveInterval = 180, -- sauvegarde périodique seulement si des données ont changé
	MaxStoredReceipts = 50,
}

-- Index pratiques -------------------------------------------------------------

Config.PlantsById = {}
for _, plant in Config.Plants do
	Config.PlantsById[plant.Id] = plant
end

Config.UpgradesById = {}
for _, upgrade in Config.Upgrades do
	Config.UpgradesById[upgrade.Id] = upgrade
end

function Config.upgradePrice(upgrade, currentLevel: number): number
	return upgrade.BasePrice + upgrade.PriceStep * currentLevel
end

function Config.isProductActive(product): boolean
	return product ~= nil and product.Enabled == true and type(product.Id) == "number" and product.Id > 0
end

return Config
