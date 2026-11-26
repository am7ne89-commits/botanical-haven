extends Node
## DayLedger (autoload, Phase 7): what the day brought in, for the evening
## field-journal ledger (EventManager.end_day). Counts:
##   walkin   walk-in shoppers' fast checkouts (CounterCustomers)
##   consult  consultations: creature patients, special requests, delivered
##            interior-design contracts (EventBus.contract_delivered)
##   truck    wholesale crates the truck delivered (DeliveryVan)
## Each entry keeps a count and a sum of money. Starts again every morning
## (EventBus.day_started); remembers the morning's reputation so the journal
## shows the day's progress. Saved with the game (RoomSave "day_ledger").

var day := 0
var counts := {"walkin": 0, "consult": 0, "truck": 0}
var money := {"walkin": 0, "consult": 0, "truck": 0}
var reputation_at_dawn := -1


func _ready() -> void:
	EventBus.day_started.connect(func(new_day, _event): _morning(int(new_day)))
	EventBus.contract_delivered.connect(func(_contract, outcome): note("consult", int(outcome.get("money", 0))))


func note(kind: String, amount: int) -> void:
	if not counts.has(kind):
		return
	counts[kind] = int(counts[kind]) + 1
	money[kind] = int(money[kind]) + amount


func _morning(new_day: int) -> void:
	if new_day == day:
		return
	day = new_day
	for kind in counts:
		counts[kind] = 0
		money[kind] = 0
	var economy := get_tree().get_first_node_in_group("economy")
	reputation_at_dawn = int(economy.reputation) if economy else -1


func get_state() -> Dictionary:
	return {"day": day, "counts": counts.duplicate(), "money": money.duplicate(), "reputation_at_dawn": reputation_at_dawn}


func set_state(state: Dictionary) -> void:
	day = int(state.get("day", 0))
	for kind in counts:
		counts[kind] = int(state.get("counts", {}).get(kind, 0))
		money[kind] = int(state.get("money", {}).get(kind, 0))
	reputation_at_dawn = int(state.get("reputation_at_dawn", -1))


## The ledger's lines, for the evening journal.
func lines(economy: Node) -> Array:
	var out := []
	out.append(tr("Ventes au comptoir (clients de passage) : %d · %d $") % [int(counts.walkin), int(money.walkin)])
	out.append(tr("Consultations et soins : %d · %d $") % [int(counts.consult), int(money.consult)])
	out.append(tr("Livraisons du camion : %d colis · %d $") % [int(counts.truck), int(money.truck)])
	var harmony := get_node_or_null("/root/Harmony")
	if harmony:
		out.append(tr("Harmonie de l'Arbre-Mère : %d %%") % int(harmony.score))
	if economy:
		var stars := int(economy.stars())
		var line := tr("Réputation : %s (%d points") % ["★".repeat(stars) + "☆".repeat(5 - stars), int(economy.reputation)]
		if reputation_at_dawn >= 0:
			line += tr(", %+d aujourd'hui") % (int(economy.reputation) - reputation_at_dawn)
		var next := int(economy.points_to_next_star())
		line += tr(", encore %d pour l'étoile suivante)") % next if next > 0 else ")"
		out.append(line)
	return out
