"""Phase 3 hero plants and artisan pots for Botanical Haven (Blender 4.2).

    blender --background --factory-startup --python tools/blender_hero_plants.py -- [<id> ...]

Ids: hero_monstera, hero_calathea, hero_lunar_fern, hanging_pothos_vine
(none = all). Each goes to assets/models/plants/<id>.glb, built with the
helpers of tools/blender_urban_jungle.py, and is:
  - split in "Pot" (pot, soil, hanger: casts shadows), "Leaves" (the
    foliage, Godot gives it shaders/stylized_foliage.gdshader and no
    shadow) and, for the lunar fern, "Glow" (the emissive vein tips);
  - UV-unwrapped (Smart UV Project);
  - vertex-coloured on "Leaves": R = wind sway weight (0 at the stem, 1 at
    the leaf tips), G = base-to-tip gradient (0 at the lowest leaf vertex,
    1 at the highest), B = 0;
  - kept under its triangle budget (Collapse decimate if needed).
Origin at the bottom centre of the pot (the hanging vine: at its hook).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402  (helpers only, its main is guarded)
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

BUDGETS = {"hero_monstera": 2400, "hero_calathea": 2200, "hero_lunar_fern": 2500, "hanging_pothos_vine": 1800}
## Most of the budget goes to the leaves: the pots are simplified first
## (their smooth turned walls lose nothing), then the leaves if still over.
POT_SHARE = {"hero_monstera": 600, "hero_calathea": 900, "hero_lunar_fern": 650, "hanging_pothos_vine": 450}


# ------------------------------------------------------------- the plants --

def build_hero_monstera(m):
    """A monstera in a beveled terracotta pot: arched, fenestrated leaves on
    long petioles, set in golden-angle tiers (inner leaves high and young,
    outer ones lower and wider)."""
    pot, soil = uj.pot_terracotta(m, r=0.2, h=0.34)
    pot = [uj.polish(o, bevel=0.006) if o.name.startswith("Pot") else o for o in pot]
    leaf_dark = uj.mat("MonsteraLeaf", "#2a6233", 0.45)
    leaf_light = uj.mat("MonsteraLeafLight", "#3f7f3e", 0.45)
    stem = uj.mat("MonsteraStem", "#4f7a3a", 0.6)
    m = dict(m, leaf=leaf_dark, leaf_mid=leaf_light, leaf_dark=leaf_dark, stem=stem)
    leaves = []
    golden = math.pi * (3 - math.sqrt(5))
    random.seed(77)
    count = 9
    for i in range(count):
        tier = i / (count - 1)
        yaw = i * golden
        reach = 0.1 + 0.22 * tier
        top = 0.85 - 0.4 * tier + random.uniform(-0.04, 0.04)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = Vector((0, 0, soil + top)) + d * reach
        leaves.append(uj.tube("Petiole", uj.bezier((0, 0, soil), Vector((0, 0, soil + top * 0.75)) + d * reach * 0.25, tip, 6), 0.011, 0.007, stem, sides=5))
        size = 0.34 + 0.2 * tier
        leaves.append(uj.monstera_leaf("Leaf", tip, yaw, size, m, 0.55 - 0.35 * tier, 0.9 + 0.5 * tier))
    return [uj.join(pot, "Pot"), uj.join(leaves, "Leaves")], (0, 0, soil)


def build_hero_calathea(m):
    """A calathea in a fluted sage-ceramic planter: broad oval leaves with
    a feathered pattern and a plum underside, tilted gently upwards."""
    sage = uj.mat("SageCeramic", "#9cb39a", 0.32)
    r, h = 0.16, 0.26
    flute = lambda a, k: 1.0 + 0.035 * abs(math.sin(a * 9)) * (1 if 0 < k < 6 else 0)
    pot = [uj.polish(uj.lathe("Pot", [(r * 0.6, 0.0), (r * 0.66, 0.012), (r * 0.9, h * 0.3), (r * 1.0, h * 0.62), (r * 0.97, h * 0.9),
                                      (r * 1.02, h * 0.96), (r * 1.0, h), (r * 0.9, h * 0.97)], sage, segs=27, wobble=flute), bevel=0.003),
           uj.lathe("Foot", [(r * 0.55, 0.0), (r * 0.6, 0.015)], sage, segs=24, bottom=False)]
    soil = h * 0.92
    pot.append(uj.soil_disc(r * 0.88, soil, m))
    dark = uj.mat("CalatheaDark", "#24503a", 0.45)
    feather = uj.mat("CalatheaFeather", "#9cc79a", 0.45)
    stem = uj.mat("CalatheaStem", "#6e5a3a", 0.6)
    oval = lambda u: max(0.05, math.sin(math.pi * u) ** 0.7)

    def pattern(u, v):
        return 1 if (abs(v) < 0.06 or (int(abs(v) * 5 + u * 3.5) % 2 == 0 and 0.18 < abs(v) < 0.82)) else 0

    leaves = []
    random.seed(53)
    for i in range(9):
        yaw = i * 2.4 + random.uniform(-0.15, 0.15)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        top = random.uniform(0.2, 0.42)
        tip = Vector((0, 0, soil + top)) + d * random.uniform(0.05, 0.11)
        leaves.append(uj.tube("Stalk", uj.bezier((0, 0, soil), Vector((0, 0, soil + top * 0.6)), tip, 5), 0.005, 0.004, stem, sides=4))
        # A subtle upward tilt: steep pitch, little droop.
        leaves.append(uj.leaf("Leaf", tip, yaw, random.uniform(0.24, 0.3), 0.11, oval, [dark, feather], pitch=random.uniform(0.9, 1.25),
                              droop=random.uniform(0.25, 0.45), fold=0.18, nu=8, nv=6, pick=pattern))
    return [uj.join(pot, "Pot"), uj.join(leaves, "Leaves")], (0, 0, soil)


def build_hero_lunar_fern(m):
    """A lunar fern in a brass-trimmed stone bowl: arching feathery fronds
    whose vein tips glow moonlight blue."""
    stone = uj.mat("BowlStone", "#8f8b82", 0.85)
    brass = m["brass"]
    r, h = 0.22, 0.17
    pot = [uj.polish(uj.lathe("Bowl", [(r * 0.5, 0.0), (r * 0.6, 0.015), (r * 0.92, h * 0.55), (r, h * 0.92), (r * 0.97, h), (r * 0.88, h * 0.95)],
                              stone, segs=32), bevel=0.004),
           uj.ring_tube("BrassRim", r * 0.985, 0.008, brass, axis="z", centre=(0, 0, h * 0.97), segs=32, sides=5),
           uj.ring_tube("BrassFoot", r * 0.58, 0.006, brass, axis="z", centre=(0, 0, 0.012), segs=24, sides=4)]
    soil = h * 0.85
    pot.append(uj.soil_disc(r * 0.86, soil, m))
    frond = uj.mat("LunarFern", "#4f9a6a", 0.5)
    glow_m = uj.mat("LunarVeinGlow", "#bfe6ff", 0.3, emit="#8fd4ff", strength=2.4)
    leaves, glow = [], []
    random.seed(91)
    n = 8
    for i in range(n):
        yaw = i * (2 * math.pi / n) + random.uniform(-0.15, 0.15)
        base = (math.cos(yaw) * 0.03, math.sin(yaw) * 0.03, soil)
        length = random.uniform(0.42, 0.58)
        uj.fern_frond(leaves, base, yaw, length, m, frond, pitch=random.uniform(0.9, 1.2), droop=random.uniform(1.2, 1.6))
        # The glowing vein tip: a small bead at the end of each frond's arch.
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        pitch, droop = 1.05, 1.4
        p = Vector(base)
        for k in range(12):
            u = k / 12
            a = pitch - droop * u * u
            p = p + (d * math.cos(a) + Vector((0, 0, math.sin(a)))) * (length / 12)
        glow.append(uj.blob("VeinTip", tuple(p), (0.012, 0.012, 0.012), glow_m, 5, 3))
        glow.append(uj.tube("Vein", [tuple(p - (d * 0.06)), tuple(p)], 0.002, 0.003, glow_m, sides=3))
    return [uj.join(pot, "Pot"), uj.join(leaves, "Leaves"), uj.join(glow, "Glow")], (0, 0, soil)


def build_hanging_pothos_vine(m):
    """A golden pothos in a macrame-wrapped brass basket for the ceiling
    beams (origin at the hook, everything below): three braided cords from
    a brass ring, knots, and five trailing vines of heart leaves."""
    brass = m["brass"]
    cord = uj.mat("MacrameCotton", "#efe4cc", 0.9)
    drop = 0.42
    r, h = 0.12, 0.14
    z = -drop
    pot = [uj.ring_tube("Hook", 0.02, 0.004, brass, axis="x", centre=(0, 0, -0.02), segs=12, sides=4),
           uj.ring_tube("Ring", 0.03, 0.005, brass, axis="z", centre=(0, 0, -0.05), segs=14, sides=4)]
    for k in range(3):
        a = 2 * math.pi * k / 3
        top = Vector((math.cos(a) * 0.025, math.sin(a) * 0.025, -0.05))
        bottom = Vector((math.cos(a) * r * 1.03, math.sin(a) * r * 1.03, z + h * 0.6))
        pot.append(uj.tube("Cord", [top, top.lerp(bottom, 0.5), bottom, Vector((math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, z - 0.005))],
                           0.004, 0.004, cord, sides=4))
        pot.append(uj.blob("Knot", tuple(top.lerp(bottom, 0.5)), (0.009, 0.009, 0.012), cord, 6, 3))
    pot.append(uj.polish(uj.lathe("Basket", [(r * 0.6, 0.0), (r * 0.8, 0.02), (r, h * 0.7), (r * 1.02, h), (r * 0.94, h * 0.97)], brass, segs=24,
                                  at=(0, 0, z)), solid=0.004))
    pot.append(uj.ring_tube("Band", r * 1.01, 0.005, cord, axis="z", centre=(0, 0, z + h * 0.5), segs=24, sides=4))
    s = uj.soil_disc(r * 0.9, h * 0.92, m)
    s.location = (0, 0, z)
    pot.append(s)
    gold = uj.mat("PothosLeaf", "#4f8f3a", 0.5)
    marble = uj.mat("PothosLeafGold", "#c9c86a", 0.5)
    stem = uj.mat("PothosStem", "#5f8a3a", 0.6)
    m = dict(m, leaf_mid=gold, leaf_light=marble, stem=stem)
    leaves = []
    rim = z + h
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        uj.vine(leaves, m, Vector((0, 0, rim)) + d * r * 0.9, d, 0.32 + 0.06 * (i % 3), 0.55 + 0.12 * (i % 2), 60 + i, leaves=5)
    for i in range(4):
        yaw = i * 2.3
        dd = Vector((math.cos(yaw), math.sin(yaw), 0))
        leaves.append(uj.heart_leaf("Leaf", Vector((0, 0, rim + 0.01)) + dd * 0.04, yaw - math.pi / 2, 0.1, m, 0.7, 0.8))
    return [uj.join(pot, "Pot"), uj.join(leaves, "Leaves")], (0, 0, rim)


BUILDERS = {
    "hero_monstera": build_hero_monstera,
    "hero_calathea": build_hero_calathea,
    "hero_lunar_fern": build_hero_lunar_fern,
    "hanging_pothos_vine": build_hanging_pothos_vine,
}


# --------------------------------------------------------- the pipeline --

def unwrap(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def wind_colours(obj, stem_base):
    """R = sway weight (0 at the stem base, 1 at the farthest tip), G =
    base-to-tip gradient (height), B = 0; per vertex (point domain)."""
    me = obj.data
    base = Vector(stem_base)
    world = obj.matrix_world
    points = [world @ v.co for v in me.vertices]
    if not points:
        return
    reach = max((p - base).length for p in points) or 1.0
    zs = [p.z for p in points]
    z0, z1 = min(zs), max(zs)
    hanging = z0 < base.z - 0.1 and abs(z0 - base.z) > abs(z1 - base.z)
    span = (z1 - z0) or 1.0
    layer = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    for i, p in enumerate(points):
        sway = min(1.0, (p - base).length / reach)
        # Base-to-tip: upwards for a standing plant, downwards for a hanging vine.
        grad = (base.z - p.z) / max(1e-4, base.z - z0) if hanging else (p.z - z0) / span
        layer.data[i].color = (sway, max(0.0, min(1.0, grad)), 0.0, 1.0)
    me.color_attributes.active_color = layer


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate_to(obj, target):
    """A Collapse decimate bringing `obj` to about `target` triangles."""
    n = tris_of(obj)
    if n <= target:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    d = obj.modifiers.new("Budget", "DECIMATE")
    d.decimate_type = "COLLAPSE"
    d.ratio = max(0.05, (target - 2) / n)
    bpy.ops.object.modifier_apply(modifier=d.name)


def export(asset_id):
    path = os.path.join(uj.MODELS, "plants", asset_id + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT",
               "export_colors": True, "export_vertex_color": "ACTIVE", "export_all_vertex_colors": False}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    detail = ", ".join("%s %d" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in meshes)
    print("EXPORTED", asset_id, tris, "triangles (", detail, ")", os.path.getsize(path) // 1024, "KB")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")] or list(BUILDERS)
    for asset_id in wanted:
        uj.new_scene()
        objs, stem_base = BUILDERS[asset_id](uj.M())
        meshes = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}
        if "Pot" in meshes:
            decimate_to(meshes["Pot"], POT_SHARE[asset_id])
        others = sum(tris_of(o) for name, o in meshes.items() if name != "Leaves")
        if "Leaves" in meshes:
            decimate_to(meshes["Leaves"], BUDGETS[asset_id] - others)
        for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
            unwrap(o)
        for o in objs:
            if o.name == "Leaves":
                wind_colours(o, stem_base)
        export(asset_id)


if __name__ == "__main__":
    main()
