# La Serre assiégée — MVP Roblox

Jeu coopératif (solo ou à plusieurs) de culture et de défense. Manche d'environ 6 minutes :

1. **Pause** (15 s) : choix des graines (sacoche) et achats dans la Boutique.
2. **Jour** (3 min, ou 3 s si tout le monde clique « Je suis prêt ») : récolter la sève sur les champignons bleus, planter sur les parcelles marron.
3. **Nuit** (4 vagues au niveau 1, +1 par niveau jusqu'à 12 ; 330 s max) : les créatures sortent des failles violettes et attaquent le cœur, et les plus fortes attaquent aussi les joueurs. Les plantes défendent, les joueurs peuvent **Frapper**. Si le cœur tombe, une fenêtre de **réanimation** de 15 s s'ouvre (spores ou Robux, une fois par nuit).
4. **Victoire / défaite** (10 s) : spores accordées par le serveur (vagues terminées + bonus de victoire + participation).
5. On recommence. Le niveau monte après une victoire et baisse après une défaite.

## Structure (compatible Rojo)

```
default.project.json         Correspondance Rojo
src/shared/   -> ReplicatedStorage.Shared
  Config.luau                TOUT l'équilibrage : durées, plantes, ennemis, vagues, prix, récompenses, produits Robux
  Strings.luau               Tous les textes (français), regroupés pour la traduction
src/server/   -> ServerScriptService.Server
  Main.server.luau           Point d'entrée
  Net.luau                   RemoteEvents + limitation de fréquence + vérification de distance
  RoundState.luau            État public de la manche (attributs répliqués) + vie du cœur
  World.luau                 Éléments de jeu de la carte : cœur, parcelles, champignons, failles, panneau
  Decor.luau                 Esthétique : terrain, serre en verre, jardin, paysage, éclairage jour/nuit
  Build.luau                 Petites fonctions de construction de pièces
  RoundManager.luau          Boucle des phases, vagues, récompenses
  EnemyManager.luau          Créatures : déplacement (BulkMoveTo à 20 Hz), attaques spéciales, frappe du joueur
  EnemyModels.luau           Apparence des 7 créatures (modèles de pièces soudées)
  PlantManager.luau          Parcelles, plantation validée, effets des plantes
  ResourceManager.luau       Champignons à sève
  Progression.luau           Sauvegarde DataStore + statistiques dérivées des améliorations
  Shop.luau                  Achats en spores, sacoche
  Monetization.luau          Achats Robux : packs de spores, secours, réanimation, passes
src/client/   -> StarterPlayer.StarterPlayerScripts.Client
  Main.client.luau           Branche l'interface au serveur, raccourcis clavier
  Hud.luau / ShopPanel.luau / UiKit.luau   Interface (dont vie du joueur et fenêtre de réanimation)
  Prices.luau                Prix Robux réels lus auprès de Roblox pour l'affichage
tools/InstallFromLocalServer.luau          Installation sans Rojo (voir plus bas)
```

## Ouvrir et jouer dans Studio

**Avec Rojo** (recommandé) : installer Rojo 7.4+ et son plugin Studio, puis à la racine du projet :

```bash
rojo serve
```

Dans Studio, plugin Rojo > Connect, puis **Play**. Ou bien `rojo build -o SerreAssiegee.rbxl` puis ouvrir le fichier.

**Sans Rojo** : lancer un petit serveur local avec la commande ci-dessous, puis coller le contenu de `tools/InstallFromLocalServer.luau` dans la barre de commande de Studio (View > Command Bar).

```bash
ruby -run -e httpd src -p 8765 -b 127.0.0.1
```

Le décor est généré au lancement s'il n'existe pas de dossier `Workspace.SerreAssiegee`. La disposition (taille de l'arène, anneaux de parcelles, failles, taille du terrain) se règle dans `Config.Map`. Pour un meilleur rendu, régler à la main *Lighting > Technology* sur **Future** dans Studio (ce réglage n'est pas modifiable par script). Contrôles : graines en bas de l'écran (ou touches 1 à 5), `E` pour planter et récolter (ou appui sur l'icône en tactile), `F` ou bouton **Frapper**, `B` pour la Boutique.

## Sauvegarde

- DataStore `SerreAssiegee_Joueurs_v1`, clé `player_<UserId>` (le UserId est associé à la donnée pour les demandes RGPD).
- Dans Studio, il faut **publier la place** et activer *Game Settings > Security > Enable Studio Access to API Services*. Sinon le jeu tourne quand même et affiche « Progression non sauvegardée ».
- Si le chargement échoue, le joueur joue sans sauvegarde pendant la session : on n'écrase jamais ses données avec des valeurs par défaut.
- Sauvegarde au départ, à la fermeture du serveur, après chaque manche et toutes les 3 min, uniquement si quelque chose a changé.
- Limite du MVP : pas de verrou de session entre serveurs.

