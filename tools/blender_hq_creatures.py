"""High-detail creature patients, built with tools/hq_kit.py (subdivided
cages, sculpted heads, baked procedural PBR: scales, fur, feathers,
crystal). Run from the project root:

    blender --background --factory-startup --python tools/blender_hq_creatures.py

  creature_ember_gecko   chubby gecko in scaled orange skin, a belly of
                         bigger cream scales, a soft spine ridge, toe pads
                         and ivory claws, a smooth tapering tail carrying a
                         glowing flame
  creature_owl_cat       round owl-cat in soft fur, rows of chest feathers,
                         owl facial disc, golden eyes, cat ears, layered
                         feather wings, translucent amethyst horns, fluffy tail

Both: sculpted heads (eye sockets, brow, snout), the characters' layered
eyes (white, iris, pupil, catchlights) under real eyelids, lips, blush;
shape keys Sick (worried face, closing lids, drooping tail, ears, wings,
smaller flame) and Healed_Happy (smile, perky tail, ears, wings, bigger
flame); rig with Idle and Jump actions. Saved in assets/models/creatures/
(models.json scales them to the counter).
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import hq_kit as K  # noqa: E402
import blender_hq_characters as hc  # noqa: E402
import blender_creatures as cr  # noqa: E402

OUT = os.path.join(os.getcwd(), "assets", "models", "creatures")
BODY = {}


def set_head(center, rx, ry, rz):
    hc.HEAD_C = Vector(center)
    hc.RX, hc.RY, hc.RZ = rx, ry, rz


def face_mats(iris, iris2, skin_mat):
    return {
        "skin": skin_mat,
        "blush": K.pbr("Blush", "skin", c1=(0.98, 0.58, 0.6), c2=(0.95, 0.5, 0.55), sss=0.3, tex=256),
        "lips": K.pbr("Lips", "skin", c1=(0.62, 0.3, 0.3), c2=(0.52, 0.24, 0.25), sss=0.2, tex=256),
        "mouth_in": K.pbr("MouthInside", "smooth", c1=(0.42, 0.12, 0.15), c2=(0.3, 0.08, 0.1), rough=0.5, tex=256),
        "white": K.pbr("EyeWhite", "smooth", c1=(0.98, 0.97, 0.95), c2=(0.93, 0.9, 0.9), rough=0.1, tex=256),
        "iris": K.pbr("EyeIris", "iris", c1=iris, c2=iris2, tex=256),
        "pupil": K.pbr("EyePupil", "smooth", c1=(0.05, 0.03, 0.04), c2=(0.02, 0.01, 0.02), rough=0.04, tex=256),
        "catch": K.flat("Catchlight", (1, 1, 1), 0.2, (1, 1, 1), 1.6),
        "lash": K.pbr("Lash", "hair", c1=(0.15, 0.07, 0.06), c2=(0.08, 0.04, 0.03), tex=256),
        "brow": K.pbr("Brow", "hair", c1=(0.35, 0.18, 0.12), c2=(0.22, 0.1, 0.07), tex=256),
    }


def body_tag(obj, *groups):
    for g in groups:
        K.tag(obj, g)
    return obj


# ================================================================= gecko ====

def build_gecko():
    skin = K.pbr("Skin", "scales", c1=(0.97, 0.52, 0.28), c2=(0.78, 0.32, 0.18), scale=26, sss=0.2)
    belly = K.pbr("Belly", "scales", c1=(0.99, 0.88, 0.64), c2=(0.9, 0.74, 0.5), scale=12, sss=0.2)
    spots = K.pbr("Spots", "scales", c1=(0.82, 0.26, 0.2), c2=(0.6, 0.16, 0.12), scale=30)
    claw = K.pbr("Claw", "smooth", c1=(0.98, 0.94, 0.84), c2=(0.88, 0.82, 0.7), rough=0.3, tex=256)
    flame = K.pbr("Flame", "glow", c1=(1.0, 0.55, 0.12), c2=(1.0, 0.3, 0.05), glow=4.0, tex=256)
    core = K.pbr("FlameCore", "glow", c1=(1.0, 0.95, 0.55), c2=(1.0, 0.8, 0.3), glow=5.0, tex=256)
    hx, hy, hz = 0.17, 0.15, 0.14
    set_head((0, -0.27, 0.25), hx, hy, hz)
    head = K.finish(K.blob("Head", hc.HEAD_C, (hx, hy, hz), 12, 8), skin, "Head", uv=0.12)
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.08, 0.035)[0], 0.055, -0.014))
        strokes.append((hc.head_point(side * 0.085, 0.09)[0], 0.045, 0.01))
        strokes.append((hc.head_point(side * 0.025, -0.035)[0], 0.012, -0.006))  # nostrils
    strokes.append((hc.head_point(0, -0.05)[0], 0.06, 0.012))                    # snout
    K.sculpt(head, strokes)
    m = face_mats((0.95, 0.62, 0.2), (0.6, 0.32, 0.08), skin)
    c = {"eye_w": 0.05, "eye_h": 0.058, "brow_w": 0.0, "mouth_w": 0.032, "ex": 0.088, "ez": 0.02}
    _face(c, m, brows=False, mouth_dz=-0.075)
    K.finish(K.blob("Neck", (0, -0.15, 0.2), (0.12, 0.1, 0.1), 10, 6), skin, "Head", uv=0.12)
    K.finish(K.blob("Body", (0, 0.03, 0.15), (0.16, 0.24, 0.13), 12, 8), skin, "Body", uv=0.12)
    K.finish(K.blob("Belly", (0, 0.0, 0.088), (0.13, 0.21, 0.065), 10, 6), belly, "Body", uv=0.12)
    for x, y in ((0.0, -0.06), (0.07, 0.04), (-0.07, 0.02), (0.02, 0.13), (-0.05, 0.16), (0.06, 0.2)):
        z = 0.15 + 0.13 * math.sqrt(max(0.0, 1 - (x / 0.16) ** 2 - ((y - 0.03) / 0.24) ** 2))
        K.finish(K.blob("Spot", (x, y, z - 0.006), (0.03, 0.03, 0.012), 8, 4), spots, "Body", uv=0.12)
    for k in range(7):                                                      # spine ridge
        y = -0.12 + k * 0.06
        z = 0.15 + 0.13 * math.sqrt(max(0.0, 1 - ((y - 0.03) / 0.24) ** 2)) - 0.005
        K.finish(K.lathe("Ridge", [(0.016, 0.0), (0.009, 0.018), (0.002, 0.03)], 6, center=(0, y, z)), spots, "Body", uv=0.12)
    for sx in (-1, 1):
        for sy in (-0.12, 0.14):
            hip = Vector((sx * 0.11, sy, 0.12))
            knee = Vector((sx * 0.19, sy - 0.01, 0.1))
            foot = Vector((sx * 0.2, sy - 0.03, 0.025))
            K.finish(K.tube("Leg", K.curve(hip, knee, foot, 5), [0.07, 0.065, 0.055, 0.05, 0.05], sides=6), skin, "Body", uv=0.12)
            K.finish(K.blob("Foot", foot + Vector((0, -0.01, -0.005)), (0.05, 0.05, 0.02), 8, 4), skin, "Body", uv=0.12)
            for k in (-1, 0, 1):
                toe = foot + Vector((k * 0.026, -0.05, -0.008))
                K.finish(K.blob("ToePad", toe, (0.014, 0.014, 0.011), 6, 4), belly, "Body", uv=0.12)
                K.finish(K.lathe("Claw", [(0.006, 0.0), (0.004, 0.012), (0.001, 0.02)], 6,
                                 matrix=Matrix.Translation(toe + Vector((0, -0.01, 0))) @ Matrix.Rotation(-1.4, 4, "X")), claw, "Body", uv=0.1)
    # One smooth tapering tail, curling up to the flame.
    pts = [Vector((0, 0.22 + 0.34 * t - 0.06 * t ** 3, 0.12 + 0.22 * t * t)) for t in (k / 7 for k in range(8))]
    widths = [0.15 * (1 - 0.68 * t) for t in (k / 7 for k in range(8))]
    body_tag(K.finish(K.tube("Tail", pts, widths, sides=8), skin, "Tail", uv=0.12), "B_Tail")
    tip = pts[-1] + Vector((0, 0.0, 0.02))
    body_tag(K.finish(K.lathe("Flame", [(0.002, 0.0), (0.045, 0.03), (0.05, 0.06), (0.03, 0.11), (0.002, 0.15)], 10, center=tip), flame, "Tail",
                      uv=0.1), "B_Tail", "B_Flame")
    body_tag(K.finish(K.lathe("FlameCore", [(0.002, 0.005), (0.025, 0.03), (0.022, 0.07), (0.002, 0.1)], 8, center=tip + Vector((0, -0.01, 0))),
                      core, "Tail", uv=0.1), "B_Tail", "B_Flame")
    BODY.update({
        "B_Tail": {"pivot": Vector((0, 0.22, 0.12)), "Sick": {"rot": ("X", -0.55)}, "Healed_Happy": {"rot": ("X", 0.3)}},
        "B_Flame": {"pivot": tip, "Sick": {"scale": 0.55}, "Healed_Happy": {"scale": 1.35}},
    })
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.03, 0.1), "Root"), ("Head", (0, -0.18, 0.2), "Body"), ("Tail", (0, 0.22, 0.12), "Body")]


def _face(c, mats, brows=True, mouth_dz=-0.1):
    """The characters' face kit on a creature head (positions scaled to it)."""
    saved = hc.head_point

    def scaled(x, dz, out=0.0):
        return saved(x * hc.RX / 0.215, dz * hc.RZ / 0.2 if dz > -0.09 else mouth_dz * hc.RZ / 0.2 + (dz + 0.105) * 0.6, out)
    hc.head_point = scaled
    try:
        if not brows:
            c = dict(c, brow_w=0.001)
        hc.build_face(c, mats)
    finally:
        hc.head_point = saved


