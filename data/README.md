# Botanical Haven content data

The game reads its content from these JSON files (see `scripts/game_data.gd`).
Add or change an entry here instead of editing code. Colours are written
`"#rrggbb"`.

| File | What it holds |
|---|---|
| `items.json` | Everything sold in the shop. `category` is `plant`, `decor` or `structure`. Plants have `income` and `needs`: `light` is `sun`, `half` or `shade`, and `humid` is `true` or `false`. |
| `people.json` | Visitors: `name`, plus face and clothing colours (`shirt`, `hair`, `skin`, `trousers`, `eyes`) and `hair_style`. |
| `orders.json` | Visitor requests: `text`, `checks`, `money` and `reputation`. The check types are listed in `Orders.progress()`. |
| `rooms.json` | The zones (`order` and `zones`), each with a `name`, a `role` (`office`, `nursery` or `client`), a `type` (`loft`, `rooftop`, `greenhouse`, `patio`) and a `start` layout. `start_zone` is where a new game begins; `always_open` lists the zones that never need a contract. |
| `chapters.json` | Campaign chapters: owner (`person`), room (`zone`), `goals` (same checks as orders, plus `happy`), the `intro` and `outro` stories, and the reward. |
| `events.json` | Daily events: `name`, `text`, `weight` (how often), and effects: `water_rate`, `fee_bonus`, `pest_rate`, `infest`, `vip`, `weather`. |
| `dialogues.json` | Consultation lines by key; `{name}`, `{room}`, `{budget}`... are filled in, and a nested list means one of them at random. |
| `styles.json` | Names of the floors and wallpapers (patterns of the shaders, in the same order), and the wall colours. |

## Adding a new plant

1. Make its scene in `scenes/plants/` and its icon in `assets/icons/`.
2. Add an entry to `items.json` with a new `id`, the `scene`, the `icon`, a `price`, a `rarity`, `"category": "plant"`, an `income` and its `needs`.

It then shows up in the shop and the item bar, earns money, and uses the
care system.

Room interactions are announced on the `EventBus` autoload
(`scripts/event_bus.gd`). Connect to its signals to react to clicks, plant
care, pets, orders, chapters, the weather or a change of room.

## Swapping in detailed 3D models

Each item's look is its `scene`. To upgrade an item, make a new scene, for
example `scenes/plants/monstera_hd.tscn` with a `.glb` model inside, and
point the item's `scene` at it. A new scene needs:

- a `StaticBody3D` root in the `draggable` group, with a collision shape on layer 2, so it can be clicked and moved;
- for plants, a child named `Pot`, used by the pot colour, the finish and the care tools.

To give any object a click action, add an `Interactable` child node
(`scripts/objects/interactable.gd`) and set its `action`. Clicking the
object then sends `EventBus.interaction(object, action)`. That is how the
office desk starts a consultation (`"consult"`).
