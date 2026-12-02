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

# Sculpted heads (about 3,500 triangles each) on a light body.
BUDGET = 6000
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


# ------------------------------------------------------------ the head ---
# Pixar / Ghibli / Sandrock inspired: a soft pear-shaped skull with round
# cheeks, a gentle jaw, recessed eye sockets, a small nose with a bridge,
# and a painted skin texture (shading and rosy cheeks, white-based so the
# game tints it with each person's skin tone: material "SkinFace").

HEAD_RADII = (0.15, 0.162, 0.155)
EYE_DIRS = [(-0.36, 0.13, 0.92), (0.36, 0.13, 0.92)]


def _unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / n for c in v)


def _gauss(sx, sy, sz, centre, sigma):
    c = _unit(centre)
    d2 = (sx - c[0]) ** 2 + (sy - c[1]) ** 2 + (sz - c[2]) ** 2
    return math.exp(-d2 / (2.0 * sigma * sigma))


def _smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def _uv_mapping(obj):
    """How the sphere's UVs follow longitude / latitude (sign and offset)."""
    me = obj.data
    uv = me.uv_layers.active.data
    samples = []
    for loop in me.loops:
        co = me.vertices[loop.vertex_index].co
        n = co.length or 1.0
        if abs(co.z / n) > 0.85:
            continue
        lon = (math.atan2(co.y, co.x) / (2 * math.pi)) % 1.0
        lat = (math.asin(max(-1.0, min(1.0, co.z / n))) + math.pi / 2) / math.pi
        samples.append((uv[loop.index].uv.x, uv[loop.index].uv.y, lon, lat))
    best = None
    for sgn in (1.0, -1.0):
        ang = [2 * math.pi * ((u - sgn * lo) % 1.0) for u, v, lo, la in samples]
        c = math.atan2(sum(math.sin(a) for a in ang), sum(math.cos(a) for a in ang)) / (2 * math.pi) % 1.0
        err = sum(min(abs((u - sgn * lo - c) % 1.0), 1 - abs((u - sgn * lo - c) % 1.0)) for u, v, lo, la in samples)
        if best is None or err < best[0]:
            best = (err, sgn, c)
    corr = sum((v - 0.5) * (la - 0.5) for u, v, lo, la in samples)
    return best[1], best[2], (1.0 if corr >= 0 else -1.0)


def _skin_colour(gx, gy, gz):
    """White-based painted skin at a direction on the head (Godot axes)."""
    r = g = b = 1.0
    shade = 1.0
    shade *= 1.0 - 0.2 * _smooth(-0.55, -0.92, gy)                     # under the chin
    for ex, ey, ez in EYE_DIRS:
        shade *= 1.0 - 0.07 * _gauss(gx, gy, gz, (ex, ey + 0.13, ez), 0.12)   # under the brow arch
        shade *= 1.0 - 0.06 * _gauss(gx, gy, gz, (ex, ey, ez), 0.1)            # eye socket
    shade *= 1.0 - 0.05 * _smooth(0.0, -0.6, gz)                         # sides and back
    blush = 0.0
    for side in (-1, 1):
        blush += 0.55 * _gauss(gx, gy, gz, (side * 0.5, -0.2, 0.84), 0.16)  # cheeks
    blush += 0.4 * _gauss(gx, gy, gz, (0.0, -0.1, 1.0), 0.08)              # nose tip
    blush += 0.3 * _gauss(gx, gy, gz, (0.0, -0.45, 0.89), 0.1)             # round the lips
    blush = min(blush, 0.75)
    r = shade * (1.0 - blush * 0.0)
    g = shade * (1.0 - blush * 0.24) * 0.985
    b = shade * (1.0 - blush * 0.26) * 0.972
    return r, g, b


