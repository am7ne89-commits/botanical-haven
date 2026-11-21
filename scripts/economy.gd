extends Node
## Wallet and inventory. Taking an item from the bar uses one from stock or
## buys it; putting something back in the menu returns it to stock (or refunds
## it if it was bought for a drag that got cancelled). Room extensions cost
## money too.

signal money_changed(amount: int, delta: int)
signal stock_changed
signal purchase_refused(reason: String)
signal mode_changed(sandbox: bool)
signal reputation_changed(amount: int)
## The shop reached a new star rating: new items are unlocked.
signal stars_increased(stars: int)
signal fertilizer_changed(doses: int)

const START_MONEY := 500
## Reputation points needed for 1, 2, 3, 4 and 5 stars.
const STAR_THRESHOLDS := [0, 4, 10, 20, 35]

@export var controller: Node3D

var money := START_MONEY
## Item id -> how many the player owns but hasn't placed.
var stock := {}
## Sandbox: every item, extension and zone is free; nothing is ever refused.
var sandbox := false
## Earned by fulfilling visitors' orders.
var reputation := 0
## The best star rating ever reached: unlocks stay unlocked.
var best_stars := 1
## Doses of fertilizer (bought online, used with the Engrais tool).
var fertilizer := 0
## Hybrids in the inventory, each with its own recipe (stock["hybrid"] counts them).
var hybrid_queue: Array = []
## Special town orders delivered (TownBoard): they unlock exclusive furniture.
var town_orders_done := 0
## Prestige (Prestige): stars from the critics, their reviews, the last visit day.
var prestige := 0
var reviews: Array = []
var critic_day := 0


func _ready() -> void:
	add_to_group("economy")
	sandbox = GameSettings.game_mode() == "sandbox"
	if controller:
		controller.objects_stored.connect(_on_objects_stored)
		controller.object_dropped.connect(_on_dropped)


func stock_of(id: String) -> int:
	return int(stock.get(id, 0))


func can_afford(price: int) -> bool:
	return sandbox or money >= price


func add_reputation(amount: int) -> void:
	reputation = maxi(0, reputation + amount)
	reputation_changed.emit(reputation)
	if stars() > best_stars:
		best_stars = stars()
		stars_increased.emit(best_stars)


## The shop's rating, 1 to 5 stars, from its reputation points.
func stars() -> int:
	var count := 1
	for i in STAR_THRESHOLDS.size():
		if reputation >= STAR_THRESHOLDS[i]:
			count = i + 1
	return count


## Points still needed for the next star (0 at 5 stars).
func points_to_next_star() -> int:
	var current := stars()
	return 0 if current >= 5 else STAR_THRESHOLDS[current] - reputation


## Exclusive items ("min_stars" in data/items.json) wait for the rating;
## the town's own exclusives ("town_unlock") wait for that many special
## orders delivered (TownBoard).
func is_locked(item: Dictionary) -> bool:
	return not sandbox and (required_stars(item) > best_stars or int(item.get("town_unlock", 0)) > town_orders_done)


## The shop opens up with the reputation: on day one only the simple
## things (cheap plants, small decorations, basic potions), then each star
## brings the next range. An item's own "min_stars" can ask for more.
## Price bands by kind: [1★ up to, 2★ up to, 3★ up to], 4★ above.
const STAR_BANDS := {"plant": [45, 120, 180], "decor": [45, 90, 160], "potion": [70, 100, 140], "structure": [120, 200, 300]}


func required_stars(item: Dictionary) -> int:
	var own := int(item.get("min_stars", 1))
	var price := int(item.get("price", 0))
	if price <= 0:
		return own
	var bands: Array = STAR_BANDS.get(str(item.get("category", "decor")), STAR_BANDS.decor)
	var tier := 4
	for i in bands.size():
		if price <= int(bands[i]):
			tier = i + 1
			break
	return maxi(own, tier)


## Town exclusives unlocked so far (ids).
func town_unlocked_items() -> Array:
	var ids := []
	for item in Catalog.items():
		if int(item.get("town_unlock", 0)) > 0 and int(item.get("town_unlock", 0)) <= town_orders_done:
			ids.append(item.id)
	return ids


## The next town exclusive to unlock ({} when all are).
func next_town_unlock() -> Dictionary:
	var best := {}
	for item in Catalog.items():
		var need := int(item.get("town_unlock", 0))
		if need > town_orders_done and (best.is_empty() or need < int(best.town_unlock)):
			best = item
	return best


## Ids of the exclusive items unlocked so far.
func unlocked_items() -> Array:
	var ids := []
	for item in Catalog.items():
		if int(item.get("min_stars", 1)) > 1 and not is_locked(item):
			ids.append(item.id)
	return ids


