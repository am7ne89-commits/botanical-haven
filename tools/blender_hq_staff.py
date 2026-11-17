"""The clinic's staff in high detail, built one at a time with
tools/hq_kit.py and the face kit of tools/blender_hq_characters.py.
Run from the project root, one character per run:

    blender --background --factory-startup --python tools/blender_hq_staff.py -- seller
    blender --background --factory-startup --python tools/blender_hq_staff.py -- manager

  char_seller_hq    Inès, the herbalist seller: big expressive eyes, sculpted
                    nose and brows, rosy cheeks, layered chestnut hair with a
                    three-strand braid, a soft felt herbalist beret with a
                    leaf sprig, a cream under-tunic and a moss over-tunic,
                    rolled sleeves, a canvas botanical apron on crossed
                    leather straps with brass buckles, two pockets (herbs, a
                    vial, shears), a leather belt and pouch, folded boots

Textures are baked procedural PBR, exported as PNG (Godot 4 cannot read
the JPEGs Blender writes). Shape keys: Neutral, Happy, Surprised,
Concerned. Rig and actions (Idle, Walk, Sit) as the other characters.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import hq_kit as K  # noqa: E402
import blender_hq_characters as hc  # noqa: E402
import blender_characters as bc  # noqa: E402

OUT = os.path.join(os.getcwd(), "assets", "models")


def face_mats(skin_c, skin_c2, iris, iris2, brow, lash=(0.14, 0.07, 0.05)):
    return {
        "skin": K.pbr("Skin", "skin", c1=skin_c, c2=skin_c2, sss=0.3),
        "blush": K.pbr("Blush", "skin", c1=(0.97, 0.58, 0.56), c2=(0.94, 0.5, 0.52), sss=0.3, tex=256),
        "lips": K.pbr("Lips", "skin", c1=(0.84, 0.44, 0.44), c2=(0.76, 0.37, 0.38), sss=0.3, tex=256),
        "mouth_in": K.pbr("MouthInside", "smooth", c1=(0.42, 0.12, 0.15), c2=(0.3, 0.08, 0.1), rough=0.5, tex=256),
        "white": K.pbr("EyeWhite", "smooth", c1=(0.98, 0.97, 0.95), c2=(0.93, 0.9, 0.9), rough=0.1, tex=256),
        "iris": K.pbr("EyeIris", "iris", c1=iris, c2=iris2, tex=256),
        "pupil": K.pbr("EyePupil", "smooth", c1=(0.05, 0.03, 0.04), c2=(0.02, 0.01, 0.02), rough=0.04, tex=256),
        "catch": K.flat("Catchlight", (1, 1, 1), 0.2, (1, 1, 1), 1.6),
        "lash": K.pbr("Lash", "hair", c1=lash, c2=tuple(x * 0.6 for x in lash), tex=256),
        "brow": K.pbr("Brow", "hair", c1=brow, c2=tuple(x * 0.65 for x in brow), tex=256),
    }


def strand(mat, points, root_w, tip_w=0.008, flat=0.3, sides=6, bone="Head", decimate=0.6):
    """A hair lock along given points, tapering to a soft tip, lying flat on
    the head (its width across the scalp)."""
    n = len(points)
    widths = [root_w * (1 - 0.8 * (k / (n - 1)) ** 1.5) + tip_w for k in range(n)]
    thick = [w * flat + 0.004 for w in widths]
    outward = (points[0] - hc.HEAD_C).normalized()
    return K.finish(K.tube("Lock", points, widths, thick, sides=sides, up=tuple(outward)), mat, bone, uv=0.12, decimate=decimate)


def surface_path(azimuth, elevations, out, sweep=0.0, drop=0.0, curl=0.0, drop_steps=3):
    """Points following the head from elevation to elevation, then falling."""
    pts = []
    for k, el in enumerate(elevations):
        t = k / max(len(elevations) - 1, 1)
        p, _n = hc.head_dir(azimuth + sweep * t, el, out + 0.006 * math.sin(math.pi * t))
        pts.append(p)
    if drop > 0:
        last = pts[-1]
        _p, n = hc.head_dir(azimuth + sweep, elevations[-1], out)
        outward = Vector((n.x, n.y, 0))
        outward = outward.normalized() if outward.length > 1e-4 else Vector((0, 1, 0))
        for k in range(1, drop_steps + 1):
            t = k / drop_steps
            pts.append(last + Vector((0, 0, -drop * t)) + outward * (0.008 * t + curl * t * t))
    return pts


# ================================================================== seller ====

HAT = {"style": "beret"}


def build_seller():
    m = face_mats((0.9, 0.7, 0.56), (0.87, 0.66, 0.52), (0.45, 0.3, 0.16), (0.24, 0.14, 0.07), (0.3, 0.17, 0.1))
    m.update({
        "hair": K.pbr("Hair", "hair", c1=(0.36, 0.2, 0.12), c2=(0.2, 0.1, 0.06), strands=110),
        "hair2": K.pbr("Hair2", "hair", c1=(0.5, 0.29, 0.17), c2=(0.3, 0.16, 0.09), strands=110),
        "ribbon": K.pbr("Ribbon", "cloth", c1=(0.36, 0.62, 0.58), c2=(0.24, 0.46, 0.43), weave=80, tex=256),
        "felt": K.pbr("Hat", "cloth", c1=(0.5, 0.6, 0.42), c2=(0.38, 0.47, 0.31), weave=140),
        "leaf": K.pbr("Herb", "leaf", c1=(0.42, 0.7, 0.34), c2=(0.26, 0.48, 0.22), sss=0.3, tex=256),
        "petal": K.pbr("Petal", "leaf", c1=(0.98, 0.78, 0.84), c2=(0.92, 0.62, 0.72), sss=0.3, tex=256),
        "linen": K.pbr("Shirt", "cloth", c1=(0.96, 0.92, 0.84), c2=(0.86, 0.81, 0.72), weave=110),
        "outfit": K.pbr("Outfit", "cloth", c1=(0.42, 0.56, 0.38), c2=(0.3, 0.42, 0.27), weave=90),
        "canvas": K.pbr("Apron", "cloth", c1=(0.82, 0.7, 0.52), c2=(0.68, 0.56, 0.4), weave=60),
        "leather": K.pbr("Leather", "leather", c1=(0.5, 0.31, 0.18), c2=(0.33, 0.19, 0.1)),
        "brass": K.pbr("Brass", "metal", c1=(0.95, 0.76, 0.42), c2=(0.72, 0.53, 0.27), rough=0.22, tex=256),
        "glass": K.pbr("VialGlow", "glow", c1=(0.55, 1.0, 0.75), c2=(0.25, 0.78, 0.5), glow=1.6, tex=256),
        "steel": K.pbr("Steel", "metal", c1=(0.8, 0.8, 0.82), c2=(0.55, 0.55, 0.58), rough=0.3, tex=256),
        "legging": K.pbr("Leggings", "cloth", c1=(0.34, 0.28, 0.36), c2=(0.24, 0.19, 0.26), weave=130, tex=256),
        "boots": K.pbr("Boots", "leather", c1=(0.44, 0.27, 0.16), c2=(0.28, 0.16, 0.09)),
    })
    c = {"eye_w": 0.034, "eye_h": 0.046, "brow_w": 0.011, "mouth_w": 0.028}
    hc.build_head(c, m)
    hc.build_face(c, m)
    # ---- hair: a cap, then two layers of locks, a braid down the back.
    hc.hair_cap(m["hair"], lambda v: not ((v.y < -0.05 and v.z < 1.12) or (v.z < 0.93 and v.y < 0.05) or v.z < 0.86))
    for k, az in enumerate(range(-180, 180, 15)):                     # under layer, all round
        if -40 < az < 40:
            continue
        strand(m["hair"], surface_path(az, [78, 45, 10, -25, -45], 0.014, drop=0.05 if abs(az) > 110 else 0.0), 0.17)
    for k, az in enumerate((-58, -42, -27, -12, 3, 18, 34)):          # side-swept bangs
        strand(m["hair2" if k % 2 else "hair"], surface_path(az, [86, 62, 40, 27], 0.02, sweep=-14), 0.135)
    for side in (-1, 1):                                              # locks framing the face
        for k, az in enumerate((66, 80)):
            strand(m["hair2" if k else "hair"], surface_path(side * az, [70, 40, 5, -20], 0.018, drop=0.07 + 0.03 * k, curl=0.02), 0.14)
    braid_top = Vector((0, 0.2, 0.98))
    for k in range(9):                                                # three-strand braid
        z = braid_top.z - k * 0.05
        y = braid_top.y + 0.04 + 0.01 * math.sin(k * 0.6)
        size = 0.036 * (1 - 0.035 * k)
        K.finish(K.blob("Braid", (0.016 * (1 if k % 2 else -1), y, z), (size, size * 0.8, size * 1.3), 8, 6,
                        (Vector((math.cos(0.5), 0, math.sin(0.5 if k % 2 else -0.5))), Vector((0, 1, 0)), Vector((0, 0, 1)))),
                 m["hair" if k % 2 else "hair2"], "Head", uv=0.1)
    K.finish(K.lathe("BraidTie", [(0.03, 0.0), (0.034, 0.012), (0.03, 0.025)], 10, caps=False, center=(0, braid_top.y + 0.04, braid_top.z - 0.47)),
             m["ribbon"], "Head", solid=0.006, uv=0.1)
    tail = Vector((0, braid_top.y + 0.04, braid_top.z - 0.5))
    strand(m["hair2"], [tail, tail + Vector((0.01, 0.01, -0.05)), tail + Vector((0.015, 0.02, -0.1))], 0.06)
    if HAT["style"] == "witch":
        _witch_hat(m)
    else:
        _beret(m)
    _clothes_seller(m)
    return {"shoulder": 0.13, "leg_x": 0.066}


def _witch_hat(m):
    """A tilted herbalist witch hat: soft felt, a crooked tip, a leather band
    with a brass buckle and a sprig tucked in."""
    band = K.pbr("HatBand", "leather", c1=(0.5, 0.3, 0.18), c2=(0.34, 0.19, 0.1), tex=256)
    hat = Matrix.Translation((0.02, 0.03, 1.18)) @ Matrix.Rotation(-0.24, 4, "Y") @ Matrix.Rotation(0.14, 4, "X")
    K.finish(K.lathe("Brim", [(0.19, 0.016), (0.28, 0.008), (0.33, 0.024), (0.336, 0.012), (0.28, -0.006), (0.19, 0.0)], 12, closed=True,
                     matrix=hat), m["felt"], "Head", uv=0.2)
    spine = [hat @ Vector((-0.04 * t ** 3, 0.12 * t ** 2.2, 0.42 * t - 0.1 * max(0.0, t - 0.6) ** 1.4)) for t in (k / 7 for k in range(8))]
    radii = [(0.2 * (1 - t) ** 1.15 + 0.01) * 2 for t in (k / 7 for k in range(8))]
    K.finish(K.tube("HatCone", spine, radii, sides=8, up=(0, 1, 0)), m["felt"], "Head", uv=0.2)
    K.finish(K.lathe("HatBand", [(0.202, 0.01), (0.207, 0.014), (0.188, 0.058), (0.182, 0.06)], 14, caps=False, matrix=hat), band, "Head",
             solid=0.006, uv=0.2)
    front = hat.to_3x3()
    hc.buckle(m["brass"], hat @ Vector((0, -0.21, 0.035)), 0.03, (front @ Vector((1, 0, 0)), front @ Vector((0, 0, 1)), front @ Vector((0, -1, 0))),
              "Head")
    sprig_base = hat @ Vector((0.16, -0.12, 0.05))
    for k in range(3):
        a = -0.6 + k * 0.6
        tip = sprig_base + Vector((0.05 + 0.03 * math.cos(a), -0.02 + 0.03 * math.sin(a), 0.08))
        K.finish(K.tube("Leaf", K.curve(sprig_base, (sprig_base + tip) * 0.5 + Vector((0, -0.01, 0.015)), tip, 5), [0.004, 0.022, 0.03, 0.022, 0.004],
                        [0.006] * 5, sides=5), m["leaf"], "Head", uv=0.1)
    for k in range(5):
        a = k * math.tau / 5
        K.finish(K.blob("Petal", sprig_base + Vector((math.cos(a) * 0.014, -0.012, 0.012 + math.sin(a) * 0.014)), (0.012, 0.006, 0.012), 6, 4),
                 m["petal"], "Head", uv=0.1)


def _beret(m):
    # ---- soft herbalist beret, tilted, with a stalk and a sprig.
    hat = Matrix.Translation((0.03, 0.035, 1.165)) @ Matrix.Rotation(-0.3, 4, "Y") @ Matrix.Rotation(0.16, 4, "X")
    K.finish(K.lathe("Beret", [(0.205, 0.0), (0.235, 0.025), (0.245, 0.06), (0.22, 0.1), (0.15, 0.13), (0.04, 0.142), (0.002, 0.143)], 12, folds=6,
                     fold_depth=0.04, matrix=hat), m["felt"], "Head", uv=0.2)
    K.finish(K.lathe("BeretBand", [(0.198, -0.012), (0.205, 0.0), (0.202, 0.014)], 14, caps=False, matrix=hat), m["felt"], "Head", solid=0.008, uv=0.2)
    K.finish(K.lathe("Stalk", [(0.012, 0.11), (0.008, 0.15), (0.012, 0.155)], 6, matrix=hat), m["felt"], "Head", uv=0.1)
    sprig_base = hat @ Vector((0.17, -0.1, 0.06))
    for k in range(3):
        a = -0.6 + k * 0.6
        tip = sprig_base + Vector((0.05 + 0.03 * math.cos(a), -0.02 + 0.03 * math.sin(a), 0.07))
        K.finish(K.tube("Leaf", K.curve(sprig_base, (sprig_base + tip) * 0.5 + Vector((0, -0.01, 0.015)), tip, 5), [0.004, 0.022, 0.03, 0.022, 0.004],
                        [0.006] * 5, sides=5), m["leaf"], "Head", uv=0.1)
    for k in range(5):
        a = k * math.tau / 5
        K.finish(K.blob("Petal", sprig_base + Vector((math.cos(a) * 0.014, -0.012, 0.012 + math.sin(a) * 0.014)), (0.012, 0.006, 0.012), 6, 4),
                 m["petal"], "Head", uv=0.1)
    K.finish(K.blob("FlowerHeart", sprig_base + Vector((0, -0.018, 0.012)), (0.007, 0.006, 0.007), 6, 4), m["brass"], "Head", uv=0.1)


def _clothes_seller(m):
    # ---- clothes: cream under-tunic, moss over-tunic with folds, collar.
    under = [(0.03, 0.81), (0.09, 0.8), (0.118, 0.765), (0.124, 0.66), (0.115, 0.56), (0.13, 0.46), (0.16, 0.36), (0.175, 0.3), (0.12, 0.295)]
    K.finish(K.lathe("UnderTunic", under, 11, folds=8, fold_depth=0.08), m["linen"], "Spine", uv=0.3)
    over = [(0.06, 0.79), (0.1, 0.785), (0.128, 0.75), (0.134, 0.65), (0.124, 0.56), (0.142, 0.47), (0.168, 0.4), (0.17, 0.385), (0.12, 0.383)]
    K.finish(K.lathe("OverTunic", over, 11, folds=7, fold_depth=0.09), m["outfit"], "Spine", uv=0.3)
    for side in (-1, 1):
        p0 = Vector((side * 0.012, -0.085, 0.8))
        K.finish(K.blob("Collar", p0 + Vector((side * 0.035, -0.012, -0.01)), (0.045, 0.012, 0.028), 8, 6,
                        (Vector((1, 0, -side * 0.3)).normalized(), Vector((0, 1, 0.4)).normalized(), Vector((side * 0.3, -0.4, 1)).normalized())),
                 m["linen"], "Spine", uv=0.15)
    for k in range(3):                                                # chest lacing
        z = 0.74 - k * 0.035
        K.finish(K.tube("Lace", [Vector((-0.02, -0.128, z)), Vector((0, -0.132, z - 0.012)), Vector((0.02, -0.128, z - 0.024))], [0.006] * 3, sides=4),
                 m["leather"], "Spine", uv=0.1)
    # ---- botanical apron on crossed leather straps, buckles, pockets.
    radius = bc.profile_radius(over)
    apron_r = lambda z: max(radius(z), bc.profile_radius(under)(z)) + 0.012
    K.finish(bc.panel("Apron", 0.33, 0.55, -math.pi / 2, math.radians(52), apron_r, 4, 6), m["canvas"], "Spine", style="hard", solid=0.006,
             bevel=0.002, uv=0.3, planar=False)
    K.finish(bc.panel("ApronBib", 0.55, 0.72, -math.pi / 2, math.radians(30), lambda z: radius(z) + 0.012, 3, 5), m["canvas"], "Spine",
             style="hard", solid=0.006, bevel=0.002, uv=0.3, planar=False)
    for side in (-1, 1):
        a = -math.pi / 2 + side * 0.38
        pocket_r = lambda z: apron_r(z) + 0.012
        K.finish(bc.panel("Pocket", 0.37, 0.46, a, math.radians(13), pocket_r, 2, 4), m["canvas"], "Spine", style="hard", solid=0.005, bevel=0.002,
                 uv=0.3, planar=False)
        top_corner = Vector((radius(0.72) * math.cos(-math.pi / 2 + side * 0.45), radius(0.72) * math.sin(-math.pi / 2 + side * 0.45) - 0.014, 0.71))
        over_shoulder = Vector((side * 0.09, 0.0, 0.83))
        back = Vector((-side * 0.09, 0.13, 0.58))
        K.finish(K.tube("Strap", K.curve(top_corner, over_shoulder, back, 8), [0.026] * 8, [0.007] * 8, sides=4), m["leather"], "Spine", uv=0.15)
        hc.buckle(m["brass"], top_corner + Vector((0, -0.006, 0.02)), 0.017, ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "Spine")
    po = Vector((apron_r(0.44) * math.cos(-math.pi / 2 - 0.38), apron_r(0.44) * math.sin(-math.pi / 2 - 0.38) - 0.02, 0.45))
    for k in range(3):
        tip = po + Vector((-0.02 + 0.02 * k, -0.005, 0.07 + 0.01 * k))
        K.finish(K.tube("Herb", K.curve(po, (po + tip) * 0.5 + Vector((0.005, 0, 0)), tip, 5), [0.012, 0.022, 0.024, 0.016, 0.004], sides=5),
                 m["leaf"], "Spine", uv=0.1)
    pv = Vector((apron_r(0.44) * math.cos(-math.pi / 2 + 0.38), apron_r(0.44) * math.sin(-math.pi / 2 + 0.38) - 0.02, 0.43))
    K.finish(K.lathe("Vial", [(0.004, 0.0), (0.016, 0.008), (0.017, 0.045), (0.007, 0.058), (0.007, 0.07)], 8, center=pv), m["glass"], "Spine", uv=0.1)
    K.finish(K.lathe("VialCork", [(0.008, 0.07), (0.009, 0.085)], 6, center=pv), m["leather"], "Spine", uv=0.1)
    for s in (-1, 1):                                                 # pruning shears
        K.finish(K.tube("Shears", [pv + Vector((0.035, 0, 0.0)), pv + Vector((0.04 + s * 0.008, -0.004, 0.06))], [0.006, 0.004], sides=4), m["steel"],
                 "Spine", uv=0.1)
    K.finish(K.lathe("Belt", [(0.142, 0.545), (0.146, 0.56), (0.142, 0.575)], 16, caps=False), m["leather"], "Spine", solid=0.008, uv=0.2)
    hc.buckle(m["brass"], (0, -0.152, 0.56), 0.022, ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "Spine")
    K.finish(K.block("Pouch", (0.155, -0.04, 0.5), (0.05, 0.035, 0.065), (0, 0, 0.5)), m["leather"], "Spine", style="hard", bevel=0.01, uv=0.15)
    # ---- rolled sleeves over bare forearms.
    for side, tag in ((1, "L"), (-1, "R")):
        shoulder = Vector((side * 0.13, 0.0, 0.75))
        arm = Matrix.Translation(shoulder) @ Matrix.Rotation(-side * 0.2, 4, "Y") @ Matrix.Rotation(-0.12, 4, "X")
        K.finish(K.lathe("Sleeve" + tag, [(0.046, 0.0), (0.054, -0.06), (0.052, -0.11), (0.048, -0.125)], 8, folds=4, fold_depth=0.12, matrix=arm),
                 m["linen"], "Arm." + tag, uv=0.3)
        K.finish(K.lathe("Roll" + tag, [(0.05, -0.105), (0.06, -0.115), (0.058, -0.135), (0.048, -0.14)], 10, closed=True, matrix=arm), m["linen"],
                 "Arm." + tag, uv=0.2)
        K.finish(K.lathe("Forearm" + tag, [(0.036, -0.12), (0.033, -0.2), (0.029, -0.255)], 8, caps=False, matrix=arm), m["skin"], "Arm." + tag,
                 uv=0.25)
        hand = arm @ Vector((0, -0.004, -0.29))
        K.finish(K.blob("Hand" + tag, hand, (0.033, 0.029, 0.041), 8, 6), m["skin"], "Arm." + tag, uv=0.25)
        K.finish(K.blob("Thumb" + tag, hand + Vector((-side * 0.022, -0.02, 0.01)), (0.011, 0.011, 0.021), 6, 4), m["skin"], "Arm." + tag, uv=0.25)
    # ---- leggings and folded boots.
    for side, tag in ((1, "L"), (-1, "R")):
        x = side * 0.066
        K.finish(K.lathe("Legging" + tag, [(0.047, 0.4), (0.044, 0.24), (0.038, 0.12)], 8, center=(x, 0, 0)), m["legging"], "Leg." + tag, uv=0.2)
        K.finish(K.lathe("BootShaft" + tag, [(0.042, 0.04), (0.046, 0.12), (0.056, 0.15), (0.05, 0.16)], 10, center=(x, 0, 0)), m["boots"], "Leg." + tag,
                 uv=0.2)
        K.finish(K.blob("Boot" + tag, (x, -0.028, 0.04), (0.05, 0.08, 0.042), 10, 6), m["boots"], "Leg." + tag, uv=0.2)


# ================================================================= manager ====

def build_manager():
    """Bernard, the kind mentor: round brass spectacles, a warm smile, neat
    side-parted hair and a trimmed beard, a tailored tweed waistcoat with
    gold buttons over a collared shirt, a pocket-watch chain, a satchel."""
    m = face_mats((0.93, 0.74, 0.62), (0.9, 0.7, 0.58), (0.38, 0.5, 0.62), (0.2, 0.28, 0.38), (0.52, 0.47, 0.42))
    m.update({
        "hair": K.pbr("Hair", "hair", c1=(0.6, 0.55, 0.5), c2=(0.42, 0.38, 0.34), strands=130),
        "hair2": K.pbr("Hair2", "hair", c1=(0.74, 0.7, 0.66), c2=(0.52, 0.48, 0.44), strands=130),
        "shirt": K.pbr("Shirt", "cloth", c1=(0.96, 0.94, 0.88), c2=(0.86, 0.84, 0.78), weave=120),
        "outfit": K.pbr("Outfit", "cloth", c1=(0.56, 0.4, 0.26), c2=(0.38, 0.26, 0.16), weave=36, scale=6.0),
        "lining": K.pbr("Lining", "cloth", c1=(0.5, 0.2, 0.22), c2=(0.36, 0.13, 0.15), weave=100, tex=256),
        "tie": K.pbr("Tie", "cloth", c1=(0.3, 0.42, 0.32), c2=(0.2, 0.3, 0.22), weave=80, tex=256),
        "gold": K.pbr("Brass", "metal", c1=(0.98, 0.8, 0.42), c2=(0.78, 0.58, 0.28), rough=0.2, tex=256),
        "lens": K.pbr("Lens", "smooth", c1=(0.88, 0.94, 1.0), c2=(0.78, 0.86, 0.95), rough=0.04, alpha=0.3, tex=256),
        "leather": K.pbr("Leather", "leather", c1=(0.48, 0.29, 0.16), c2=(0.31, 0.18, 0.09)),
        "leather_dark": K.pbr("LeatherDark", "leather", c1=(0.36, 0.21, 0.12), c2=(0.22, 0.12, 0.07)),
        "trousers": K.pbr("Trousers", "cloth", c1=(0.36, 0.33, 0.3), c2=(0.26, 0.24, 0.22), weave=70),
        "shoes": K.pbr("Shoes", "leather", c1=(0.3, 0.18, 0.11), c2=(0.18, 0.1, 0.06)),
    })
    c = {"eye_w": 0.028, "eye_h": 0.036, "brow_w": 0.015, "mouth_w": 0.03, "smile": 0.006}
    hc.build_head(c, m)
    hc.build_face(c, m)
    # ---- neat side-parted hair, short at the back and sides.
    hc.hair_cap(m["hair"], lambda v: not ((v.y < -0.06 and v.z < 1.13) or (v.z < 0.95 and v.y < 0.05) or v.z < 0.87))
    for k, az in enumerate(range(-180, 180, 18)):                     # short back and sides
        if -50 < az < 50:
            continue
        strand(m["hair" if k % 2 else "hair2"], surface_path(az, [80, 45, 5, -30, -48] if abs(az) > 115 else [80, 50, 25, 8], 0.02), 0.14 if abs(az) <= 115 else 0.16, flat=0.22)
    for k, az in enumerate((-50, -34, -18, -2, 14, 30, 46)):          # combed over from the parting
        strand(m["hair2" if k % 2 else "hair"], surface_path(-60 + k * 2, [80, 70, 55], 0.016, sweep=az + 60 - k * 2), 0.11, flat=0.22)
    for k, az in enumerate((-30, -10, 12)):                           # a soft quiff at the front
        strand(m["hair2"], surface_path(az, [78, 58, 42], 0.026, sweep=18), 0.1, flat=0.25)
    # ---- trimmed beard along the jaw and a moustache over the smile.
    for k in range(9):
        t = (k - 4) / 4
        start, _n = hc.head_point(t * 0.15, -0.1 - abs(t) * 0.02, 0.006)
        mid, _n2 = hc.head_point(t * 0.13, -0.15 + abs(t) * 0.02, 0.012)
        end, _n3 = hc.head_point(t * 0.09, -0.185 + abs(t) * 0.04, 0.01)
        strand(m["hair" if k % 2 else "hair2"], [start, mid, end], 0.06, flat=0.3)
    for side in (-1, 1):
        a, _n = hc.head_point(side * 0.006, -0.085, 0.012)
        b = a + Vector((side * 0.03, -0.01, -0.006))
        cpt = a + Vector((side * 0.055, -0.004, -0.02))
        K.finish(K.tube("Moustache", K.curve(a, b, cpt, 5), [0.02, 0.024, 0.02, 0.013, 0.005], [0.012, 0.014, 0.012, 0.008, 0.004], sides=6),
                 m["hair"], "Head", uv=0.12)
    # ---- round brass spectacles.
    for side in (-1, 1):
        p, n = hc.head_point(side * 0.072, -0.025, 0.03)
        ax, az = hc.frame(n)
        ring = [p + ax * math.cos(a) * 0.037 + az * math.sin(a) * 0.037 for a in (k * math.tau / 12 for k in range(13))]
        K.finish(K.tube("Rim", ring, [0.007] * 13, [0.005] * 13, sides=5, up=tuple(n), caps=False), m["gold"], "Head", uv=0.1)
        K.finish(K.blob("Lens", p + n * 0.002, (0.034, 0.002, 0.034), 10, 6, (ax, -n, az)), m["lens"], "Head", uv=0.1)
        K.finish(K.tube("Temple", [p + ax * side * 0.037, Vector((side * 0.19, 0.0, 1.01)), Vector((side * 0.205, 0.05, 1.0))], [0.006] * 3, sides=4),
                 m["gold"], "Head", uv=0.1)
    bp, _n = hc.head_point(0, -0.018, 0.034)
    K.finish(K.tube("Bridge", K.curve(bp + Vector((-0.032, 0, -0.004)), bp + Vector((0, 0, 0.008)), bp + Vector((0.032, 0, -0.004)), 5), [0.006] * 5,
                    sides=4), m["gold"], "Head", uv=0.1)
    # ---- collared shirt, tie, tailored tweed waistcoat with gold buttons.
    torso = [(0.03, 0.8), (0.1, 0.795), (0.142, 0.76), (0.158, 0.66), (0.164, 0.56), (0.15, 0.47), (0.126, 0.43), (0.03, 0.425)]
    K.finish(K.lathe("Shirt", torso, 12), m["shirt"], "Spine", uv=0.3)
    radius = bc.profile_radius(torso)
    vest_r = lambda z: radius(z) + 0.01
    for side in (-1, 1):                                              # two front panels, open at the top (a V)
        a0 = -math.pi / 2 + side * math.radians(8)
        K.finish(bc.panel("Waistcoat", 0.44, 0.74, a0 + side * math.radians(87), math.radians(89), vest_r, 6, 8), m["outfit"], "Spine", style="hard",
                 solid=0.008, bevel=0.002, uv=0.3, planar=False)
        # Points at the hem.
        hem = Vector((vest_r(0.45) * math.cos(a0 + side * 0.2), vest_r(0.45) * math.sin(a0 + side * 0.2), 0.43))
        K.finish(K.blob("VestPoint", hem, (0.035, 0.012, 0.03), 8, 4), m["outfit"], "Spine", uv=0.3)
        # Shirt collar points.
        K.finish(K.blob("CollarPoint", (side * 0.03, -0.098, 0.79), (0.03, 0.01, 0.024), 8, 4,
                        (Vector((1, 0, -side * 0.6)).normalized(), Vector((0, 1, 0.2)).normalized(), Vector((side * 0.6, -0.2, 1)).normalized())),
                 m["shirt"], "Spine", uv=0.15)
        K.finish(bc.panel("Pocket", 0.5, 0.53, -math.pi / 2 + side * 0.55, math.radians(9), lambda z: vest_r(z) + 0.01, 1, 3), m["outfit"], "Spine",
                 style="hard", solid=0.004, bevel=0.002, uv=0.3, planar=False)
    K.finish(K.lathe("Collar", [(0.07, 0.785), (0.078, 0.81), (0.074, 0.825)], 12, caps=False), m["shirt"], "Spine", solid=0.006, uv=0.2)
    K.finish(K.tube("Tie", [Vector((0, -0.1, 0.785)), Vector((0, -0.14, 0.72)), Vector((0, -0.15, 0.68))], [0.03, 0.04, 0.03], [0.008] * 3, sides=4),
             m["tie"], "Spine", uv=0.15)
    K.finish(K.blob("TieKnot", (0, -0.1, 0.785), (0.016, 0.012, 0.014), 6, 4), m["tie"], "Spine", uv=0.1)
    for k in range(4):
        z = 0.47 + k * 0.055
        K.finish(K.blob("Button", (0, -vest_r(z) - 0.01, z), (0.01, 0.006, 0.01), 8, 6), m["gold"], "Spine", uv=0.1)
    for k in range(8):                                                # pocket-watch chain
        t = k / 7
        x = 0.02 + 0.11 * t
        z = 0.52 - 0.03 * math.sin(math.pi * t)
        K.finish(K.blob("Chain", (x, -vest_r(z) - 0.012, z), (0.005, 0.005, 0.005), 6, 4), m["gold"], "Spine", uv=0.1)
    # ---- satchel across the body.
    hc.satchel({"leather": m["leather"], "leather_dark": m["leather_dark"], "brass": m["gold"]}, (-0.1, -0.06, 0.79), (0.18, 0.03, 0.44),
               (0.2, -0.01, 0.42))
    # The ledger peeking out of the satchel.
    ledger = K.pbr("Ledger", "leather", c1=(0.42, 0.16, 0.14), c2=(0.28, 0.1, 0.08), tex=256)
    pages = K.pbr("Pages", "paper", c1=(0.97, 0.92, 0.78), c2=(0.86, 0.79, 0.62), tex=256)
    K.finish(K.block("Ledger", (0.2, -0.005, 0.5), (0.13, 0.03, 0.09), (0, 0, 0.08)), ledger, "Spine", style="hard", bevel=0.006, uv=0.15,
             planar=False)
    K.finish(K.block("LedgerPages", (0.2, -0.005, 0.5), (0.122, 0.034, 0.08), (0, 0, 0.08)), pages, "Spine", style="hard", bevel=0.003, uv=0.15,
             planar=False)
    # ---- shirt sleeves with cuffs, hands.
    hc.sleeves(m, m["shirt"], m["shirt"], [(0.046, 0.0), (0.052, -0.1), (0.054, -0.22), (0.05, -0.24)], shoulder_x=0.135)
    for side, tag in ((1, "L"), (-1, "R")):
        x = side * 0.066
        K.finish(K.lathe("Trouser" + tag, [(0.058, 0.44), (0.055, 0.24), (0.05, 0.08), (0.047, 0.07)], 8, center=(x, 0, 0)), m["trousers"], "Leg." + tag,
                 uv=0.2)
        K.finish(K.blob("Shoe" + tag, (x, -0.026, 0.04), (0.05, 0.082, 0.04), 10, 6), m["shoes"], "Leg." + tag, uv=0.2)
    return {"shoulder": 0.135, "leg_x": 0.066}


def export(file_name, build, rename=None):
    K.reset()
    hc.FEAT.clear()
    dims = build()
    tally = {}
    for o in K.PARTS:
        key = o.name.rstrip(".0123456789").rstrip("LR")
        tally[key] = tally.get(key, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("HEAVY", sorted(tally.items(), key=lambda kv: -kv[1])[:10])
    body = K.join(K.PARTS, "Body")
    hc.add_shape_keys(body)
    for old, new in (rename or {}).items():
        key = body.data.shape_keys.key_blocks.get(old)
        if key:
            key.name = new
    rig = bc.build_rig(body, dims)
    bc.animate(rig)
    K.export(os.path.join(OUT, file_name))
    print("SHAPES", file_name, [k.name for k in body.data.shape_keys.key_blocks], len(body.data.materials), "materials")


if __name__ == "__main__":
    which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["seller"]
    if "seller" in which:
        export("char_seller_hq.glb", build_seller)
    if "manager" in which:
        export("char_manager_hq.glb", build_manager)
    if "seller_hero" in which:
        HAT["style"] = "witch"
        export("char_seller_hero.glb", build_seller, {"Happy": "Happy_Smile"})
    if "bernard" in which:
        export("char_manager_bernard.glb", build_manager, {"Happy": "Happy_Smile"})
