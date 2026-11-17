class_name OrderManager
## Writes client contracts, validates a client's order against the room
## you're in, and settles it.
##
## Each request in an order gives partial credit (2 of 3 hanging plants =
## 67 %); the order's accuracy is the average. Payout, reputation and the
## client's review all follow that accuracy:
##   100 %     full price, full reputation, 5 stars
##   80-99 %   most of the price, half the reputation
##   50-79 %   part of the price, no reputation change
##   < 50 %    a small tip, reputation -1
## Delivering late (after the client's patience runs out) costs one more
## reputation point and a star.

const PATIENCE_SECONDS := 420.0


## {"accuracy": 0..1, "lines": [{"label", "done", "ratio"}...]}
static func evaluate(order: Dictionary, tree: SceneTree, weather: Node, style: Node) -> Dictionary:
	var lines: Array = Orders.progress(order, tree, weather, style)
	var total := 0.0
	for line in lines:
		total += float(line.get("ratio", 1.0 if line.done else 0.0))
	return {"accuracy": total / maxf(lines.size(), 1.0), "lines": lines}


## What the client pays and says. late: their patience ran out.
static func settle(order: Dictionary, accuracy: float, late := false) -> Dictionary:
	var base_money := float(order.get("money", 100))
	var base_reputation := int(order.get("reputation", 2))
	var money := 0
	var reputation := 0
	if accuracy >= 0.999:
		money = roundi(base_money)
		reputation = base_reputation
	elif accuracy >= 0.8:
		money = roundi(base_money * (0.6 + 0.4 * accuracy))
		reputation = ceili(base_reputation * 0.5)
	elif accuracy >= 0.5:
		money = roundi(base_money * 0.5 * accuracy)
		reputation = 0
	else:
		money = roundi(base_money * 0.1)
		reputation = -1
	# Five stars only for a perfect order.
	var stars := 5 if accuracy >= 0.999 else clampi(1 + roundi(accuracy * 4.0), 1, 4)
	if late:
		reputation -= 1
		stars = maxi(1, stars - 1)
	var texts := {
		5: "Exactement ce que je voulais. Je reviendrai, promis !",
		4: "Presque parfait, j'adore le résultat.",
		3: "Pas mal, mais il manquait quelques détails.",
		2: "Je m'attendais à mieux, c'est un peu loin de ma demande.",
		1: "Ce n'est vraiment pas ce que j'avais demandé…",
	}
	var text: String = texts[stars]
	if late:
		text += " Et j'ai beaucoup attendu."
	return {"money": money, "reputation": reputation, "stars": stars, "text": text, "accuracy": accuracy}


static func percent(accuracy: float) -> String:
	return "%d %%" % roundi(accuracy * 100.0)


# ---------------------------------------------------------------- contracts --
## A contract is what a client signs at the office desk:
##   id, person, room (zone id), style (aesthetic), text, checks,
##   budget (materials advance paid on signing), money (fee on delivery),
##   reputation, days (to deliver), vip, negotiated,
##   and once signed: signed_day, due_day.
const MAX_CONTRACTS := 3
## Chance a client accepts a counter-offer, before reputation and VIP status.
const NEGOTIATION_CHANCE := 0.6


## A new request from this person for one of the client rooms.
static func make_contract(person: Dictionary, rooms: Array, vip := false) -> Dictionary:
	var order := Orders.random_order()
	var styles: Array = GameData.load_file("orders.json").get("styles", ["bohème"])
	var room: String = rooms[randi() % rooms.size()] if not rooms.is_empty() else "loft"
	var checks: Array = order.checks.duplicate(true)
	var money := roundi(float(order.money) * 1.6 / 10.0) * 10
	var reputation := int(order.reputation)
	if vip:
		# Higher stakes: happy plants on top, double fee.
		checks.append({"type": "happy", "n": 5})
		money *= 2
		reputation += 2
	return {
		"id": "%d_%d" % [Time.get_ticks_msec(), randi() % 1000],
		"person": person, "room": room, "style": styles[randi() % styles.size()],
		"text": order.text, "checks": checks,
		"budget": (randi_range(8, 20) * 10) * (2 if vip else 1),
		"money": money, "reputation": reputation,
		"days": clampi(checks.size(), 1, 3), "vip": vip, "negotiated": false,
	}


## The contract's requirements as an order for evaluate() / settle().
static func as_order(contract: Dictionary) -> Dictionary:
	return {"checks": contract.checks, "money": contract.money, "reputation": contract.reputation}


## A counter-offer: "fee" asks 25 % more, "time" one more day, "price"
## `amount` dollars more on the fee. Returns the
## contract updated if the client agrees, or {} if they refuse.
static func negotiate(contract: Dictionary, ask: String, reputation: int, amount := 0) -> Dictionary:
	var chance := NEGOTIATION_CHANCE + minf(reputation * 0.02, 0.25) - (0.2 if contract.get("vip", false) else 0.0)
	var countered := contract.duplicate(true)
	countered.negotiated = true
	if randf() > chance:
		return {}
	match ask:
		"fee":
			countered.money = roundi(float(contract.money) * 1.25 / 10.0) * 10
		"time":
			countered.days = int(contract.days) + 1
		"price":
			countered.money = int(contract.money) + amount
	return countered