## A new hybrid goes into the inventory with its recipe.
func add_hybrid(info: Dictionary) -> void:
	hybrid_queue.append(info.duplicate())
	# Its recipe goes into the Codex du Botaniste (field guide).
	var codex := get_tree().get_first_node_in_group("encyclopedia")
	if codex and codex.has_method("record_hybrid"):
		codex.record_hybrid(info)
	stock["hybrid"] = stock_of("hybrid") + 1
	stock_changed.emit()


## The recipe of the next hybrid taken out of the inventory.
func take_hybrid() -> Dictionary:
	return hybrid_queue.pop_front() if not hybrid_queue.is_empty() else {}


func add_fertilizer(doses: int) -> void:
	if doses == 0:
		return
	fertilizer = maxi(0, fertilizer + doses)
	fertilizer_changed.emit(fertilizer)


## Uses one dose; false if there is none (always free in sandbox).
func use_fertilizer() -> bool:
	if sandbox:
		return true
	if fertilizer <= 0:
		purchase_refused.emit("Plus d'engrais : commande-en sur la tablette du bureau")
		return false
	add_fertilizer(-1)
	return true


func set_sandbox(on: bool) -> void:
	sandbox = on
	GameSettings.set_value("game_mode", "sandbox" if on else "story")
	mode_changed.emit(on)
	stock_changed.emit()


func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money, amount)


func spend(amount: int, reason := "") -> bool:
	if sandbox:
		return true
	if money < amount:
		purchase_refused.emit(reason if reason else "Pas assez d'argent")
		return false
	money -= amount
	money_changed.emit(money, -amount)
	return true


## Buys one item into stock (from the Market).
func buy(id: String) -> bool:
	var item := Catalog.get_item(id)
	if item.is_empty() or _refuse_locked(item) or not spend(item.price, tr("Pas assez d'argent pour %s") % item.name):
		return false
	stock[id] = stock_of(id) + 1
	stock_changed.emit()
	return true


## Takes one item to place in the room: from stock if possible, otherwise
## buys it. Returns "" if refused, "stock" or "bought" otherwise.
func take(id: String) -> String:
	if sandbox:
		return "free"
	if stock_of(id) > 0:
		stock[id] = stock_of(id) - 1
		stock_changed.emit()
		return "stock"
	var item := Catalog.get_item(id)
	if item.is_empty():
		return "stock"
	if _refuse_locked(item):
		return ""
	if not spend(item.price, tr("Pas assez d'argent pour %s (%d $)") % [item.name, item.price]):
		return ""
	return "bought"


func _refuse_locked(item: Dictionary) -> bool:
	if not is_locked(item):
		return false
	purchase_refused.emit(tr("%s : réservé aux jardineries %d★") % [item.name, required_stars(item)])
	return true


## Once placed, a freshly bought item is simply owned.
func _on_dropped(object: Node) -> void:
	if object.has_meta("fresh_purchase"):
		object.remove_meta("fresh_purchase")


func _on_objects_stored(nodes: Array) -> void:
	for node in nodes:
		var item := Catalog.by_scene(node.scene_file_path)
		if item.is_empty():
			continue
		if sandbox:
			# Free in sandbox: putting it away doesn't fill the inventory.
			continue
		if node.has_meta("fresh_purchase"):
			# Bought for this drag and dropped back on the menu: refund.
			add_money(item.price)
		elif item.id == "hybrid" and node.has_method("get_state"):
			add_hybrid(node.get_state())
			continue
		else:
			stock[item.id] = stock_of(item.id) + 1
	stock_changed.emit()


func get_state() -> Dictionary:
	return {"money": money, "stock": stock.duplicate(), "mode": "sandbox" if sandbox else "story", "reputation": reputation,
		"stars": stars(), "best_stars": best_stars, "unlocked": unlocked_items(), "fertilizer": fertilizer,
		"hybrids": hybrid_queue.duplicate(true), "town_orders_done": town_orders_done,
		"prestige": prestige, "reviews": reviews.duplicate(true), "critic_day": critic_day}


func set_state(state: Dictionary) -> void:
	money = int(state.get("money", START_MONEY))
	# The mode picked in the main menu wins over the one in the save.
	sandbox = GameSettings.game_mode() == "sandbox"
	reputation = int(state.get("reputation", 0))
	best_stars = maxi(int(state.get("best_stars", 1)), stars())
	fertilizer = int(state.get("fertilizer", 0))
	town_orders_done = int(state.get("town_orders_done", 0))
	prestige = int(state.get("prestige", 0))
	reviews = Array(state.get("reviews", [])) if state.get("reviews", []) is Array else []
	critic_day = int(state.get("critic_day", 0))
	hybrid_queue = state.get("hybrids", []) if state.get("hybrids") is Array else []
	fertilizer_changed.emit(fertilizer)
	reputation_changed.emit(reputation)
	mode_changed.emit(sandbox)
	stock = {}
	var saved = state.get("stock", {})
	if saved is Dictionary:
		for id in saved:
			stock[str(id)] = int(saved[id])
	money_changed.emit(money, 0)
	stock_changed.emit()
