class_name Orders
## Custom requests visitors can make, and how to check them against the room
## you're in. Each order has a sentence, a list of checks and a reward.

const NIGHT := 2
const RAIN := 1

## The requests visitors can make, from data/orders.json. Each has a "text",
## a list of "checks" (types below in progress()), "money" and "reputation".
static func templates() -> Array:
	return GameData.orders()


## A request: half of the time one that suits the season (an order's
## optional "seasons": [0..3]), otherwise any year-round one.
static func random_order() -> Dictionary:
	var season := -1
	var calendar := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("calendar")
	if calendar:
		season = calendar.season()
	var seasonal := []
	var all_year := []
	for order in templates():
		if order.has("seasons"):
			if season in order.seasons:
				seasonal.append(order)
		else:
			all_year.append(order)
	var pool := seasonal if not seasonal.is_empty() and randf() < 0.5 else all_year
	return pool[randi() % pool.size()].duplicate(true)


## One line per check: {"label": "...", "done": bool}.
static func progress(order: Dictionary, tree: SceneTree, weather: Node, style: Node) -> Array:
	var counts := {}
	var rarities := {}
	var plants := 0
	var ceiling := 0
	var tints := {}
	var stages := [0, 0, 0, 0]
	var healthy := {}
	var happy := 0
	var care := tree.get_first_node_in_group("plant_manager")
	for node in tree.get_nodes_in_group("draggable"):
		var item := Catalog.by_scene(node.scene_file_path)
		if item.is_empty():
			continue
		counts[item.id] = int(counts.get(item.id, 0)) + 1
		if item.category == "plant":
			plants += 1
			rarities[item.rarity] = int(rarities.get(item.rarity, 0)) + 1
			var stats := RoomState.plant(node)
			stages[clampi(int(stats.stage), 0, 3)] += 1
			if care and care.happiness(node) >= 0.7:
				happy += 1
			for threshold in [0.6, 0.7, 0.8, 0.9]:
				if float(stats.health) >= threshold:
					healthy[threshold] = int(healthy.get(threshold, 0)) + 1
		if node.is_in_group("ceiling_hung") and item.category == "plant":
			ceiling += 1
		if node.has_meta("tint"):
			var t := int(node.get_meta("tint"))
			tints[t] = int(tints.get(t, 0)) + 1
	var lines := []
	for check in order.get("checks", []):
		match check.type:
			"weather":
				lines.append({"label": TranslationServer.translate("Ambiance %s") % weather.MODE_NAMES[check.mode], "done": weather.mode == check.mode})
			"count":
				var item := Catalog.get_item(check.id)
				var have := int(counts.get(check.id, 0))
				lines.append({"label": "%s : %d / %d" % [item.get("name", check.id), mini(have, check.n), check.n], "done": have >= check.n})
			"ceiling":
				lines.append({"label": TranslationServer.translate("Plantes suspendues au plafond : %d / %d") % [mini(ceiling, check.n), check.n], "done": ceiling >= check.n})
			"plants":
				lines.append({"label": TranslationServer.translate("Plantes dans la pièce : %d / %d") % [mini(plants, check.n), check.n], "done": plants >= check.n})
			"rarity":
				var have := int(rarities.get(check.rarity, 0))
				lines.append({"label": TranslationServer.translate("Plantes « %s » : %d / %d") % [check.rarity, mini(have, check.n), check.n], "done": have >= check.n})
			"floor":
				lines.append({"label": TranslationServer.translate("Sol : %s") % style.floor_names[check.style], "done": style.floor_index == check.style})
			"garland":
				lines.append({"label": "Guirlande allumée", "done": weather.garland_on})
			"tint":
				var have := int(tints.get(check.index, 0))
				lines.append({"label": TranslationServer.translate("Pots %s : %d / %d") % [Tint.NAMES[check.index].to_lower(), mini(have, check.n), check.n], "done": have >= check.n})
			"stage":
				var have := 0
				for s in range(int(check.stage), 4):
					have += stages[s]
				lines.append({"label": TranslationServer.translate("Plantes au stade « %s » : %d / %d") % [RoomState.STAGE_NAMES[check.stage], mini(have, check.n), check.n], "done": have >= check.n})
			"happy":
				lines.append({"label": TranslationServer.translate("Plantes heureuses : %d / %d") % [mini(happy, check.n), check.n], "done": happy >= check.n})
			"healthy":
				var have := int(healthy.get(check.health, 0))
				lines.append({"label": TranslationServer.translate("Plantes en santé ≥ %d %% : %d / %d") % [roundi(check.health * 100.0), mini(have, check.n), check.n], "done": have >= check.n})
	# Partial credit: "2 / 3" counts for 67 %, yes/no requests for 0 or 100 %.
	for line in lines:
		if not line.has("ratio"):
			line["ratio"] = 1.0 if line.done else 0.0
		var parts: PackedStringArray = String(line.label).rsplit(": ", true, 1)
		if parts.size() == 2 and parts[1].contains(" / "):
			var numbers := parts[1].split(" / ")
			var target := float(numbers[1])
			if target > 0.0:
				line.ratio = clampf(float(numbers[0]) / target, 0.0, 1.0)
	return lines


static func is_complete(order: Dictionary, tree: SceneTree, weather: Node, style: Node) -> bool:
	for line in progress(order, tree, weather, style):
		if not line.done:
			return false
	return true
