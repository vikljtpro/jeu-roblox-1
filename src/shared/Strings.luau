--[[
	Strings : tous les textes affichés, regroupés pour une traduction future.
	Utilisation : Strings.get("Cle", arg1, arg2) -> string.format si des arguments sont donnés.
	Dans un texte utilisé AVEC arguments, écrire %% pour afficher un signe %.
]]

local Strings = {}

Strings.Locale = "fr"

local fr = {
	GameTitle = "La Serre assiégée",

	-- Phases
	Phase_Waiting = "En attente",
	Phase_Intermission = "Pause",
	Phase_Prep = "Jour : préparation",
	Phase_Night = "Nuit : attaque !",
	Phase_Victory = "Victoire !",
	Phase_Defeat = "Défaite...",

	Objective_Waiting = "En attente de joueurs...",
	Objective_Intermission = "Prépare ta sacoche de graines dans la Boutique. La journée commence bientôt.",
	Objective_Prep = "Récolte la sève sur les champignons bleus, puis plante tes graines sur les parcelles autour du cœur.",
	Objective_Night = "Les créatures attaquent le cœur ! Frappe-les et replante si besoin.",
	Objective_Victory = "La serre a tenu ! Dépense tes spores dans la Boutique.",
	Objective_Defeat = "Le cœur est tombé. Améliore tes plantes et réessaie !",

	-- HUD
	Hud_Wave = "Vague %d / %d",
	Hud_WavesPlanned = "%d vagues cette nuit",
	Hud_Level = "Niveau %d",
	Hud_Heart = "Cœur : %d / %d",
	Hud_Spores = "Spores : %d",
	Hud_Sap = "Sève : %d",
	Hud_Enemies = "Créatures : %d",
	Hud_SeedCost = "%d sève",
	Hud_NoSave = "Progression non sauvegardée",

	Button_Shop = "Boutique",
	Button_Help = "Aide",
	Button_Ready = "Je suis prêt",
	Button_ReadyDone = "Prêt ✓",
	Button_Strike = "Frapper",
	Button_Rescue = "Secours (%d)",
	Button_Close = "Fermer",
	Button_Start = "C'est parti !",

	-- Tutoriel
	Tutorial_Title = "Bienvenue dans La Serre assiégée",
	Tutorial_Body = "1. Le jour, récolte la <b>sève</b> sur les champignons bleus.\n"
		.. "2. Choisis une graine en bas de l'écran, puis plante-la sur une <b>parcelle</b> marron.\n"
		.. "3. La nuit, les créatures foncent vers le <b>cœur</b> vert : tes plantes le défendent, et tu peux <b>Frapper</b>.\n"
		.. "   Attention : les grosses créatures t'attaquent aussi. Sors des cercles rouges !\n"
		.. "4. Gagne des <b>spores</b> à chaque vague et achète des améliorations dans la <b>Boutique</b>.\n\n"
		.. "Solo ou à plusieurs : la serre s'adapte au nombre de jardiniers.",

	-- Panneau du lobby (dans le monde)
	Sign_Title = "La Serre assiégée",
	Sign_Body = "Défends le cœur de la serre !\nJour : récolte la sève et plante.\nNuit : repousse les créatures.\nSuis le chemin vers la serre.",
	Sign_Arch = "↑  Vers la serre  ↑",

	-- Prompts de proximité
	Prompt_Plant = "Planter",
	Prompt_Plot = "Parcelle",
	Prompt_Harvest = "Récolter",
	Prompt_Node = "Champignon à sève",

	-- Plantes
	Plant_Thorn_Name = "Fleur épineuse",
	Plant_Thorn_Desc = "Lance des épines sur les créatures proches.",
	Plant_Lantern_Name = "Fleur-lanterne",
	Plant_Lantern_Desc = "Soigne lentement le cœur pendant la nuit.",
	Plant_Vine_Name = "Liane entraveuse",
	Plant_Vine_Desc = "Ralentit fortement les créatures autour d'elle.",

	-- Créatures
	Enemy_Crawler = "Rampeur",
	Enemy_Moth = "Phalène",
	Enemy_Beetle = "Scarabée",

	-- Améliorations
	Upgrade_SharpThorns_Name = "Épines aiguisées",
	Upgrade_SharpThorns_Desc = "+10 % de dégâts pour tes fleurs épineuses (par niveau).",
	Upgrade_RichHarvest_Name = "Récolte abondante",
	Upgrade_RichHarvest_Desc = "+1 sève à chaque récolte (par niveau).",
	Upgrade_SeedReserve_Name = "Réserve de graines",
	Upgrade_SeedReserve_Desc = "+2 sève au début de chaque manche (par niveau).",
	Upgrade_BrightLantern_Name = "Lanternes vives",
	Upgrade_BrightLantern_Desc = "+25 % de soin pour tes fleurs-lanternes (par niveau).",
	Upgrade_SeedPouch_Name = "Sacoche de graines",
	Upgrade_SeedPouch_Desc = "+1 emplacement de graine dans ta sacoche.",
	Upgrade_GoldenPetals_Name = "Pétales dorés",
	Upgrade_GoldenPetals_Desc = "Décoration : tes plantes scintillent. Aucun effet sur le jeu.",

	-- Boutique
	Shop_Title = "Boutique",
	Shop_SectionSeeds = "Graines",
	Shop_SectionUpgrades = "Améliorations",
	Shop_SectionRescue = "Secours",
	Shop_SectionRobux = "Soutenir le jeu (Robux)",
	Shop_Pouch = "Sacoche : %d / %d emplacements",
	Shop_InBag = "Dans la sacoche ✓",
	Shop_AddToBag = "Mettre dans la sacoche",
	Shop_Unlock = "Débloquer (%d spores)",
	Shop_Buy = "Acheter (%d spores)",
	Shop_Max = "Maximum",
	Shop_Level = "Niv. %d / %d",
	Shop_RescueDesc = "Soigne %d %% du cœur. Une fois par manche pour toute la serre, la nuit. Tu en as %d.",
	Shop_RobuxBuy = "Acheter",
	Shop_Owned = "Possédé",
	Shop_PlantStats_Attack = "%d dégâts, portée %d",
	Shop_PlantStats_Heal = "%d PV/s pour le cœur",
	Shop_PlantStats_Slow = "Ralentit de %d %%, portée %d",

	-- Résultats
	Result_Victory = "Victoire ! La serre a tenu.",
	Result_Defeat = "Défaite : le cœur est tombé.",
	Result_Waves = "Vagues terminées : %d  (+%d spores)",
	Result_VictoryBonus = "Bonus de victoire : +%d spores",
	Result_Participation = "Participation : +%d spores",
	Result_NoParticipation = "Aucune action cette manche : pas de spores.",
	Result_Total = "Total : +%d spores",

	-- Produits Robux (inactifs par défaut)
	Product_ExtraSlot_Name = "Sacoche élargie",
	Product_ExtraSlot_Desc = "+1 emplacement de graine (aussi disponible en spores).",
	Product_HarvestBonus_Name = "Main verte",
	Product_HarvestBonus_Desc = "+10 % de sève par récolte.",
	Product_Petals_Name = "Pétales dorés",
	Product_Petals_Desc = "Décoration : tes plantes scintillent.",
	Product_Rescue_Name = "Secours",
	Product_Rescue_Desc = "+1 charge de secours (aussi disponible en spores).",

	-- Notifications
	Notify_NotEnoughSap = "Pas assez de sève (%d nécessaires). Récolte les champignons bleus !",
	Notify_NotEnoughSpores = "Pas assez de spores.",
	Notify_PlotTaken = "Cette parcelle est déjà occupée.",
	Notify_TooFar = "Tu es trop loin.",
	Notify_WrongPhasePlant = "On plante pendant le jour ou la nuit, pas maintenant.",
	Notify_WrongPhaseHarvest = "La récolte reprend au lever du jour.",
	Notify_NoSeedSelected = "Choisis d'abord une graine en bas de l'écran.",
	Notify_Planted = "%s plantée !",
	Notify_Harvested = "+%d sève",
	Notify_NodeEmpty = "Ce champignon repousse...",
	Notify_DayStart = "Le jour se lève : récolte et plante !",
	Notify_NightStart = "La nuit tombe... les créatures arrivent !",
	Notify_WaveStart = "Vague %d / %d !",
	Notify_WaveCleared = "Vague %d repoussée !",
	Notify_AllReady = "Tout le monde est prêt !",
	Notify_RescueUsed = "%s a utilisé un secours : le cœur est soigné !",
	Notify_RescueAlreadyUsed = "Le secours a déjà été utilisé cette manche.",
	Notify_RescueNotNow = "Le secours s'utilise pendant la nuit.",
	Notify_NoRescue = "Tu n'as pas de secours.",
	Notify_RescueMax = "Tu as déjà le maximum de secours achetables en spores.",
	Notify_Bought = "Achat effectué : %s",
	Notify_Unlocked = "Nouvelle graine : %s",
	Notify_MaxLevel = "Déjà au niveau maximum.",
	Notify_LoadoutFull = "Ta sacoche est pleine : retire d'abord une graine.",
	Notify_LoadoutLocked = "Impossible de changer de graines pendant la nuit.",
	Notify_LoadoutMin = "Garde au moins une graine dans ta sacoche.",
	Notify_SaveUnavailable = "Sauvegarde indisponible ici : ta progression ne sera pas conservée.",
	Notify_DataLoadFailed = "Impossible de charger ta progression. Tu joues sans sauvegarde pour cette session.",
	Notify_NoTarget = "Aucune créature à portée.",
	Notify_PurchaseThanks = "Merci pour ton soutien !",
	Notify_ProductDisabled = "Cet achat n'est pas disponible.",
	Notify_LevelUp = "La serre passe au niveau %d.",
	Notify_LevelDown = "Niveau réduit à %d.",
	Notify_HeartFallen = "Le cœur de la serre est tombé !",
	Notify_Dawn = "L'aube arrive : la serre a tenu !",

	-- Ajouts : nouvelles plantes, créatures, vie du joueur, réanimation, Robux
	Plant_Toxic_Name = "Vesse toxique",
	Plant_Toxic_Desc = "Libère un gaz qui ronge les créatures dans sa zone.",
	Plant_Dew_Name = "Fleur de rosée",
	Plant_Dew_Desc = "Plante rare : soigne les jardiniers qui restent dans sa zone.",
	Rarity_Common = "Commune",
	Rarity_Uncommon = "Peu commune",
	Shop_PlantStats_Poison = "%d dégâts/s en zone, portée %d",
	Shop_PlantStats_HealPlayers = "Soigne %d PV/s aux joueurs, portée %d",

	Enemy_Swarmling = "Grouillant",
	Enemy_Spitter = "Cracheur",
	Enemy_Brute = "Golem de ronces",
	Enemy_Queen = "Reine des ronces",

	Modifier_Mist = "Nuit de brume : créatures plus rapides",
	Modifier_FullMoon = "Pleine lune : créatures plus résistantes",
	Modifier_Swarm = "Nuée : créatures plus nombreuses",
	Modifier_Calm = "Nuit calme : moins de créatures",

	Hud_Health = "Vie : %d / %d",
	Upgrade_ToughBark_Name = "Écorce protectrice",
	Upgrade_ToughBark_Desc = "+20 PV maximum pour ton jardinier (par niveau).",

	Product_SporesSmall_Name = "Sachet de spores (100)",
	Product_SporesMedium_Name = "Bourse de spores (320)",
	Product_SporesLarge_Name = "Grand sac de spores (900)",
	Product_Spores_Desc = "Ajouté tout de suite à ta réserve. Contenu fixe, aucun hasard.",
	Product_Revive_Name = "Réanimer la serre",
	Product_Revive_Desc = "Relève le cœur et continue la nuit.",
	Shop_RobuxPrice = "R$ %d",

	Revive_Title = "Le cœur est tombé !",
	Revive_Body = "Relève la serre pour continuer la nuit sans perdre ta progression.",
	Revive_Timer = "Temps restant : %d s",
	Revive_Spores = "Réanimer (%d spores)",
	Revive_Robux = "Réanimer en Robux",
	Revive_RobuxPrice = "Réanimer (R$ %d)",

	Notify_BossArrives = "%s arrive ! Restez groupés !",
	Notify_Modifier = "%s",
	Notify_HeartDown = "Le cœur est tombé ! Relevez la serre vite !",
	Notify_Revived = "%s a relevé la serre ! La nuit continue.",
	Notify_ReviveUnavailable = "La réanimation n'est pas disponible maintenant.",
	Notify_ReviveConverted = "La réanimation n'était plus possible : ton achat devient une charge de secours.",
	Notify_SporesBought = "+%d spores ! Merci pour ton soutien.",
	Notify_PlayerDown = "Tu es K.-O. ! Retour près de la serre dans quelques secondes.",
}

function Strings.get(key: string, ...): string
	local text = fr[key]
	if text == nil then
		return key
	end
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		return if ok then formatted else text
	end
	return text
end

function Strings.has(key: string): boolean
	return fr[key] ~= nil
end

return Strings
