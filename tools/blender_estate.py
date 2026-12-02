"""The Botanical Haven estate in miniature, and the garage's own pieces
(Blender 4.2, background export).

    blender --background --factory-startup --python tools/blender_estate.py

  estate_overview  the whole property as a cosy diorama for the "Vue
                   générale": a grassy island with stone paths, trees and
                   a pond, and one small building per place, each a
                   separate object named after its zone so the game can
                   highlight and click it:
                     Zone_office      the timber-framed shop with its sign
                     Zone_greenhouse  the glass nursery greenhouse
                     Zone_balcony     the sunlit terrace on a brick tower
                     Zone_loft        the client's apartment house
                     Zone_garage      the delivery garage with its truck
  garage_tool_rack a wall rack of garden tools (spade, rake, shears, hose)
  garage_door      a big open double wooden garage door in its frame
Under 3,000 triangles per module.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402
import bpy  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "models")


def G(x, y, z):
    return (x, -z, y)


def box(name, size, at, material, rot=0.0):
    """size and at in Godot axes (x, y up, z)."""
    o = uj.box(name, (size[0], size[2], size[1]), G(*at), material, rot=(0, 0, rot))
    return o


def roof(name, w, d, h, at, material, rot=0.0):
    """A gable roof: ridge along x."""
    x, y, z = at
    v = [G(-w / 2, 0, -d / 2), G(w / 2, 0, -d / 2), G(w / 2, 0, d / 2), G(-w / 2, 0, d / 2), G(-w / 2, h, 0), G(w / 2, h, 0)]
    f = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]
    o = uj.mesh(name, v, f, [material], smooth=False)
    o.location = G(x, y, z)
    o.rotation_euler = (0, 0, rot)
    return o


def tree(parts, at, m, s=1.0):
    x, y, z = at
    parts.append(uj.tube("Trunk", [G(x, y, z), G(x, y + 0.35 * s, z)], 0.05 * s, 0.035 * s, m["bark"], sides=6))
    parts.append(uj.blob("Crown", G(x, y + 0.5 * s, z), (0.24 * s, 0.24 * s, 0.26 * s), m["leaf"], segs=8, rings=5))


def mats():
    return {
        "grass": uj.mat("Grass", "#7fae5a", 0.9), "path": uj.mat("Path", "#d9c7a0", 0.9),
        "water": uj.mat("Water", "#6fb6c8", 0.1), "bark": uj.mat("Bark", "#6b4a32", 0.8),
        "leaf": uj.mat("Leaf", "#5f9e48", 0.7), "timber": uj.mat("Timber", "#8a5a36", 0.7),
        "plaster": uj.mat("Plaster", "#f3e6cc", 0.85), "roof": uj.mat("RoofTile", "#b5583a", 0.8),
        "roof2": uj.mat("RoofSlate", "#5a6b72", 0.8), "glass": uj.mat("Glass", "#cfeee6", 0.05, alpha=0.45),
        "brick": uj.mat("Brick", "#b8663f", 0.85), "iron": uj.mat("Iron", "#3a3a3a", 0.5, 0.6),
        "sign": uj.mat("SignGold", "#d9a441", 0.4, 0.6), "truck": uj.mat("TruckGreen", "#3e6b48", 0.5),
        "window": uj.mat("WindowGlow", "#ffe3a0", 0.3, emit="#ffd27a", strength=0.8), "stone": uj.mat("Stone", "#a8a196", 0.9),
        "wood": uj.mat("Wood", "#a87a4e", 0.7), "awning": uj.mat("Awning", "#e7d5b0", 0.8),
    }


def build_overview():
    uj.new_scene()
    m = mats()
    random.seed(4)
    ground = [uj.lathe("Island", [(4.6, -0.25), (4.8, -0.1), (4.7, 0.0)], m["grass"], segs=28, top=True)]
    # Stone paths from the square in the middle to every building.
    ground.append(uj.lathe("Square", [(0.9, 0.005), (0.9, 0.012)], m["path"], segs=20, top=True, bottom=False))
    for (x, z) in ((-2.2, -1.4), (2.2, -1.5), (-2.4, 1.6), (2.3, 1.7), (0.0, 2.6)):
        length = math.hypot(x, z)
        ground.append(box("Path", (0.45, 0.012, length), (x / 2, 0.006, z / 2), m["path"], rot=math.atan2(x, z)))
    ground.append(uj.lathe("Pond", [(0.5, 0.008), (0.5, 0.016)], m["water"], segs=16, top=True, bottom=False, at=G(-0.6, 0, 3.4)))
    for (x, z, s) in ((-3.8, 0.2, 1.1), (3.9, 0.1, 1.0), (-1.0, -3.4, 0.9), (1.4, 3.6, 0.8), (3.4, -2.8, 0.9), (-3.4, 2.9, 1.0)):
        tree(ground, (x, 0.0, z), m, s)
    objs = [uj.join(ground, "Ground")]

    # Bureau d'accueil: the timber-framed shop, gold sign, lit windows.
    office = [box("Walls", (1.8, 0.9, 1.2), (0, 0.45, 0), m["plaster"]), roof("Roof", 2.0, 1.4, 0.6, (0, 0.9, 0), m["roof"])]
    for x in (-0.9, -0.3, 0.3, 0.9):
        office.append(box("Beam", (0.06, 0.9, 0.04), (x, 0.45, 0.61), m["timber"]))
    office.append(box("Door", (0.32, 0.5, 0.03), (0, 0.25, 0.62), m["timber"]))
    office.append(box("Sign", (0.7, 0.16, 0.03), (0, 0.72, 0.63), m["sign"]))
    for x in (-0.6, 0.6):
        office.append(box("Window", (0.3, 0.26, 0.02), (x, 0.5, 0.62), m["window"]))
    obj = uj.join(office, "Zone_office")
    obj.location = G(-2.2, 0.0, -1.4)
    objs.append(obj)

    # Pépinière: a glass greenhouse with iron ribs.
    gh = [box("Base", (1.9, 0.18, 1.2), (0, 0.09, 0), m["brick"]), box("Glass", (1.86, 0.55, 1.16), (0, 0.45, 0), m["glass"]),
          roof("GlassRoof", 1.9, 1.2, 0.45, (0, 0.72, 0), m["glass"])]
    for x in (-0.93, -0.47, 0.0, 0.47, 0.93):
        gh.append(box("Rib", (0.03, 0.6, 1.2), (x, 0.47, 0), m["iron"]))
    for k in range(5):
        gh.append(uj.blob("Plant", G(-0.7 + k * 0.35, 0.3, 0.0), (0.12, 0.12, 0.14), m["leaf"], segs=7, rings=4))
    obj = uj.join(gh, "Zone_greenhouse")
    obj.location = G(2.2, 0.0, -1.5)
    objs.append(obj)

    # Balcon ensoleillé: a terrace with an awning on a little brick tower.
    bal = [box("Tower", (1.2, 1.0, 1.0), (0, 0.5, 0), m["brick"]), box("Deck", (1.4, 0.06, 1.2), (0, 1.03, 0), m["wood"])]
    for x in (-0.65, 0.65):
        bal.append(box("Rail", (0.04, 0.22, 1.2), (x, 1.17, 0), m["iron"]))
    bal.append(box("RailFront", (1.34, 0.04, 0.04), (0, 1.27, 0.58), m["iron"]))
    bal.append(roof("Awning", 1.2, 0.7, 0.18, (0, 1.4, -0.25), m["awning"]))
    for x in (-0.4, 0.0, 0.4):
        bal.append(uj.blob("Pot", G(x, 1.13, 0.4), (0.08, 0.08, 0.08), m["leaf"], segs=6, rings=4))
    obj = uj.join(bal, "Zone_balcony")
    obj.location = G(-2.4, 0.0, 1.6)
    objs.append(obj)

    # Loft client: a tall apartment house, slate roof, many windows.
    loft = [box("Walls", (1.2, 1.5, 1.0), (0, 0.75, 0), m["plaster"]), roof("Roof", 1.35, 1.15, 0.45, (0, 1.5, 0), m["roof2"])]
    for row in range(3):
        for x in (-0.3, 0.3):
            loft.append(box("Window", (0.22, 0.26, 0.02), (x, 0.35 + row * 0.42, 0.51), m["window"]))
    obj = uj.join(loft, "Zone_loft")
    obj.location = G(2.3, 0.0, 1.7)
    objs.append(obj)

    # Garage & Livraison: a brick garage, open door, the green truck.
    gar = [box("Walls", (1.6, 0.8, 1.1), (0, 0.4, -0.05), m["brick"]), roof("Roof", 1.75, 1.3, 0.35, (0, 0.8, -0.05), m["roof2"]),
           box("DoorDark", (0.9, 0.6, 0.02), (0, 0.3, 0.51), m["iron"])]
    gar.append(box("Body", (0.42, 0.32, 0.75), (0.0, 0.22, 0.85), m["truck"]))
    gar.append(box("Cab", (0.42, 0.24, 0.28), (0.0, 0.2, 1.33), m["truck"]))
    gar.append(box("Windshield", (0.38, 0.12, 0.02), (0.0, 0.26, 1.47), m["glass"]))
    for (x, z) in ((-0.22, 0.65), (0.22, 0.65), (-0.22, 1.3), (0.22, 1.3)):
        gar.append(uj.tube("Wheel", [G(x - 0.03, 0.08, z), G(x + 0.03, 0.08, z)], 0.08, 0.08, m["iron"], sides=10))
    for k in range(3):
        gar.append(box("Crate", (0.22, 0.2, 0.22), (0.6, 0.1 + (k // 2) * 0.2, 0.7 + (k % 2) * 0.25), m["wood"]))
    obj = uj.join(gar, "Zone_garage")
    obj.location = G(0.0, 0.0, 2.6)
    objs.append(obj)
    _export(os.path.join(ROOT, "architecture", "estate_overview.glb"), objs)


def build_tool_rack():
    uj.new_scene()
    m = mats()
    parts = [box("Board", (1.2, 0.8, 0.04), (0, 1.0, 0), m["wood"])]
    for x in (-0.55, 0.55):
        parts.append(box("Post", (0.05, 1.4, 0.05), (x, 0.7, 0.02), m["timber"]))
    tools = [(-0.4, "spade"), (-0.15, "rake"), (0.1, "fork"), (0.38, "shears")]
    for x, kind in tools:
        parts.append(uj.tube("Handle", [G(x, 1.35, 0.05), G(x, 0.75, 0.05)], 0.015, 0.015, m["timber"], sides=6))
        if kind == "spade":
            parts.append(box("Blade", (0.12, 0.16, 0.01), (x, 0.68, 0.05), m["iron"]))
        elif kind == "rake":
            parts.append(box("Head", (0.2, 0.025, 0.02), (x, 0.74, 0.05), m["iron"]))
            for t in range(6):
                parts.append(box("Tine", (0.008, 0.06, 0.008), (x - 0.09 + t * 0.036, 0.7, 0.05), m["iron"]))
        elif kind == "fork":
            for t in range(4):
                parts.append(box("Prong", (0.01, 0.14, 0.01), (x - 0.04 + t * 0.027, 0.68, 0.05), m["iron"]))
        else:
            parts.append(box("Blade", (0.03, 0.14, 0.008), (x - 0.02, 0.68, 0.05), m["iron"], rot=0.2))
            parts.append(box("Blade", (0.03, 0.14, 0.008), (x + 0.02, 0.68, 0.05), m["iron"], rot=-0.2))
    hose = [(0.0 + math.cos(a) * 0.12, 1.12 + math.sin(a) * 0.12, 0.08) for a in (i / 20 * math.tau for i in range(21))]
    parts.append(uj.tube("Hose", [G(*p) for p in hose], 0.018, 0.018, m["truck"], sides=6))
    _export(os.path.join(ROOT, "furniture", "garage_tool_rack.glb"), [uj.join(parts, "ToolRack")])


def build_garage_door():
    uj.new_scene()
    m = mats()
    w, h = 3.2, 2.6
    parts = [box("Lintel", (w + 0.4, 0.3, 0.3), (0, h + 0.15, 0), m["timber"])]
    for x in (-w / 2 - 0.1, w / 2 + 0.1):
        parts.append(box("Jamb", (0.2, h, 0.3), (x, h / 2, 0), m["timber"]))
    # Two open leaves swung back against the wall, with planks and braces.
    for side in (-1, 1):
        leaf = []
        for k in range(6):
            leaf.append(box("Plank", (w / 2 / 6 - 0.01, h - 0.1, 0.05), (side * (w / 2 + 0.2) + side * 0.0, (h - 0.1) / 2, 0.15 + (k + 0.5) * (w / 12)), m["wood"]))
        leaf.append(box("Brace", (0.06, 0.08, w / 2), (side * (w / 2 + 0.23), 0.5, 0.15 + w / 4), m["timber"]))
        leaf.append(box("Brace", (0.06, 0.08, w / 2), (side * (w / 2 + 0.23), h - 0.5, 0.15 + w / 4), m["timber"]))
        parts += leaf
    parts.append(box("Lamp", (0.3, 0.12, 0.2), (0, h + 0.05, 0.25), m["window"]))
    _export(os.path.join(ROOT, "architecture", "garage_door.glb"), [uj.join(parts, "GarageDoor")])


def _export(path, objs):
    for o in objs:
        for poly in o.data.polygons:
            poly.use_smooth = False
    os.makedirs(os.path.dirname(path), exist_ok=True)
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    print("EXPORTED", os.path.basename(path), ", ".join("%s %d" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in meshes))


if __name__ == "__main__":
    build_overview()
    build_tool_rack()
    build_garage_door()
