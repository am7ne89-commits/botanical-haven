extends Node
## EventBus (autoload): one place where every interaction in the room is
## announced. Systems emit here; anything new (achievements, tutorials,
## sounds, a future pet or a new interactive object) listens here instead of
## being wired to each emitter.
##
##   EventBus.plant_cared.connect(func(plant, action): ...)
##
## Most events are forwarded from the existing systems' own signals, so
## those keep working unchanged.
##
## Every signal here is emitted from other scripts (that is the point of a
## bus), so Godot's "declared but never explicitly used" warning does not
## apply to this file.
@warning_ignore_start("unused_signal")

# --- Objects in the room (from the drag & drop controller) ---
## An object was clicked and selected.
signal object_selected(object: Node3D)
## An object was put down (new from the shop or moved).
signal object_placed(object: Node3D)
signal object_rotated(object: Node3D)
## An object went back to the inventory or was sold.
signal object_removed(object: Node3D)
## An interactive object was used (lamp switched, TV, aquarium...).
signal object_interacted(object: Node)
## An object carrying an Interactable component was clicked.
signal interaction(object: Node3D, action: String)

# --- Plants (from PlantManager) ---
## action: "water", "prune", "mist" or "wipe".
signal plant_cared(plant: Node3D, action: String)
signal plant_grew(plant: Node3D, stage: int)
signal plant_pests_appeared(plant: Node3D)
## A new hybrid grew at the botanist's table. info: {"a", "b", "name", "hue"}.
signal hybrid_created(plant: Node3D, info: Dictionary)
## A rooted cutting was potted (Propagation); variant "" or PlantVariants id.
signal plant_propagated(plant: Node3D, species: String, variant: String)

# --- Pets ---
## action: "pet" (more to come: "feed", "play"...).
signal pet_interacted(pet: Node3D, action: String)

# --- Visitors, orders and the campaign ---
signal visitor_arrived(person: Dictionary)
## outcome: {"money", "reputation", "stars", "text", "accuracy"}.
signal order_settled(person: Dictionary, outcome: Dictionary)
## Money came in from a sale (counter or delivery), for the staff to react.
signal sale_made(amount: int)
## Office consultations: a client presents a contract, you sign it,
## then deliver the decorated room. contract: see OrderManager.make_contract.
signal contract_offered(contract: Dictionary)
signal contract_signed(contract: Dictionary)
signal contract_delivered(contract: Dictionary, outcome: Dictionary)
signal contract_failed(contract: Dictionary)
signal chapter_started(chapter_id: String)
signal chapter_completed(chapter_id: String)

# --- World ---
signal weather_changed(mode: int)
signal zone_entered(zone_id: String)
## The calendar. event: today's entry from data/events.json.
signal day_started(day: int, event: Dictionary)
## A new season (0 spring, 1 summer, 2 autumn, 3 winter), every 7 days.
signal season_changed(season: int)
## summary: {"day", "deliveries": [...], "money", "reputation", "failed": [...]}.
signal day_ended(day: int, summary: Dictionary)
## The weekly contest: {"week", "score", "tier" ("gold", "silver", "bronze" or ""), "prize", "zone"}.
signal contest_judged(result: Dictionary)