# ================================================================ owl-cat ====

def build_owl_cat():
    fur = K.pbr("Fur", "fur", c1=(0.62, 0.57, 0.75), c2=(0.45, 0.4, 0.58), sss=0.1)
    chest = K.pbr("Chest", "feather", c1=(0.94, 0.9, 0.96), c2=(0.78, 0.72, 0.84))
    disc = K.pbr("Disc", "fur", c1=(0.86, 0.82, 0.93), c2=(0.72, 0.68, 0.82), strands=120)
    feather = K.pbr("Feather", "feather", c1=(0.48, 0.38, 0.66), c2=(0.3, 0.22, 0.44))
    tip = K.pbr("FeatherTip", "feather", c1=(0.97, 0.92, 0.84), c2=(0.84, 0.78, 0.7))
    beak = K.pbr("Beak", "smooth", c1=(0.98, 0.68, 0.3), c2=(0.86, 0.5, 0.2), rough=0.3, tex=256)
    inner = K.pbr("InnerEar", "skin", c1=(0.98, 0.72, 0.76), c2=(0.9, 0.6, 0.66), sss=0.3, tex=256)
    claw = K.pbr("Claw", "smooth", c1=(0.98, 0.78, 0.42), c2=(0.85, 0.6, 0.28), rough=0.3, tex=256)
    amethyst = K.pbr("Crystal", "crystal", c1=(0.82, 0.6, 1.0), c2=(0.5, 0.3, 0.85), glow=1.2, alpha=0.75, tex=256)
    K.finish(K.blob("Body", (0, 0.02, 0.25), (0.2, 0.18, 0.23), 12, 8), fur, "Body", uv=0.15)
    for row in range(4):
        count = 5 - (row % 2)
        for k in range(count):
            x = (k - (count - 1) / 2) * 0.05
            z = 0.36 - row * 0.055
            y = -0.17 + row * 0.006 + abs(x) * 0.5
            top = Vector((x, y, z + 0.035))
            bottom = Vector((x, y - 0.012, z - 0.035))
            K.finish(K.tube("ChestFeather", K.curve(top, (top + bottom) * 0.5 + Vector((0, -0.012, 0)), bottom, 4), [0.05, 0.06, 0.05, 0.02],
                            [0.012] * 4, sides=6), chest, "Body", uv=0.1)
    hx, hy, hz = 0.2, 0.18, 0.18
    set_head((0, -0.02, 0.56), hx, hy, hz)
    head = K.finish(K.blob("Head", hc.HEAD_C, (hx, hy, hz), 12, 8), fur, "Head", uv=0.15)
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.075, 0.0)[0], 0.07, -0.014))
        strokes.append((hc.head_point(side * 0.08, 0.08)[0], 0.05, 0.01))
    K.sculpt(head, strokes)
    for side in (-1, 1):
        p, n = hc.head_point(side * 0.075, 0.0, -0.004)
        ax, az = hc.frame(n)
        K.finish(K.blob("Disc", p, (0.082, 0.014, 0.086), 10, 6, (ax, -n, az)), disc, "Head", uv=0.1)
    m = face_mats((1.0, 0.78, 0.2), (0.75, 0.45, 0.06), fur)
    m["brow"] = K.pbr("FeatherBrow", "feather", c1=(0.44, 0.34, 0.6), c2=(0.3, 0.22, 0.44), tex=256)
    c = {"eye_w": 0.054, "eye_h": 0.06, "brow_w": 0.016, "mouth_w": 0.02, "ex": 0.078, "ez": 0.0}
    _face(c, m, mouth_dz=-0.085)
    p, n = hc.head_point(0, -0.04, 0.0)
    K.finish(K.lathe("Beak", [(0.018, 0.0), (0.014, 0.014), (0.003, 0.03)], 8,
                     matrix=Matrix.Translation(p) @ Vector((0, 0, 1)).rotation_difference(n + Vector((0, 0, -0.35))).to_matrix().to_4x4()),
             beak, "Head", uv=0.1)
    for side, tag in ((1, "L"), (-1, "R")):
        base, normal = hc.head_dir(side * 42, 52, -0.02)
        direction = (normal + Vector((side * 0.15, 0, 0.35))).normalized()
        rot = Vector((0, 0, 1)).rotation_difference(direction).to_matrix().to_4x4()
        body_tag(K.finish(K.lathe("Ear" + tag, [(0.065, 0.0), (0.045, 0.06), (0.004, 0.13)], 8, matrix=Matrix.Translation(base) @ rot), fur, "Head",
                          uv=0.12), "B_Ear" + tag)
        body_tag(K.finish(K.lathe("InnerEar" + tag, [(0.04, 0.0), (0.026, 0.04), (0.003, 0.09)], 8,
                                  matrix=Matrix.Translation(base + direction * 0.012 + Vector((0, -0.02, 0))) @ rot), inner, "Head", uv=0.1),
                 "B_Ear" + tag)
        BODY["B_Ear" + tag] = {"pivot": base.copy(), "Sick": {"rot": (Vector((0, 1, 0)), side * 0.55), "offset": Vector((0, 0, -0.01))},
                               "Healed_Happy": {"rot": (Vector((0, 1, 0)), -side * 0.12), "offset": Vector((0, 0, 0.01))}}
        hbase, hnormal = hc.head_dir(side * 16, 66, -0.01)
        for size, offset, tilt in ((1.0, Vector(), 0.25), (0.5, Vector((side * 0.035, 0.02, -0.01)), 0.7)):
            d = (hnormal + Vector((side * tilt, 0.1, 0.4))).normalized()
            rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
            K.finish(K.lathe("Horn", [(0.028 * size, 0.0), (0.028 * size, 0.09 * size), (0.002, 0.15 * size)], 6,
                             matrix=Matrix.Translation(hbase + offset) @ rot), amethyst, "Head", style="hard", bevel=0.003, planar=False, uv=0.1)
    # Wings: layered feathers, tipped cream.
    for side, tag in ((1, "L"), (-1, "R")):
        shoulder = Vector((side * 0.17, 0.04, 0.36))
        for k in range(6):
            a = 0.2 + k * 0.19
            d = Vector((side * math.sin(a) * 0.55, 0.25 + k * 0.05, -math.cos(a))).normalized()
            length = 0.2 + k * 0.022
            start = shoulder + Vector((side * 0.015, 0, 0))
            end = start + d * length
            mid = (start + end) * 0.5 + Vector((side * 0.03, 0, 0))
            body_tag(K.finish(K.tube("Feather", K.curve(start, mid, end, 5), [0.05, 0.075, 0.07, 0.05, 0.02], [0.016] * 5, sides=6, up=(side, 0, 0)),
                              feather, "Wing." + tag, uv=0.1), "B_Wing" + tag)
            body_tag(K.finish(K.blob("FeatherTip", end - d * 0.03 + Vector((side * 0.008, 0, 0)), (0.03, 0.04, 0.012), 8, 4,
                                     (d.cross(Vector((side, 0, 0))).normalized(), d, Vector((side, 0, 0)))), tip, "Wing." + tag, uv=0.1),
                     "B_Wing" + tag)
        BODY["B_Wing" + tag] = {"pivot": shoulder, "Sick": {"rot": (Vector((0, 1, 0)), side * 0.3)},
                                "Healed_Happy": {"rot": (Vector((0, 1, 0)), -side * 0.45)}}
    pts = [Vector((0.08 * math.sin(t * 2.2), 0.2 + 0.12 * t, 0.12 + 0.3 * t * t)) for t in (k / 6 for k in range(7))]
    body_tag(K.finish(K.tube("Tail", pts, [0.09, 0.09, 0.085, 0.08, 0.075, 0.07, 0.04], sides=8), fur, "Tail", uv=0.12), "B_Tail")
    body_tag(K.finish(K.blob("TailTip", pts[-1], (0.04, 0.04, 0.05), 8, 6), tip, "Tail", uv=0.1), "B_Tail")
    BODY["B_Tail"] = {"pivot": Vector((0, 0.2, 0.12)), "Sick": {"rot": ("X", -0.5)}, "Healed_Happy": {"rot": ("X", 0.25)}}
    for side in (-1, 1):
        K.finish(K.blob("Foot", (side * 0.08, -0.08, 0.025), (0.05, 0.05, 0.028), 8, 6), claw, "Body", uv=0.1)
        for k in (-1, 0, 1):
            toe = Vector((side * 0.08 + k * 0.025, -0.12, 0.02))
            K.finish(K.lathe("Talon", [(0.009, 0.0), (0.006, 0.016), (0.001, 0.03)], 6,
                             matrix=Matrix.Translation(toe) @ Matrix.Rotation(-1.3, 4, "X") @ Matrix.Rotation(k * 0.25, 4, "Y")), claw, "Body", uv=0.1)
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.02, 0.12), "Root"), ("Head", (0, -0.02, 0.42), "Body"),
            ("Tail", (0, 0.2, 0.12), "Body"), ("Wing.L", (0.17, 0.04, 0.36), "Body"), ("Wing.R", (-0.17, 0.04, 0.36), "Body")]


