"""Step 2 overhaul assets for Botanical Haven (Blender 4.2, background export).

    blender --background --factory-startup --python tools/blender_overhaul_assets.py -- [<id> ...]

Each asset is beveled, UV unwrapped, kept under 3,000 triangles and
exported to assets/models/<folder>/<id>.glb. models.json maps the shop's
items onto them with a "model" alias (ModelLibrary.path_for):
  apothecary_counter    the reception counter ("desk"): carved dark oak,
                        brass cash register, apothecary scales, glass jars.
                        1.4 x 0.7 m, top at 0.76 m.
  display_table_tiered  the plant display table ("display_table"): two oak
                        tiers with raised lips. 1.8 x 0.9 m (long along X),
                        tiers at 0.55 and 0.85 m.
  mother_tree_hero      the Mother Tree ("mother_tree"): stone planter, a
                        twisting trunk, root veins and an emerald canopy
                        ("Canopy": emissive, pulsed by mother_tree.gd).
  plant_monstera_fluted, plant_bonsai_ceramic, plant_glow_fern,
  plant_crystal_rose    the plant collection, in fluted terracotta and
                        ceramic pots ("Glow" on the luminous parts).
Origins on the floor at the centre of the base.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

BUDGET = 2900
FOLDERS = {"apothecary_counter": "furniture", "display_table_tiered": "furniture", "mother_tree_hero": "furniture",
           "plant_monstera_fluted": "plants", "plant_bonsai_ceramic": "plants", "plant_glow_fern": "plants",
           "plant_crystal_rose": "plants", "moss_wisp": "props", "crystal_resonator": "props"}


def M():
    m = uj.M()
    m.update({
        "dark_oak": uj.mat("DarkOak", "#4a3121", 0.5),
        "oak": uj.mat("Oak", "#9a6c43", 0.55),
        "brass": uj.mat("BrushedBrass", "#c9a24e", 0.32, 0.95),
        "glass": uj.mat("SpecimenGlass", "#d8efe6", 0.05, alpha=0.35),
        "stone": uj.mat("PlanterStone", "#9c958a", 0.85),
        "bark": uj.mat("TreeBark", "#5e4430", 0.9),
        "canopy": uj.mat("CanopyLeaf", "#2f8a52", 0.5, emit="#3fe08a", strength=0.6),
        "vein": uj.mat("RootVeinGlow", "#2c6b46", 0.6, emit="#5cffb0", strength=1.2),
        "fluted": uj.mat("Terracotta", "#c06a45", 0.85),
        "ceramic": uj.mat("CeramicGlaze", "#3f6f78", 0.3),
        "cream": uj.mat("CreamCeramic", "#efe9dc", 0.3),
        "fern": uj.mat("FernLeaf", "#3f8f4a", 0.5),
        "fern_glow": uj.mat("FernGlow", "#6fe0c0", 0.4, emit="#7fffe0", strength=1.4),
        "crystal": uj.mat("CrystalPetal", "#e7b6ff", 0.1, emit="#d79bff", strength=1.6),
        "bonsai_leaf": uj.mat("BonsaiLeaf", "#4c8a3a", 0.55),
    })
    return m


def bbox(name, size, at, material, bevel=0.012, rot=(0, 0, 0)):
    return uj.polish(uj.box(name, size, at, material, rot=rot), bevel=bevel)


def fluted_pot(m, r, h, material, flutes=10):
    wob = lambda a, k: 1.0 + 0.045 * math.cos(a * flutes) if 0 < k < 4 else 1.0
    prof = [(r * 0.7, 0.0), (r * 0.82, h * 0.15), (r * 0.95, h * 0.6), (r * 1.0, h * 0.85), (r * 1.06, h * 0.88), (r * 1.06, h), (r * 0.97, h * 0.95)]
    pot = uj.lathe("Pot", prof, material, segs=20, wobble=wob)
    soil = uj.lathe("Soil", [(r * 0.94, h * 0.9), (r * 0.9, h * 0.92)], m["soil"], segs=14, top=True, bottom=False)
    return [pot, soil], h * 0.92


# ------------------------------------------------------------ furniture --

def build_apothecary_counter(m):
    parts = []
    w, d, top = 1.4, 0.7, 0.76
    parts.append(bbox("Body", (w, d - 0.06, top - 0.06), (0, 0.02, (top - 0.06) / 2 + 0.03), m["dark_oak"], 0.02))
    parts.append(bbox("Plinth", (w + 0.04, d - 0.02, 0.06), (0, 0.02, 0.03), m["dark_oak"], 0.01))
    parts.append(bbox("Top", (w + 0.08, d + 0.04, 0.05), (0, 0, top - 0.025), m["oak"], 0.012))
    # Carved front panels (towards the customers, Blender -Y = Godot +Z).
    for k in range(3):
        x = -w / 3 + k * w / 3
        parts.append(bbox("Panel", (w / 3 - 0.08, 0.02, top - 0.24), (x, -d / 2 + 0.035, top / 2), m["oak"], 0.008))
        parts.append(bbox("Inlay", (0.12, 0.012, 0.12), (x, -d / 2 + 0.022, top / 2), m["brass"], 0.004, rot=(0, math.radians(45), 0)))
    # Brass cash register, scales, three specimen jars.
    parts.append(bbox("Register", (0.3, 0.24, 0.16), (0.42, 0.12, top + 0.08), m["brass"], 0.015))
    parts.append(bbox("RegisterTop", (0.26, 0.12, 0.08), (0.42, 0.18, top + 0.2), m["brass"], 0.01, rot=(math.radians(-20), 0, 0)))
    parts.append(uj.lathe("ScaleBase", [(0.06, 0.0), (0.05, 0.02), (0.012, 0.03), (0.01, 0.26)], m["brass"], segs=10, top=True, at=(-0.45, 0.12, top)))
    parts.append(uj.tube("Beam", [(-0.6, 0.12, top + 0.26), (-0.3, 0.12, top + 0.26)], 0.006, 0.006, m["brass"], sides=5))
    for x in (-0.6, -0.3):
        parts.append(uj.lathe("Pan", [(0.0, 0.0), (0.06, 0.012), (0.065, 0.02)], m["brass"], segs=10, at=(x, 0.12, top + 0.13)))
        parts.append(uj.tube("Chain", [(x, 0.12, top + 0.26), (x, 0.12, top + 0.15)], 0.003, 0.003, m["brass"], sides=4))
    for k, x in enumerate((-0.08, 0.06, 0.18)):
        h = 0.14 + 0.03 * k
        parts.append(uj.lathe("Jar", [(0.04, 0.0), (0.045, 0.01), (0.045, h), (0.03, h + 0.015)], m["glass"], segs=10, top=True, at=(x, 0.2, top)))
        parts.append(uj.lathe("JarLid", [(0.032, h + 0.015), (0.034, h + 0.03)], m["dark_oak"], segs=10, top=True, bottom=False, at=(x, 0.2, top)))
        parts.append(uj.blob("JarHerb", (x, 0.2, top + h * 0.4), (0.03, 0.03, h * 0.35), m["leaf_mid"], segs=6, rings=4))
    return [uj.join(parts, "Counter")]


def build_display_table_tiered(m):
    parts = []
    w, d = 1.8, 0.9
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(bbox("Leg", (0.07, 0.07, 0.85), (sx * (w / 2 - 0.06), sy * (d / 2 - 0.06), 0.425), m["oak"], 0.01))
    # Lower tier (wide) and upper tier (narrow, at the back) with raised lips.
    for (z, depth, yoff) in ((0.55, d, 0.0), (0.85, d * 0.45, d * 0.25)):
        parts.append(bbox("Tier", (w, depth, 0.04), (0, yoff, z - 0.02), m["oak"], 0.008))
        for sy in (-1, 1):
            parts.append(bbox("Lip", (w, 0.025, 0.05), (0, yoff + sy * (depth / 2 - 0.0125), z + 0.02), m["dark_oak"], 0.006))
        for sx in (-1, 1):
            parts.append(bbox("Lip", (0.025, depth, 0.05), (sx * (w / 2 - 0.0125), yoff, z + 0.02), m["dark_oak"], 0.006))
    parts.append(bbox("Stretcher", (w - 0.1, 0.04, 0.04), (0, 0, 0.15), m["dark_oak"], 0.006))
    return [uj.join(parts, "Table")]


def build_mother_tree_hero(m):
    random.seed(11)
    parts = []
    # Round stone planter with a rim.
    parts.append(uj.lathe("Planter", [(0.62, 0.0), (0.66, 0.05), (0.66, 0.38), (0.7, 0.42), (0.62, 0.44)], m["stone"], segs=20))
    parts.append(uj.lathe("PlanterSoil", [(0.6, 0.4), (0.58, 0.42)], m["soil"], segs=16, top=True, bottom=False))
    # Twisting trunk: three braided strands.
    trunk = []
    for s in range(3):
        pts = []
        for i in range(9):
            t = i / 8
            a = s * 2.094 + t * 3.2
            r = 0.09 * (1.0 - 0.5 * t)
            pts.append((math.cos(a) * r, math.sin(a) * r, 0.4 + t * 1.5))
        trunk.append(uj.tube("Strand", pts, 0.08, 0.04, m["bark"], sides=6))
    # Branches up into the canopy.
    for k in range(5):
        a = k * 1.256 + 0.3
        tip = Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, 1.95 + random.uniform(-0.1, 0.15)))
        trunk.append(uj.tube("Branch", uj.bezier((0, 0, 1.55), (math.cos(a) * 0.25, math.sin(a) * 0.25, 1.8), tip, 4), 0.04, 0.015, m["bark"], sides=5))
    # Root veins over the planter rim, glowing.
    veins = []
    for k in range(6):
        a = k * 1.047
        veins.append(uj.tube("Vein", uj.bezier((0, 0, 0.42), (math.cos(a) * 0.35, math.sin(a) * 0.35, 0.47), (math.cos(a) * 0.68, math.sin(a) * 0.68, 0.43), 5),
                             0.022, 0.01, m["vein"], sides=4))
    # Canopy clusters (emissive emerald).
    canopy = []
    for k in range(9):
        a = k * 0.698
        r = 0.35 + 0.25 * (k % 3) / 2
        canopy.append(uj.blob("Cluster", (math.cos(a) * r, math.sin(a) * r, 2.0 + 0.18 * math.sin(k * 1.7)), (0.32, 0.32, 0.22), m["canopy"], segs=8, rings=5))
    canopy.append(uj.blob("Crown", (0, 0, 2.2), (0.42, 0.42, 0.25), m["canopy"], segs=9, rings=5))
    return [uj.join(parts + trunk, "Trunk"), uj.join(veins, "Veins"), uj.join(canopy, "Canopy")]


# --------------------------------------------------------------- plants --

def build_plant_monstera_fluted(m):
    pot, soil = fluted_pot(m, 0.17, 0.3, m["fluted"])
    m2 = dict(m, leaf=uj.mat("MonsteraLeaf", "#2a6233", 0.45), leaf_mid=uj.mat("MonsteraLeafLight", "#3f7f3e", 0.45))
    leaves = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(7):
        t = i / 6
        yaw = i * golden
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = Vector((0, 0, soil + 0.75 - 0.35 * t)) + d * (0.08 + 0.2 * t)
        leaves.append(uj.tube("Petiole", uj.bezier((0, 0, soil), Vector((0, 0, soil + 0.5)) + d * 0.05, tip, 5), 0.01, 0.006, m["stem"], sides=4))
        leaves.append(uj.monstera_leaf("Leaf", tip, yaw, 0.3 + 0.15 * t, m2, 0.5 - 0.3 * t, 0.9 + 0.4 * t))
    return [uj.join(pot, "Pot"), uj.join(leaves, "Leaves")]


def build_plant_bonsai_ceramic(m):
    random.seed(5)
    parts = [uj.lathe("Pot", [(0.16, 0.0), (0.2, 0.02), (0.21, 0.08), (0.19, 0.09)], m["ceramic"], segs=16)]
    parts.append(uj.lathe("Moss", [(0.18, 0.085), (0.17, 0.095)], m["moss"], segs=12, top=True, bottom=False))
    trunk = uj.tube("Trunk", [(0, 0, 0.09), (0.05, 0, 0.17), (-0.03, 0.02, 0.27), (0.04, -0.01, 0.36), (0.1, 0.0, 0.4)], 0.035, 0.015, m["bark"], sides=6)
    pads = []
    for (x, y, z, s) in ((0.12, 0.0, 0.43, 0.11), (-0.06, 0.04, 0.32, 0.09), (0.02, -0.06, 0.38, 0.08), (0.18, 0.05, 0.36, 0.07)):
        pads.append(uj.blob("Pad", (x, y, z), (s, s * 0.9, s * 0.45), m["bonsai_leaf"], segs=8, rings=4))
    return [uj.join(parts + [trunk], "Pot"), uj.join(pads, "Leaves")]


def build_plant_glow_fern(m):
    pot, soil = fluted_pot(m, 0.15, 0.24, m["cream"], flutes=14)
    fronds = []
    glow = []
    for i in range(8):
        yaw = i * 0.785 + 0.2
        uj.fern_frond(fronds, (0, 0, soil), yaw, 0.42 + 0.06 * (i % 2), m, m["fern"], pitch=0.95, droop=1.4)
        # Luminous spore tips along each frond.
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        glow.append(uj.blob("Spore", tuple(Vector((0, 0, soil + 0.22)) + d * 0.25), (0.018, 0.018, 0.018), m["fern_glow"], segs=6, rings=3))
    return [uj.join(pot, "Pot"), uj.join(fronds, "Leaves"), uj.join(glow, "Glow")]


def build_plant_crystal_rose(m):
    pot, soil = fluted_pot(m, 0.12, 0.2, m["fluted"], flutes=8)
    stems = []
    glow = []
    for k, (x, y, h) in enumerate(((0.0, 0.0, 0.42), (0.05, 0.03, 0.34), (-0.05, 0.02, 0.3))):
        top = Vector((x, y, soil + h))
        stems.append(uj.tube("Stem", [(x * 0.3, y * 0.3, soil), (x * 0.7, y * 0.7, soil + h * 0.5), tuple(top)], 0.006, 0.005, m["stem"], sides=4))
        for side in (-1, 1):
            stems.append(uj.leaf("Leaf", (x * 0.6, y * 0.6, soil + h * 0.45), side * 1.4 + k, 0.07, 0.03, lambda u: math.sin(math.pi * u) ** 0.8,
                                 [m["leaf_mid"]], pitch=0.5, droop=0.6, fold=0.2, nu=4, nv=2))
        # Crystal bloom: faceted petals around a core.
        for p in range(5):
            a = p * 1.2566
            petal = uj.box("Petal", (0.035, 0.012, 0.06), tuple(top + Vector((math.cos(a) * 0.025, math.sin(a) * 0.025, 0.02))), m["crystal"],
                           rot=(0.5, 0.0, a))
            glow.append(petal)
        glow.append(uj.blob("Core", tuple(top + Vector((0, 0, 0.03))), (0.02, 0.02, 0.03), m["crystal"], segs=6, rings=3))
    return [uj.join(pot, "Pot"), uj.join(stems, "Leaves"), uj.join(glow, "Glow")]


def build_moss_wisp(m):
    """The Moss-Wisp familiar: a soft ball of moss with a glowing heart, two
    leaf wings and a sprout on top ("Glow": the heart). About 25 cm, centred
    on its origin (it flies)."""
    body = [uj.blob("Moss", (0, 0, 0), (0.1, 0.1, 0.09), m["moss"], segs=10, rings=7)]
    for side in (-1, 1):
        body.append(uj.leaf("Wing", (side * 0.07, 0, 0.03), side * 1.57, 0.12, 0.05, lambda u: math.sin(math.pi * u) ** 0.7,
                            [m["leaf_light"]], pitch=0.3, droop=0.5, fold=0.25, nu=5, nv=3))
    body.append(uj.tube("Sprout", [(0, 0, 0.08), (0.01, 0, 0.13), (0.03, 0, 0.16)], 0.006, 0.003, m["stem"], sides=4))
    body.append(uj.leaf("SproutLeaf", (0.03, 0, 0.16), 0.4, 0.05, 0.025, lambda u: math.sin(math.pi * u), [m["leaf_mid"]],
                        pitch=0.4, droop=0.4, fold=0.2, nu=4, nv=2))
    for side in (-1, 1):
        body.append(uj.blob("Eye", (side * 0.035, -0.088, 0.02), (0.012, 0.008, 0.016), uj.mat("WispEye", "#1c2a1e", 0.4), segs=6, rings=4))
    heart = uj.blob("Glow", (0, 0, 0), (0.05, 0.05, 0.05), m["fern_glow"], segs=8, rings=5)
    return [uj.join(body, "Body"), heart]


def build_crystal_resonator(m):
    """The Botanical Crystal Resonator: a runic stone pedestal with brass
    bands, a floating amethyst-and-emerald crystal cluster on top
    ("Glow": emissive, pulsed by crystal_resonator.gd as the sap fills it)
    and three small crystals round its foot. About 0.5 m wide, 1.25 m tall."""
    random.seed(7)
    stone = [uj.lathe("Pedestal", [(0.26, 0.0), (0.27, 0.06), (0.2, 0.1), (0.13, 0.16), (0.11, 0.62), (0.15, 0.7),
                                   (0.22, 0.76), (0.2, 0.8)], m["stone"], segs=12, top=True)]
    brass = [uj.ring_tube("Band", 0.125, 0.012, m["brass"], centre=(0, 0, 0.22), sides=5, segs=20),
             uj.ring_tube("Band", 0.118, 0.012, m["brass"], centre=(0, 0, 0.56), sides=5, segs=20),
             uj.ring_tube("Cradle", 0.19, 0.014, m["brass"], centre=(0, 0, 0.84), sides=5, segs=24)]
    for k in range(3):
        a = k * 2.094
        brass.append(uj.tube("Prong", [(math.cos(a) * 0.19, math.sin(a) * 0.19, 0.78), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.88),
                                       (math.cos(a) * 0.1, math.sin(a) * 0.1, 0.95)], 0.012, 0.006, m["brass"], sides=4))
    # Runes carved round the shaft: small glowing slabs.
    glow = []
    rune = uj.mat("RuneGlow", "#5a3f8a", 0.5, emit="#c59bff", strength=1.6)
    for k in range(6):
        a = k * 1.047
        glow.append(uj.box("Rune", (0.012, 0.03, 0.05), (math.cos(a) * 0.112, math.sin(a) * 0.112, 0.39), rune, rot=(0, 0, a)))
    crystal = uj.mat("ResonatorCrystal", "#b98cff", 0.08, emit="#d9b8ff", strength=1.8)
    emerald = uj.mat("ResonatorEmerald", "#6fe0b0", 0.1, emit="#7fffd0", strength=1.4)
    uj.crystal_point(glow, (0, 0, 0.9), (0, 0, 1), 0.34, 0.07, crystal)
    for k in range(5):
        a = k * 1.2566 + 0.3
        uj.crystal_point(glow, (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.9), (math.cos(a) * 0.5, math.sin(a) * 0.5, 1),
                         0.16 + random.uniform(0, 0.06), 0.035, emerald if k % 2 else crystal)
    foot = []
    for k in range(3):
        a = k * 2.094 + 0.9
        uj.crystal_point(foot, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.0), (math.cos(a) * 0.4, math.sin(a) * 0.4, 1), 0.14, 0.035, emerald)
    return [uj.join(stone, "Stone"), uj.join(brass, "Brass"), uj.join(glow + foot, "Glow")]


BUILDERS = {
    "crystal_resonator": build_crystal_resonator,
    "moss_wisp": build_moss_wisp,
    "apothecary_counter": build_apothecary_counter, "display_table_tiered": build_display_table_tiered,
    "mother_tree_hero": build_mother_tree_hero, "plant_monstera_fluted": build_plant_monstera_fluted,
    "plant_bonsai_ceramic": build_plant_bonsai_ceramic, "plant_glow_fern": build_plant_glow_fern,
    "plant_crystal_rose": build_plant_crystal_rose,
}


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate_to(obj, target):
    n = tris_of(obj)
    if n <= target or target <= 0:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    d = obj.modifiers.new("Budget", "DECIMATE")
    d.decimate_type = "COLLAPSE"
    d.ratio = max(0.05, (target - 2) / n)
    bpy.ops.object.modifier_apply(modifier=d.name)


def finish(obj):
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def export(asset_id):
    path = os.path.join(uj.MODELS, FOLDERS[asset_id], asset_id + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    detail = ", ".join("%s %d" % (o.name, tris_of(o)) for o in meshes)
    print("EXPORTED", asset_id, sum(tris_of(o) for o in meshes), "triangles (", detail, ")")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")] or list(BUILDERS)
    for asset_id in wanted:
        uj.new_scene()
        objs = BUILDERS[asset_id](M())
        total = sum(tris_of(o) for o in objs)
        for o in objs:
            if total > BUDGET:
                decimate_to(o, int(tris_of(o) * BUDGET / total))
            finish(o)
        export(asset_id)


if __name__ == "__main__":
    main()