def skin_texture(obj, size=1024):
    """The painted face texture, in the sphere's UV layout (numpy)."""
    import numpy as np
    sgn, off, sv = _uv_mapping(obj)
    u = (np.arange(size) + 0.5) / size
    U, V = np.meshgrid(u, u)
    lon = ((sgn * (U - off)) % 1.0) * 2 * np.pi
    latn = V if sv > 0 else 1.0 - V
    lat = latn * np.pi - np.pi / 2
    bx, by, bz = np.cos(lat) * np.cos(lon), np.cos(lat) * np.sin(lon), np.sin(lat)
    gx, gy, gz = bx, bz, -by

    def gauss(c, sigma):
        cx, cy, cz = _unit(c)
        return np.exp(-((gx - cx) ** 2 + (gy - cy) ** 2 + (gz - cz) ** 2) / (2 * sigma * sigma))

    def smooth(a, b_, x):
        t = np.clip((x - a) / (b_ - a), 0, 1)
        return t * t * (3 - 2 * t)

    shade = 1.0 - 0.2 * smooth(-0.55, -0.92, gy)
    for ex, ey, ez in EYE_DIRS:
        shade = shade * (1.0 - 0.07 * gauss((ex, ey + 0.13, ez), 0.12)) * (1.0 - 0.06 * gauss((ex, ey, ez), 0.1))
    shade = shade * (1.0 - 0.05 * smooth(0.0, -0.6, gz))
    blush = 0.55 * gauss((-0.5, -0.2, 0.84), 0.16) + 0.55 * gauss((0.5, -0.2, 0.84), 0.16)
    blush = blush + 0.4 * gauss((0.0, -0.1, 1.0), 0.08) + 0.3 * gauss((0.0, -0.45, 0.89), 0.1)
    blush = np.minimum(blush, 0.75)
    # A faint mottled warmth, so the skin is never one flat colour.
    rng = np.random.default_rng(7)
    grain = 1.0 + (rng.random((size, size)) - 0.5) * 0.02
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., 0] = np.clip(shade * grain, 0, 1)
    rgba[..., 1] = np.clip(shade * (1.0 - blush * 0.24) * 0.985 * grain, 0, 1)
    rgba[..., 2] = np.clip(shade * (1.0 - blush * 0.26) * 0.972 * grain, 0, 1)
    img = bpy.data.images.new("SkinFacePaint", size, size, alpha=False)
    img.pixels.foreach_set(rgba.ravel())
    img.file_format = "PNG"
    img.pack()
    return img