# =============================================================== gecko HQ ====

def build_gecko_hq():
    """The clinic's signature patient, pocket-sized: one smooth body that
    flows from the neck into a curling tail, a big round head with large
    glossy eyes, short tucked legs with bulbous gecko toe pads, fine scales,
    a flame on the tail tip."""
    skin = K.pbr("Skin", "scales", c1=(0.98, 0.55, 0.3), c2=(0.86, 0.38, 0.2), scale=44, sss=0.25, bump=0.25)
    belly = K.pbr("Belly", "scales", c1=(1.0, 0.9, 0.68), c2=(0.94, 0.78, 0.55), scale=20, sss=0.25, bump=0.2)
    spots = K.pbr("Spots", "scales", c1=(0.9, 0.32, 0.2), c2=(0.7, 0.2, 0.13), scale=44, bump=0.2)
    pads = K.pbr("ToePads", "skin", c1=(1.0, 0.8, 0.62), c2=(0.95, 0.7, 0.55), sss=0.3, tex=256)
    flame = K.pbr("Flame", "glow", c1=(1.0, 0.6, 0.15), c2=(1.0, 0.32, 0.06), glow=4.0, tex=256)
    core = K.pbr("FlameCore", "glow", c1=(1.0, 0.96, 0.6), c2=(1.0, 0.82, 0.32), glow=5.0, tex=256)
    hx, hy, hz = 0.19, 0.17, 0.16
    set_head((0, -0.25, 0.28), hx, hy, hz)
    head = K.finish(K.blob("Head", hc.HEAD_C, (hx, hy, hz), 14, 8), skin, "Head", uv=0.1)
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.085, 0.04)[0], 0.06, -0.012))   # eye sockets
        strokes.append((hc.head_point(side * 0.09, 0.1)[0], 0.05, 0.012))     # brow bumps
        strokes.append((hc.head_point(side * 0.03, -0.045)[0], 0.012, -0.007))  # nostrils
        strokes.append((hc.head_point(side * 0.12, -0.07)[0], 0.06, 0.01))    # cheeks
    strokes.append((hc.head_point(0, -0.06)[0], 0.07, 0.014))                 # snout
    K.sculpt(head, strokes)
    m = face_mats((0.95, 0.66, 0.18), (0.6, 0.34, 0.06), skin)
    m["lips"] = K.pbr("Lips", "skin", c1=(0.62, 0.28, 0.2), c2=(0.5, 0.2, 0.15), sss=0.2, tex=256)
    c = {"eye_w": 0.055, "eye_h": 0.064, "brow_w": 0.0, "mouth_w": 0.04, "ex": 0.088, "ez": 0.025, "smile": 0.01}
    _face(c, m, brows=False, mouth_dz=-0.085)
    # One body from the neck to the tail tip, round and plump in the middle.
    spine = [Vector((0, -0.13, 0.2)), Vector((0, -0.04, 0.17)), Vector((0, 0.06, 0.155)), Vector((0, 0.16, 0.14)),
             Vector((0, 0.26, 0.13)), Vector((0, 0.36, 0.15)), Vector((0, 0.43, 0.21)), Vector((0, 0.46, 0.29)), Vector((0, 0.44, 0.35))]
    widths = [0.2, 0.3, 0.32, 0.28, 0.18, 0.12, 0.09, 0.07, 0.05]
    heights = [0.18, 0.24, 0.25, 0.22, 0.15, 0.1, 0.08, 0.06, 0.045]
    K.finish(K.tube("Body", spine[:6], widths[:6], heights[:6], sides=10, up=(0, 0, 1)), skin, "Body", uv=0.1)
    tail_part = K.finish(K.tube("TailTip", spine[4:], widths[4:], heights[4:], sides=10, up=(0, 0, 1)), skin, "Tail", uv=0.1)
    K.tag(tail_part, "B_Tail")
    K.finish(K.tube("Belly", [Vector((0, -0.08, 0.09)), Vector((0, 0.05, 0.065)), Vector((0, 0.17, 0.075))], [0.22, 0.25, 0.18], [0.07, 0.08, 0.06],
                    sides=8), belly, "Body", uv=0.1)
    for x, y in ((0.0, -0.05), (0.07, 0.03), (-0.07, 0.01), (0.03, 0.11), (-0.04, 0.15)):
        K.finish(K.blob("Spot", (x, y, 0.27 - abs(x) * 0.6), (0.026, 0.026, 0.01), 8, 4), spots, "Body", uv=0.1)
    # Short tucked legs with bulbous toe pads.
    for sx in (-1, 1):
        for sy in (-0.07, 0.13):
            hip = Vector((sx * 0.1, sy, 0.13))
            knee = Vector((sx * 0.16, sy - 0.01, 0.1))
            foot = Vector((sx * 0.17, sy - 0.025, 0.025))
            K.finish(K.tube("Leg", K.curve(hip, knee, foot, 4), [0.075, 0.068, 0.058, 0.055], sides=6), skin, "Body", uv=0.1)
            for k in (-1.2, -0.4, 0.4, 1.2):
                a = k * 0.32
                toe_end = foot + Vector((sx * 0.012 + math.sin(a) * 0.04, -math.cos(a) * 0.045, -0.016))
                K.finish(K.tube("Toe", [foot, toe_end], [0.018, 0.012], sides=5), skin, "Body", uv=0.1)
                K.finish(K.blob("ToePad", toe_end + Vector((0, -0.003, -0.002)), (0.013, 0.013, 0.008), 6, 4), pads, "Body", uv=0.1)
    tip = spine[-1] + Vector((0, 0, -0.035))
    body_tag(K.finish(K.lathe("Flame", [(0.002, 0.0), (0.042, 0.028), (0.046, 0.058), (0.028, 0.1), (0.002, 0.14)], 10, center=tip), flame, "Tail",
                      uv=0.1), "B_Tail", "B_Flame")
    body_tag(K.finish(K.lathe("FlameCore", [(0.002, 0.005), (0.024, 0.028), (0.02, 0.065), (0.002, 0.095)], 8, center=tip + Vector((0, -0.008, 0))),
                      core, "Tail", uv=0.1), "B_Tail", "B_Flame")
    BODY.update({
        "B_Tail": {"pivot": spine[4], "Sick": {"rot": ("X", -0.6)}, "Healed_Happy": {"rot": ("X", 0.3)}},
        "B_Flame": {"pivot": tip, "Sick": {"scale": 0.5}, "Healed_Happy": {"scale": 1.35}},
    })
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.03, 0.1), "Root"), ("Head", (0, -0.16, 0.22), "Body"), ("Tail", tuple(spine[4]), "Body")]


