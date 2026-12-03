# Botanical Haven

A cozy 3D shop game where botany meets magic. You run a plant and potion
shop: grow plants in the nursery, serve customers at the counter, sign
contracts with clients, brew elixirs, and ship orders with your delivery
truck. Magical creatures live in the shop and help you.

> **Status: work in progress.** The game is playable from the editor, but it
> is not finished, not released, and has no public build yet.

## Engine and tools

- **Godot 4.7.2**, GDScript, Forward+ renderer
- Target hardware: a laptop with Intel UHD integrated graphics
- **Blender 4.2** Python scripts in `tools/` build most 3D models
  (characters, creatures, furniture, rooms) and export them as `.glb`
- **Python + numpy** scripts in `tools/` generate the music and many sound
  effects (no recorded audio needed)
- Interface languages: French (main), English, Arabic (`data/i18n.json`)

## What you can do in the game today

- **Estate overview:** the game opens on a 3D model of the whole property.
  Click a building to enter it: Office (Bureau d'accueil), Nursery
  (Pépinière), Sunlit Balcony, Client Loft, and Delivery Garage.
- **Shop and customers:** walk-in shoppers, mystery clients who describe a
  plant with a riddle (use the Field Compendium, key `K`), spell-infused
  orders, a counter bell that calls the next customer.
- **Contracts:** clients sit across from the manager's desk; you can
  negotiate (raise the price, offer an elixir sample, or promise an express
  delivery), then sign. A signed contract creates a plant order.
- **Gameplay loop:** grow the ordered plants in the nursery, pack them in
  the garage, send the delivery truck, get paid and earn rare seeds.
  An "express run" early in the day gives a golden crate bonus.
- **Plant care:** water, mist, prune, harvest; pests and Shadow-Spore
  outbreaks to cure with spells; plant auras, energy links between plants,
  living plants (singing, grumpy, levitating), rare seed mutations.
- **Botanical magic:** a Mother Tree sap gauge and four spells, an alembic
  with a heat-balancing mini-game, a crystal resonator.
- **Magical menagerie:** adopt creatures (dragon, owl, mandrake, moon moth,
  moss golem). Each one has a job in the shop (burning pests, healing
  plants, pollinating, watering...).
- **Characters:** stylized Blender characters with painted faces, lip-flap
  talking, gestures, and procedural voice "blips".
- **Camera:** room overview, free flight (`V`), double-click focus, zoom.

## Known problems / unfinished

- Performance: about 30 FPS in the big Office room on Intel UHD (goal: 60).
- Walking creatures do not avoid furniture yet.
- Hiding the Office roof trusses in the top-down view is not verified yet.
- Contract clients take about 30 seconds to walk to their chair.
- Some systems were added quickly and need balancing and polish.
- No automated tests; testing is manual in the Godot editor (F5).

## Run it

1. Install [Godot 4.7.2](https://godotengine.org/).
2. Open `project.godot` in Godot.
3. Press `F5`.

## Rebuild assets (optional)

- 3D models: `blender --background --factory-startup --python tools/<script>.py`
  (for example `tools/blender_familiars.py`). Requires Blender 4.2.
- Audio: `python tools/generate_urban_jungle_music.py` (requires numpy).

## Credits

- Code and generated assets: the project author, with help from Claude
  (Anthropic) as a coding assistant.
- Some 3D models come from CC0 packs (KayKit and Quaternius). See the
  license section before reusing them.
- `addons/godot_mcp_toolkit` is a third-party Godot editor plugin used during
  development; see its own files for its license.

## License

The code is under the MIT License (see `LICENSE`). Third-party assets keep their own licenses.