def sculpted_skull(m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=12, radius=1.0, location=(0, 0, 0))
    obj = bpy.context.active_object
    obj.name = "Skull"
    img = skin_texture(obj)
    sub = obj.modifiers.new("Soft", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    bpy.ops.object.modifier_apply(modifier=sub.name)
    rx, ry, rz = HEAD_RADII
    for v in obj.data.vertices:
        n = v.co.length or 1.0
        # Blender (x, y, z) -> Godot direction (x, z, -y).
        sx, sy, sz = v.co.x / n, v.co.z / n, -v.co.y / n
        px, py, pz = sx * rx, sy * ry, sz * rz
        jaw = _smooth(-0.2, -1.0, sy)                                      # a gentle jaw
        px *= 1.0 - 0.22 * jaw
        pz *= 1.0 - 0.08 * jaw
        chin = _gauss(sx, sy, sz, (0, -0.85, 0.5), 0.25)
        pz += 0.012 * chin
        py -= 0.005 * chin
        if sz < 0.0:                                                         # rounder back of the skull
            k = 1.0 + 0.05 * _smooth(0.1, 0.8, sy)
            pz *= k
        push = 0.0
        for side in (-1, 1):
            push += 0.009 * _gauss(sx, sy, sz, (side * 0.55, -0.25, 0.75), 0.24)    # round cheeks
            push -= 0.012 * _gauss(sx, sy, sz, EYE_DIRS[0 if side < 0 else 1], 0.15)  # eye sockets
            push += 0.004 * _gauss(sx, sy, sz, (side * 0.33, 0.32, 0.88), 0.17)     # brow ridge
        px += sx * push
        py += sy * push
        pz += sz * push
        # The nose: a soft bridge and a rounded tip.
        bridge = math.exp(-((sx / 0.09) ** 2 + ((sy - 0.0) / 0.2) ** 2) / 2.0) if sz > 0.6 else 0.0
        tip = _gauss(sx, sy, sz, (0, -0.12, 0.99), 0.11)
        pz += 0.008 * bridge + 0.022 * tip
        py += 0.004 * tip
        # Godot point -> Blender, centred on the head pivot.
        v.co = Vector((px, -pz, py))
    for poly in obj.data.polygons:
        poly.use_smooth = True
    face = uj.mat("SkinFace", "#ffffff", 0.68)
    bsdf = next(n for n in face.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    tex = face.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    face.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    obj.data.materials.clear()
    obj.data.materials.append(face)
    obj.location = G(0, 1.48, 0)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    return obj


def lock(name, root, mid, tip, r0, r1, material):
    """A sculpted lock of hair: a tapered curl through three points."""
    return uj.tube(name, uj.bezier(G(*root), G(*mid), G(*tip), 5), r0, r1, material, sides=6, cap=True)


def hair_locks(m, style):
    parts = []
    if style["hat"] != "hood":
        # Bangs over the forehead, parted a little off centre.
        for x in (-0.085, -0.04, 0.005, 0.05, 0.092):
            parts.append(lock("Bang", (x * 0.5, 1.645, 0.03), (x, 1.61, 0.14), (x * 1.12, 1.552 - abs(x) * 0.25, 0.158),
                              0.034, 0.017, m["hair"]))
        # Sideburns at the temples.
        for side in (-1, 1):
            parts.append(lock("Sideburn", (side * 0.125, 1.57, 0.03), (side * 0.152, 1.5, 0.055), (side * 0.146, 1.43, 0.07),
                              0.022, 0.005, m["hair"]))
    # Volume round the back of the head.
    for x in (-0.11, -0.04, 0.04, 0.11):
        parts.append(lock("BackLock", (x * 0.6, 1.66, -0.04), (x * 1.15, 1.56, -0.15), (x * 1.2, 1.42, -0.14),
                          0.036, 0.01, m["hair"]))
    return parts


def head(m, style):
    parts = [sculpted_skull(m)]
    for side in (-1, 1):
        # Sculpted ears: a flattened shell with a rim, tilted back a little.
        parts.append(ball("Ear", G(side * 0.146, 1.47, -0.008), (0.018, 0.036, 0.028), m["skin"], segs=10, rings=7))
        parts.append(uj.tube("EarRim", [G(side * 0.158, 1.448, -0.004), G(side * 0.163, 1.49, -0.012), G(side * 0.156, 1.506, -0.03)],
                             0.006, 0.004, m["skin"], sides=5))
    # Hair cap, sculpted locks, then the archetype's hair and hat.
    parts.append(ball("HairCap", G(0, 1.53, -0.018), (0.158, 0.155, 0.14), m["hair"], segs=20, rings=10))
    parts += hair_locks(m, style)
    hair = style["hair_style"]
    if hair == "bun":
        parts.append(ball("Bun", G(0, 1.64, -0.09), (0.07, 0.07, 0.07), m["hair"], segs=16, rings=10))
    elif hair == "long":
        parts.append(ball("Long", G(0, 1.38, -0.08), (0.15, 0.06, 0.2), m["hair"], segs=18, rings=10))
    elif hair == "fringe":
        pass  # the bangs (hair_locks) make the fringe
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
        if o.name != "Head":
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
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT",
               "export_image_format": "AUTO"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    print("EXPORTED", asset_id, sum(tris_of(o) for o in meshes), "triangles (", ", ".join("%s %d" % (o.name, tris_of(o)) for o in meshes), ")")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for asset_id in [a for a in args if not a.startswith("--")] or list(STYLES):
        build(asset_id)
