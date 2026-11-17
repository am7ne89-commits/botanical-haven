# Modèles 3D de Botanical Haven

Dépose ici des fichiers `.glb` (recommandé) ou `.gltf`. Chaque fichier porte le nom d'un identifiant
ci-dessous ; il remplace automatiquement la forme dessinée par le code au prochain lancement.
Sans fichier, rien ne change. Réglages fins (échelle, décalage, rotation) : `models.json`.

Les animations du modèle nommées `idle` et `walk` (ou les contenant) sont jouées pour les personnages.

## furniture/
- `table.glb` · Table basse
- `shelf.glb` · Bibliothèque
- `rug.glb` · Tapis
- `armchair.glb` · Fauteuil
- `wall_shelf.glb` · Étagère murale
- `tv.glb` · Télévision sur meuble bas
- `desk.glb` · Bureau avec ordinateur
- `lamp.glb` · Lampe de chevet
- `aquarium.glb` · Aquarium
- `frame.glb` · Cadre mural
- `stone_lantern.glb` · Lanterne en pierre
- `koi_pond.glb` · Bassin à koïs
- `plant_ladder.glb` · Étagère en escalier
- `plant_stand.glb` · Grand présentoir
- `grow_light.glb` · Lampe horticole
- `humidifier.glb` · Brumisateur d'ambiance
- `job_board.glb` · Tableau de commandes

## props/
- `botanist_table.glb` · Table de botaniste
- `display_table.glb` · Table d'exposition
- `manager_desk.glb` · Bureau de direction
- `care_station.glb` · Atelier de rempotage
- `lounge.glb` · Coin salon d'attente
- `wizard_station.glb` · Comptoir du Sorcier Élite

## potions/
- `potion_luck.glb` · Potion de Chance
- `potion_growth.glb` · Élixir de Pousse Rapide
- `potion_calm.glb` · Potion d'Apaisement
- `potion_energy.glb` · Potion d'Énergie
- `potion_fluo.glb` · Élixir Fluorescent
- `potion_infusion.glb` · Infusion Apaisante
- `potion_spark.glb` · Potion d'Étincelle

## plants/
- `bush.glb` · Buisson
- `cactus.glb` · Cactus
- `mini_cactus.glb` · Mini cactus
- `fern.glb` · Fougère
- `pothos.glb` · Pothos rampant
- `ivy.glb` · Lierre suspendu
- `bamboo.glb` · Bambou en pot
- `hanging_plant.glb` · Plante suspendue murale
- `boston_fern.glb` · Fougère de Boston
- `monstera.glb` · Monstera
- `string_of_hearts.glb` · Chaîne de cœurs
- `orchid.glb` · Orchidée
- `macrame.glb` · Macramé tropical
- `palm.glb` · Grand palmier
- `bonsai.glb` · Bonsaï
- `crystal_mushroom.glb` · Champignons Cristallins
- `neon_flytrap.glb` · Dionée néon
- `moon_flower.glb` · Fleur de Lune dorée
- `volatile_herb.glb` · Herbes Volatiles

## creatures/
- `creature_cat.glb` · Moustache, le chat enchanté
- `creature_goblin.glb` · gobelins (farceur, miniature)
- `creature_dwarf.glb` · Borin, le nain forgeron
- `creature_dragon.glb` · Braise, le petit dragon malade
- `creature_wizard.glb` · sorciers, sorcières, mages, alchimistes
- `creature_mushroom.glb` · le champignon ambulant
- `creature_person.glb` · autres clients bizarres
- `customer_person.glb` · clients ordinaires
- `customer_vip.glb` · clients VIP
- `npc_elite_wizard.glb` · Maître Elzéar, le Sorcier Élite
- `npc_seller.glb` · Inès, la vendeuse
- `npc_manager.glb` · Bernard, le manager

## Modèles installés (pack KayKit, Kay Lousberg, licence CC0)

Source : https://github.com/KayKit-Game-Assets (Furniture Bits, Dungeon Remastered, Halloween Bits,
Character Pack Adventurers, Character Pack Skeletons). Licence : `LICENSE_KayKit_CC0.txt`.

- Meubles : table, rug, armchair, wall_shelf, lamp, frame, stone_lantern
- Accessoires : botanist_table, care_station, manager_desk
- Plantes : cactus, mini_cactus
- Personnages animés (Idle, Walking_A, Sit_Chair_Idle) : npc_elite_wizard et creature_wizard (Mage),
  npc_manager (Knight), npc_seller (Rogue capuche), customer_vip (Rogue), creature_dwarf (Barbarian),
  creature_person (Skeleton Minion)

Gardés en version dessinée par le code (meilleur rendu ou fonctions liées à leur forme) :
bibliothèque `shelf` (potions posées sur ses planches), `lounge`, `wizard_station`, `display_table`, potions.

## Modèles Quaternius (licence CC0), ajoutés ensuite

Pack Ultimate Monsters et Stylized Nature de Quaternius, fichiers pris sur poly.pizza. Licence : `LICENSE_Quaternius_CC0.txt`.

- Clients magiques animés : creature_cat (chat), creature_goblin (orc vert, sans sa massue),
  creature_dragon (dragon, vole sur place), creature_mushroom (champignon à yeux)
- Plantes magiques, posées dans leur pot d'origine : crystal_mushroom (champignons teintés cyan et lumineux),
  moon_flower (fleur dorée lumineuse)
- Restent dessinées par le code, faute de modèle libre : neon_flytrap (Dionée néon), volatile_herb (Herbes Volatiles)

## Bestiaire (Quaternius, CC0)

creature_dryad, creature_gargoyle, creature_wizard_blob, creature_fairy, creature_owl, creature_frog, creature_fox :
les familles de clients générées par `scripts/bestiary.gd` (8 familles × 8 variantes, recolorées par variante).