# ================================================================ frog HQ ====

def build_frog_hq():
    """Toadella and the frog patients: a plump sitting frog with a wide
    smiling face, big glossy eyes on raised bumps, a cream belly, darker
    spots, little webbed hands and feet with round toe pads."""
    skin = K.pbr("Skin", "skin", c1=(0.52, 0.78, 0.4), c2=(0.42, 0.66, 0.32), scale=6.0, sss=0.3)
    belly = K.pbr("Belly", "skin", c1=(0.98, 0.93, 0.72), c2=(0.92, 0.86, 0.62), sss=0.3)
    spots = K.pbr("Spots", "skin", c1=(0.34, 0.56, 0.26), c2=(0.26, 0.46, 0.2), sss=0.2, tex=256)
    pads = K.pbr("ToePads", "skin", c1=(0.82, 0.92, 0.6), c2=(0.72, 0.84, 0.5), sss=0.3, tex=256)
    K.finish(K.blob("Body", (0, 0.03, 0.2), (0.21, 0.19, 0.2), 12, 8), skin, "Body", uv=0.15)
    K.finish(K.blob("Belly", (0, -0.1, 0.18), (0.16, 0.09, 0.15), 10, 6), belly, "Body", uv=0.15)
    hx, hy, hz = 0.23, 0.19, 0.15
    set_head((0, -0.04, 0.43), hx, hy, hz)
    head = K.finish(K.blob("Head", hc.HEAD_C, (hx, hy, hz), 14, 8), skin, "Head", uv=0.15)
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.1, 0.075)[0], 0.075, 0.03))     # eye bumps
        strokes.append((hc.head_point(side * 0.1, 0.06)[0], 0.045, -0.01))     # sockets in the bumps
        strokes.append((hc.head_point(side * 0.025, 0.0)[0], 0.01, -0.006))    # nostrils
    K.sculpt(head, strokes)
    m = face_mats((0.95, 0.78, 0.25), (0.62, 0.45, 0.08), skin)
    m["lips"] = K.pbr("Lips", "skin", c1=(0.34, 0.5, 0.24), c2=(0.26, 0.4, 0.18), sss=0.2, tex=256)
    m["brow"] = K.pbr("Brow", "skin", c1=(0.3, 0.5, 0.22), c2=(0.22, 0.38, 0.16), tex=256)
    c = {"eye_w": 0.05, "eye_h": 0.056, "brow_w": 0.0, "mouth_w": 0.085, "ex": 0.11, "ez": 0.09, "smile": 0.018}
    _face(c, m, brows=False, mouth_dz=-0.055)
    for x, y, z in ((0.1, 0.12, 0.33), (-0.08, 0.15, 0.3), (0.0, 0.18, 0.22), (0.14, 0.05, 0.22), (-0.14, 0.06, 0.24), (0.05, 0.02, 0.5),
                    (-0.07, 0.06, 0.5)):
        K.finish(K.blob("Spot", (x, y, z), (0.03, 0.03, 0.03), 8, 4), spots, "Body" if z < 0.4 else "Head", uv=0.1)
    # Little arms with webbed three-fingered hands.
    for side in (-1, 1):
        shoulder = Vector((side * 0.14, -0.08, 0.27))
        hand = Vector((side * 0.13, -0.17, 0.05))
        K.finish(K.tube("Arm", K.curve(shoulder, shoulder + Vector((side * 0.03, -0.06, -0.1)), hand, 4), [0.06, 0.055, 0.048, 0.045], sides=6),
                 skin, "Body", uv=0.12)
        for k in (-1, 0, 1):
            tip = hand + Vector((k * 0.03, -0.045, -0.02))
            K.finish(K.tube("Finger", [hand, tip], [0.022, 0.014], sides=5), skin, "Body", uv=0.1)
            K.finish(K.blob("ToePad", tip, (0.013, 0.013, 0.009), 6, 4), pads, "Body", uv=0.1)
        # Folded hind legs and big webbed feet.
        K.finish(K.blob("Thigh", (side * 0.17, 0.06, 0.1), (0.08, 0.12, 0.08), 10, 6), skin, "Body", uv=0.12)
        foot = Vector((side * 0.2, -0.06, 0.02))
        K.finish(K.blob("Foot", foot, (0.05, 0.07, 0.02), 8, 4), skin, "Body", uv=0.12)
        for k in (-1, 0, 1):
            tip = foot + Vector((side * 0.02 + k * 0.035, -0.08, -0.005))
            K.finish(K.tube("Toe", [foot, tip], [0.022, 0.014], sides=5), skin, "Body", uv=0.1)
            K.finish(K.blob("ToePad", tip, (0.015, 0.015, 0.009), 6, 4), pads, "Body", uv=0.1)
    # Sick: the head sinks a little; healed: it lifts.
    for obj in K.PARTS:
        if obj.vertex_groups.get("Head") is not None:
            K.tag(obj, "B_Head")
    BODY["B_Head"] = {"pivot": Vector((0, -0.02, 0.32)), "Sick": {"rot": ("X", -0.18), "offset": Vector((0, 0, -0.02))},
                      "Healed_Happy": {"rot": ("X", 0.1), "offset": Vector((0, 0, 0.012))}}
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.03, 0.08), "Root"), ("Head", (0, -0.02, 0.32), "Body")]