## Achats Robux

Tous les produits sont dans `Config.Products`, avec `Id = 0` et `Enabled = false` tant que vous ne les avez pas créés : aucun identifiant n'est inventé. La section Robux de la Boutique et le bouton Robux de la réanimation n'apparaissent que pour un produit réellement actif, avec son vrai prix lu auprès de Roblox.

| Clé | Type | Effet | Équivalent gratuit |
|---|---|---|---|
| `ExtraSlotPass` | Game Pass | +1 emplacement de graine | Amélioration « Sacoche de graines » (60 spores) |
| `HarvestBonusPass` | Game Pass | +10 % de sève (plafond dur `Config.Limits.MaxPaidHarvestBonus`) | « Récolte abondante » (plus fort) |
| `PetalsPass` | Game Pass | Cosmétique : plantes scintillantes | « Pétales dorés » (120 spores) |
| `RescueProduct` | Developer Product | +1 charge de secours | Secours à 45 spores |
| `SporePackSmall` / `Medium` / `Large` | Developer Product | +100 / +320 / +900 spores (contenu fixe) | Les spores se gagnent en jouant |
| `ReviveProduct` | Developer Product | Relève le cœur à 50 %, élimine les créatures proches, la nuit continue (pas de défaite ni de perte de niveau) | Réanimation à 120 spores |

Le secours s'utilise **une seule fois par manche pour toute la serre** (soigne 35 % du cœur). La réanimation est limitée à **une par nuit** ; si le paiement Robux arrive après la fermeture de la fenêtre, il est converti en charge de secours (le joueur ne perd jamais ce qu'il a payé).

Pour activer un produit :

1. Publier l'expérience.
2. Dans Creator Dashboard, ouvrir l'expérience, puis *Monetization > Passes* (ou *Developer Products*), et créer l'article.
3. Copier son ID dans `Config.Products.<Clé>.Id` et mettre `Enabled = true`.

Les octrois sont uniquement côté serveur (`ProcessReceipt` avec reçus mémorisés et sauvegarde avant validation, `PromptGamePassPurchaseFinished` serveur et `UserOwnsGamePassAsync`).

## Choix faits pour le MVP

- Carte : vallée de 1 200 × 1 200 studs entourée de montagnes, serre-dôme de 200 studs de diamètre (28 parcelles, 10 champignons, 5 failles), lobby pavé relié par un chemin éclairé. Environ 2 300 pièces ancrées, générées en ~1 s au lancement, avec une graine aléatoire fixe (carte identique à chaque fois).
- Le décor ajoute du terrain et rend invisibles la plaque de base et le point d'apparition du modèle Studio (ils restent actifs) : cela ne concerne que la partie en cours, rien n'est enregistré dans la place.
- Ressource de manche : **sève** (remise à zéro à chaque manche). Monnaie permanente : **spores**.
- Plantes : fleur épineuse et fleur-lanterne dès le départ ; liane entraveuse (30 spores), vesse toxique (45 spores, gaz qui blesse les créatures dans sa zone), fleur de rosée **peu commune** (80 spores, soigne les joueurs dans sa zone).
- Sacoche de 3 graines au départ (5 au maximum), ce qui oblige à choisir ses graines.
- Créatures : rampeur, grouillant, phalène (volante), cracheur (à distance), scarabée (charge les joueurs), golem de ronces (frappe au sol annoncée par un cercle rouge), reine des ronces (boss : frappe au sol, crachats, invoque des grouillants). Elles avancent en ligne droite vers une place autour du cœur. Pas de PvP.
- Joueur : 100 PV (+20 par niveau d'« Écorce protectrice »), barre de vie dans le HUD, réapparition après 5 s près de la serre.
- Modificateurs de nuit à partir du niveau 2 (brume, pleine lune, nuée, nuit calme), annoncés dès la pause.
- Outil de test réservé à Studio : `ServerStorage.SerreDebug:Invoke("spawn", "Queen", 1)`, `("clear")`, `("heart", 1)`, `("spores", 100)`. Il n'existe pas en jeu publié.
- Anti-AFK : un joueur sans aucune action dans la manche ne reçoit pas de spores.
- Raccourcis clavier via `UserInputService` ; tout est aussi faisable avec les boutons à l'écran et les ProximityPrompts.
