"""Stylized human characters for Botanical Haven (Blender 4.2, background).

    blender --background --factory-startup --python tools/blender_stylized_characters.py -- [<id> ...]

Ids: player_botanist, customer_villager, customer_scholar, customer_collector
(none = all) -> assets/models/characters/<id>.glb, each under 2,800 tris.

Not skinned: a segmented rig whose parts Godot's Visitor animates (arm
swing, stride, head turn, joyful bounce). Objects, in the Visitor's own
layout (Godot units, facing +Z), each with its origin on its pivot:
  Torso   body, apron / vest / coat, belt, satchel or basket (origin 0,0,0)
  Head    head, ears, nose, hair and hat (origin at the neck, y 1.48)
  ArmL, ArmR   upper arm with rolled sleeve, forearm and hand (origin at
               the shoulder, x +-0.22, y 1.2)
  LegL, LegR   trouser leg and boot (origin at the hip, x +-0.08, y 0.7)
Materials "Shirt", "Hair" and "Skin" are recoloured per person by Godot;
the eyes, brows and mouth stay the Visitor's own (expressions).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

# Faces in close-up: rounder heads (about 1,800 triangles for the head).
BUDGET = 4600
OUT = os.path.join(uj.MODELS, "characters")


def G(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return (x, -z, y)


def mats(style):
    m = {
        "skin": uj.mat("Skin", "#f1c8a6", 0.6),
        "shirt": uj.mat("Shirt", style["shirt"], 0.75),
        "trousers": uj.mat("Trousers", style["trousers"], 0.8),
        "boots": uj.mat("Boots", "#4a3424", 0.6),
        "hair": uj.mat("Hair", style["hair"], 0.55),
        "accent": uj.mat("Accent", style["accent"], 0.7),
        "leather": uj.mat("Leather", "#7a4b2c", 0.55),
        "straw": uj.mat("Straw", "#d9b56a", 0.85),
        "brass": uj.mat("BrushedBrass", "#c9a24e", 0.32, 0.95),
        "green": uj.mat("Leaves", "#4f8a3c", 0.55),
    }
    return m


def limb(name, top, bottom, r0, r1, material, sides=8):
    pts = [Vector(top).lerp(Vector(bottom), t / 4) for t in range(5)]
    return uj.tube(name, pts, r0, r1, material, sides=sides, cap=True)


def ball(name, at, radii, material, segs=12, rings=8):
    return uj.blob(name, at, radii, material, segs=segs, rings=rings)


def body(m, style):
    parts = []
    # Torso: a rounded barrel from hips to shoulders, then the neck.
    prof = [(0.13, 0.66), (0.16, 0.72), (0.175, 0.9), (0.17, 1.1), (0.15, 1.22), (0.08, 1.28), (0.0, 1.3)]
    torso = uj.lathe("Torso", [(r, z) for r, z in prof], m["shirt"], segs=14)
    parts.append(torso)
    parts.append(uj.lathe("Neck", [(0.05, 1.26), (0.05, 1.36)], m["skin"], segs=10, bottom=False))
    parts.append(uj.lathe("Hips", [(0.14, 0.6), (0.155, 0.68), (0.13, 0.74)], m["trousers"], segs=14))
    parts.append(uj.lathe("Belt", [(0.168, 0.74), (0.172, 0.78)], m["leather"], segs=14, bottom=False))
    kind = style["outfit"]
    if kind in ("apron", "botanist"):
        # Apron: a front panel from chest to knees, a pocket, straps.
        parts.append(uj.polish(uj.box("Apron", (0.3, 0.02, 0.62), G(0, 0.86, 0.17), m["accent"]), bevel=0.006))
        parts.append(uj.polish(uj.box("Pocket", (0.14, 0.012, 0.09), G(0, 0.8, 0.183), m["accent"]), bevel=0.004))
        for side in (-1, 1):
            parts.append(uj.box("Strap", (0.025, 0.015, 0.2), G(side * 0.1, 1.2, 0.14), m["accent"], rot=(0.2, 0, 0)))
    elif kind == "vest":
        parts.append(uj.lathe("Vest", [(0.178, 0.78), (0.182, 0.95), (0.175, 1.12)], m["accent"], segs=14, bottom=False))
        for k in range(3):
            parts.append(ball("Button", G(0, 0.86 + k * 0.09, 0.18), (0.01, 0.01, 0.01), m["brass"], segs=6, rings=4))
    elif kind == "coat":
        parts.append(uj.lathe("Coat", [(0.2, 0.42), (0.19, 0.7), (0.182, 0.95), (0.18, 1.18)], m["accent"], segs=14, bottom=False))
        parts.append(uj.lathe("Scarf", [(0.1, 1.22), (0.12, 1.26), (0.09, 1.31)], m["shirt"], segs=12, bottom=False))
    # Satchel or basket at the hip.
    if style["prop"] == "basket":
        b = uj.lathe("Basket", [(0.07, 0.0), (0.09, 0.08), (0.095, 0.1)], m["straw"], segs=10)
        b.location = G(-0.22, 0.72, 0.06)
        parts.append(b)
        parts.append(uj.tube("Handle", [G(-0.3, 0.82, 0.06), G(-0.22, 0.92, 0.06), G(-0.14, 0.82, 0.06)], 0.007, 0.007, m["straw"], sides=4))
        parts.append(ball("Sprig", G(-0.22, 0.83, 0.06), (0.05, 0.05, 0.03), m["green"], segs=6, rings=4))
    else:
        parts.append(uj.polish(uj.box("Satchel", (0.06, 0.18, 0.15), G(0.2, 0.8, 0.0), m["leather"]), bevel=0.01))
        parts.append(uj.tube("SatchelStrap", [G(0.2, 0.88, 0.0), G(0.05, 1.12, 0.12), G(-0.14, 1.24, 0.0)], 0.01, 0.01, m["leather"], sides=4))
    return uj.join(parts, "Torso")


def head(m, style):
    parts = [ball("Skull", G(0, 1.48, 0), (0.15, 0.15, 0.162), m["skin"], segs=26, rings=16)]
    for side in (-1, 1):
        parts.append(ball("Ear", G(side * 0.15, 1.475, 0), (0.026, 0.034, 0.03), m["skin"], segs=10, rings=7))
    # A small soft button nose, sunk a little into the face.
    parts.append(ball("Nose", G(0, 1.452, 0.142), (0.017, 0.016, 0.016), m["skin"], segs=12, rings=8))
    # Hair cap, then the archetype's hair and hat.
    parts.append(ball("HairCap", G(0, 1.525, -0.012), (0.157, 0.157, 0.138), m["hair"], segs=26, rings=14))
    hair = style["hair_style"]
    if hair == "bun":
        parts.append(ball("Bun", G(0, 1.64, -0.09), (0.07, 0.07, 0.07), m["hair"], segs=16, rings=10))
    elif hair == "long":
        parts.append(ball("Long", G(0, 1.38, -0.08), (0.15, 0.06, 0.2), m["hair"], segs=18, rings=10))
    elif hair == "fringe":
        parts.append(ball("Fringe", G(0, 1.565, 0.095), (0.13, 0.038, 0.05), m["hair"], segs=18, rings=8))
    hat = style["hat"]
    if hat == "sun":
        parts.append(uj.lathe("SunHat", [(0.0, 1.66), (0.12, 1.66), (0.14, 1.6), (0.15, 1.58), (0.3, 1.565), (0.31, 1.555), (0.0, 1.555)],
                              m["straw"], segs=18, at=(0, 0, 0)))
        parts[-1].location = (0, 0, 0)
        parts.append(uj.lathe("HatBand", [(0.142, 1.585), (0.145, 1.61)], m["accent"], segs=16, bottom=False))
    elif hat == "hood":
        parts.append(ball("Hood", G(0, 1.5, -0.03), (0.18, 0.18, 0.19), m["accent"], segs=20, rings=12))
    elif hat == "bowler":
        parts.append(uj.lathe("Bowler", [(0.0, 1.73), (0.1, 1.72), (0.135, 1.66), (0.14, 1.6), (0.2, 1.59), (0.2, 1.58), (0.0, 1.58)],
                              m["accent"], segs=16))
        parts.append(uj.tube("Feather", [G(0.12, 1.62, -0.02), G(0.18, 1.7, -0.06), G(0.2, 1.78, -0.12)], 0.012, 0.003, m["green"], sides=4))
    elif hat == "bandana":
        parts.append(uj.lathe("Bandana", [(0.158, 1.52), (0.162, 1.56), (0.15, 1.6)], m["accent"], segs=16, bottom=False))
        parts.append(ball("Knot", G(0, 1.55, -0.16), (0.035, 0.03, 0.03), m["accent"], segs=6, rings=4))
    if style.get("glasses"):
        for side in (-1, 1):
            ring = [G(side * 0.055 + math.cos(a) * 0.032, 1.5 + math.sin(a) * 0.028, 0.15) for a in (i / 10 * math.tau for i in range(11))]
            parts.append(uj.tube("Glasses", ring, 0.004, 0.004, m["brass"], sides=4))
    obj = uj.join(parts, "Head")
    return obj


def arm(m, side):
    sx = side * 0.22
    parts = [limb("UpperArm", G(sx, 1.2, 0), G(sx + side * 0.02, 0.98, 0), 0.055, 0.05, m["shirt"]),
             uj.lathe("Cuff", [(0.055, 0.0), (0.058, 0.05)], m["shirt"], segs=8, bottom=False, at=(sx + side * 0.02, 0, 0.94)),
             limb("Forearm", G(sx + side * 0.02, 0.98, 0), G(sx + side * 0.025, 0.78, 0.02), 0.042, 0.036, m["skin"]),
             ball("Hand", G(sx + side * 0.025, 0.74, 0.02), (0.04, 0.045, 0.035), m["skin"], segs=8, rings=6)]
    return uj.join(parts, "ArmL" if side < 0 else "ArmR")


def leg(m, side):
    """Thigh ("LegL"/"LegR", pivot at the hip) and shin with its boot
    ("ShinL"/"ShinR", pivot at the knee), so a seated character bends
    its knees and puts its feet on the floor."""
    sx = side * 0.08
    thigh = [limb("Thigh", G(sx, 0.7, 0), G(sx, 0.34, 0), 0.07, 0.06, m["trousers"]),
             ball("Knee", G(sx, 0.36, 0), (0.06, 0.06, 0.06), m["trousers"], segs=8, rings=5)]
    shin = [limb("Shin", G(sx, 0.38, 0), G(sx, 0.1, 0), 0.058, 0.05, m["trousers"]),
            ball("Boot", G(sx, 0.05, 0.03), (0.06, 0.055, 0.1), m["boots"], segs=10, rings=6),
            uj.lathe("BootCuff", [(0.056, 0.0), (0.06, 0.06)], m["boots"], segs=8, bottom=False, at=(sx, 0, 0.1))]
    suffix = "L" if side < 0 else "R"
    return [uj.join(thigh, "Leg" + suffix), uj.join(shin, "Shin" + suffix)]


STYLES = {
    "player_botanist": {"shirt": "#e8dcc4", "trousers": "#4c5a46", "hair": "#5a3a24", "accent": "#3e6b48", "outfit": "botanist",
                        "prop": "satchel", "hair_style": "fringe", "hat": "bandana"},
    "customer_villager": {"shirt": "#d9a77a", "trousers": "#5b4a3c", "hair": "#3a2a1c", "accent": "#b5894c", "outfit": "apron",
                          "prop": "basket", "hair_style": "bun", "hat": "sun"},
    "customer_scholar": {"shirt": "#c8d3c0", "trousers": "#3c3f4a", "hair": "#1f1a17", "accent": "#5a4a7a", "outfit": "coat",
                         "prop": "satchel", "hair_style": "long", "hat": "hood", "glasses": True},
    "customer_collector": {"shirt": "#efe6d2", "trousers": "#2f2b30", "hair": "#8c4d2e", "accent": "#6b2f3a", "outfit": "vest",
                           "prop": "satchel", "hair_style": "fringe", "hat": "bowler"},
}

PIVOTS = {"Torso": (0, 0, 0), "Head": (0, 1.48, 0), "ArmL": (-0.22, 1.2, 0), "ArmR": (0.22, 1.2, 0), "LegL": (-0.08, 0.7, 0), "LegR": (0.08, 0.7, 0),
          "ShinL": (-0.08, 0.36, 0), "ShinR": (0.08, 0.36, 0)}


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def build(asset_id):
    uj.new_scene()
    style = STYLES[asset_id]
    m = mats(style)
    objs = [body(m, style), head(m, style), arm(m, -1), arm(m, 1)] + leg(m, -1) + leg(m, 1)
    total = sum(tris_of(o) for o in objs)
    for o in objs:
        if total > BUDGET:
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            d = o.modifiers.new("Budget", "DECIMATE")
            d.decimate_type = "COLLAPSE"
            d.ratio = BUDGET / total
            bpy.ops.object.modifier_apply(modifier=d.name)
        # Origin on its pivot (Godot coordinates converted).
        bpy.context.scene.cursor.location = G(*PIVOTS[o.name])
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
        try:
            # Smooth skin and hair (no facets on the faces), crisp hat brims.
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(70 if o.name == "Head" else 40))
        except Exception:
            pass
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, asset_id + ".glb")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    print("EXPORTED", asset_id, sum(tris_of(o) for o in meshes), "triangles (", ", ".join("%s %d" % (o.name, tris_of(o)) for o in meshes), ")")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for asset_id in [a for a in args if not a.startswith("--")] or list(STYLES):
        build(asset_id)