# ============================================================ tortoise HQ ====

def build_tortoise_hq():
    """A garden tortoise in a mossy shell: carved shell plates, moss lumps,
    ferns and little glowing mushrooms on top, a sculpted head with big
    glossy eyes, stubby legs with toenails."""
    skin = K.pbr("Skin", "scales", c1=(0.64, 0.74, 0.46), c2=(0.5, 0.6, 0.34), scale=30, sss=0.25, bump=0.25)
    shell = K.pbr("Shell", "stone", c1=(0.5, 0.58, 0.34), c2=(0.36, 0.42, 0.24), scale=5.0)
    plate = K.pbr("ShellPlate", "wood", c1=(0.62, 0.48, 0.3), c2=(0.44, 0.32, 0.18), rings=10, tex=256)
    belly = K.pbr("Belly", "scales", c1=(0.94, 0.86, 0.62), c2=(0.82, 0.72, 0.48), scale=8)
    moss = K.pbr("Moss", "fur", c1=(0.46, 0.74, 0.32), c2=(0.3, 0.52, 0.2), strands=160)
    fern = K.pbr("Fern", "leaf", c1=(0.36, 0.68, 0.36), c2=(0.2, 0.46, 0.22), sss=0.3, tex=256)
    stem = K.pbr("Stem", "smooth", c1=(0.97, 0.93, 0.84), c2=(0.88, 0.82, 0.7), rough=0.5, tex=256)
    glow_a = K.pbr("Glow", "glow", c1=(0.4, 1.0, 0.9), c2=(0.2, 0.8, 0.7), glow=2.5, tex=256)
    glow_b = K.pbr("Glow2", "glow", c1=(1.0, 0.6, 0.85), c2=(0.85, 0.35, 0.65), glow=2.5, tex=256)
    nail = K.pbr("Claw", "smooth", c1=(0.95, 0.9, 0.78), c2=(0.84, 0.78, 0.64), rough=0.3, tex=256)
    dome = [(0.3, 0.1), (0.305, 0.14), (0.28, 0.22), (0.21, 0.29), (0.11, 0.325), (0.002, 0.335)]
    K.finish(K.lathe("Shell", dome, 14, matrix=Matrix.Diagonal((1.0, 1.15, 1.0, 1.0))), shell, "Body", uv=0.2)
    K.finish(K.lathe("ShellRim", [(0.29, 0.085), (0.325, 0.1), (0.31, 0.12), (0.28, 0.11)], 16, closed=True, matrix=Matrix.Diagonal((1.0, 1.15, 1.0, 1.0))),
             plate, "Body", uv=0.2)
    K.finish(K.blob("Plastron", (0, 0, 0.09), (0.27, 0.31, 0.05), 10, 6), belly, "Body", uv=0.15)
    radius = cr_profile(dome)
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.3
        z = 0.2
        r = radius(z)
        p = Vector((math.cos(a) * r, math.sin(a) * r * 1.14, z))
        n = Vector((p.x, p.y / 1.3, 0.6)).normalized()
        x = Vector((0, 0, 1)).cross(n).normalized()
        K.finish(K.blob("Plate", p, (0.07, 0.06, 0.014), 8, 4, (x, n.cross(x), n)), plate, "Body", uv=0.12)
    for k in range(10):
        a = 2 * math.pi * k / 10
        rr = 0.06 + 0.06 * (k % 3)
        K.finish(K.blob("Moss", (math.cos(a) * rr, math.sin(a) * rr * 1.1, 0.315 - rr * 0.35), (0.075, 0.075, 0.035), 8, 4), moss, "Body", uv=0.1)
    for x, y, lean in ((-0.08, 0.08, -0.4), (0.09, 0.05, 0.4), (0.0, 0.14, 0.0)):
        base = Vector((x, y, 0.33))
        for j in range(5):
            t = j / 4
            p = base + Vector((lean * 0.12 * t, 0.02 * t, 0.18 * t - 0.05 * t * t))
            for side in (-1, 1):
                tip = p + Vector((side * 0.04, 0.0, 0.015))
                K.finish(K.tube("Leaflet", [p, tip], [0.022 - 0.008 * t, 0.006], sides=5), fern, "Body", uv=0.1)
        K.finish(K.tube("FernStem", [base, base + Vector((lean * 0.06, 0.01, 0.1)), base + Vector((lean * 0.12, 0.02, 0.17))], [0.012, 0.01, 0.006],
                        sides=5), fern, "Body", uv=0.1)
    for x, y, h, mat in ((0.12, -0.08, 0.06, glow_a), (-0.13, -0.04, 0.05, glow_b), (0.05, -0.15, 0.04, glow_a), (-0.04, 0.2, 0.05, glow_b)):
        z = 0.31 - (abs(x) + abs(y)) * 0.25
        K.finish(K.lathe("MushStem", [(0.012, 0.0), (0.01, h)], 8, center=(x, y, z)), stem, "Body", uv=0.1)
        K.finish(K.blob("MushCap", (x, y, z + h), (0.032, 0.032, 0.02), 10, 6), mat, "Body", uv=0.1)
    hx, hy, hz = 0.14, 0.13, 0.12
    set_head((0, -0.42, 0.2), hx, hy, hz)
    head = K.finish(K.blob("Head", hc.HEAD_C, (hx, hy, hz), 12, 8), skin, "Head", uv=0.1)
    K.tag(head, "B_Head")
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.06, 0.03)[0], 0.05, -0.01))
        strokes.append((hc.head_point(side * 0.02, -0.03)[0], 0.01, -0.005))
    strokes.append((hc.head_point(0, -0.035)[0], 0.05, 0.008))
    K.sculpt(head, strokes)
    m = face_mats((0.42, 0.28, 0.14), (0.24, 0.14, 0.06), skin)
    c = {"eye_w": 0.036, "eye_h": 0.042, "brow_w": 0.0, "mouth_w": 0.05, "ex": 0.075, "ez": 0.035, "smile": 0.008}
    for obj in _face(c, m, brows=False, mouth_dz=-0.06) or []:
        pass
    neck = K.finish(K.blob("Neck", (0, -0.31, 0.16), (0.08, 0.11, 0.07), 10, 6), skin, "Head", uv=0.1)
    K.tag(neck, "B_Head")
    for obj in K.PARTS:
        if obj.vertex_groups.get("Head") is not None and obj.vertex_groups.get("B_Head") is None:
            K.tag(obj, "B_Head")
    for sx in (-1, 1):
        for sy in (-0.2, 0.22):
            K.finish(K.blob("Leg", (sx * 0.23, sy, 0.06), (0.07, 0.075, 0.065), 10, 6), skin, "Body", uv=0.1)
            for k in (-1, 0, 1):
                K.finish(K.blob("Nail", (sx * 0.23 + k * 0.026, sy - 0.07, 0.02), (0.012, 0.012, 0.01), 6, 4), nail, "Body", uv=0.1)
    K.finish(K.lathe("TailTip", [(0.03, 0.0), (0.018, 0.04), (0.002, 0.07)], 8,
                     matrix=Matrix.Translation((0, 0.33, 0.09)) @ Matrix.Rotation(1.3, 4, "X")), skin, "Body", uv=0.1)
    BODY["B_Head"] = {"pivot": Vector((0, -0.28, 0.16)), "Sick": {"rot": ("X", -0.28), "offset": Vector((0, 0.03, -0.015))},
                      "Healed_Happy": {"rot": ("X", 0.16), "offset": Vector((0, -0.015, 0.01))}}
    return [("Root", (0, 0, 0), None), ("Body", (0, 0, 0.12), "Root"), ("Head", (0, -0.28, 0.16), "Body")]


def cr_profile(profile):
    points = sorted(((z, r) for r, z in profile))

    def radius(z):
        if z <= points[0][0]:
            return points[0][1]
        for (za, ra), (zb, rb) in zip(points, points[1:]):
            if za <= z <= zb:
                return ra + (rb - ra) * (z - za) / max(zb - za, 1e-6)
        return points[-1][1]
    return radius


# ============================================================ shape keys ====

def add_keys(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    members = {}
    for v in obj.data.vertices:
        for ge in v.groups:
            name = names[ge.group]
            if name[:2] in ("F_", "B_") and ge.weight > 0.5:
                members.setdefault(name, []).append(v.index)
    obj.shape_key_add(name="Basis", from_mix=False)
    for key, face_key in (("Sick", "Concerned"), ("Healed_Happy", "Happy")):
        block = obj.shape_key_add(name=key, from_mix=False)
        for group in sorted(g for g in members if g.startswith("F_")):
            c, ax, az, sx, sz = hc.FEAT[group]
            for i in members[group]:
                block.data[i].co = hc.expression(face_key, group, block.data[i].co.copy(), c, ax, az, sx, sz)
        for group in sorted(g for g in members if g.startswith("B_")):
            spec = dict(BODY.get(group, {}).get(key, {}))
            if not spec:
                continue
            spec["pivot"] = BODY[group]["pivot"]
            for i in members[group]:
                block.data[i].co = cr.body_move(block.data[i].co.copy(), spec)
    for g in [g for g in obj.vertex_groups if g.name[:2] in ("F_", "B_")]:
        obj.vertex_groups.remove(g)
    for kb in obj.data.shape_keys.key_blocks:
        kb.value = 0.0


def export(file_name, build):
    K.reset()
    hc.FEAT.clear()
    BODY.clear()
    bones = build()
    body = K.join(K.PARTS, "Body")
    add_keys(body)
    rig = cr.build_rig(body, bones)
    cr.animate(rig)
    os.makedirs(OUT, exist_ok=True)
    K.export(os.path.join(OUT, file_name))
    print("SHAPES", file_name, [k.name for k in body.data.shape_keys.key_blocks])


if __name__ == "__main__":
    which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["gecko", "owl_cat"]
    if "tortoise_hq" in which:
        export("creature_moss_tortoise.glb", build_tortoise_hq)
    if "gecko_main" in which:
        export("creature_ember_gecko.glb", build_gecko_hq)
    if "frog_hq" in which:
        export("creature_frog_hq.glb", build_frog_hq)
    if "gecko_hq" in which:
        export("creature_ember_gecko_hq.glb", build_gecko_hq)
    if "gecko" in which:
        export("creature_ember_gecko.glb", build_gecko)
    if "owl_cat" in which:
        export("creature_owl_cat.glb", build_owl_cat)
