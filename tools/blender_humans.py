"""Natural-proportion stylized humans for Botanical Haven (staff and
customers), built with tools/hq_kit.py. Run from the project root, one
character per run:

    blender --background --factory-startup --python tools/blender_humans.py -- seller
    (seller, seller_b, director, customer_a, customer_b)

  char_seller_nat     Inès: rolled-sleeve linen shirt, craftsman/botanist
                      canvas apron on leather straps (pockets, brass rivets),
                      fitted trousers, simple laced boots, braided bun
  char_seller_b       the bazaar seller: same trade, his own colours, short
                      hair and a trimmed beard
  char_director       Bernard: upright and charismatic, structured
                      shoulders, fitted apothecary waistcoat and jacket,
                      round brass spectacles, neat hair and moustache
  customer_person     a townswoman (cardigan, trousers, ankle boots)
  customer_person_b   a townsman (jacket, scarf, trousers, boots)

Proportions: about 7 heads tall, 1.68 m (built in "kit units" where the
head is the face kit's size, then scaled to metres).

Rig: Root, Hips, Spine, Neck, Head, UpperArm/LowerArm L/R, Thigh/Shin/Foot
L/R (bones point up, so a rotation about X swings a limb forwards or back).
Rigid parts per bone, with knee and elbow caps hiding the joints.
Actions: Idle, Walk, Sit. Sit keeps the feet on the floor at the origin's
height: thighs level (knees at 90 degrees), shins vertical, feet flat,
relaxed arms resting on the thighs; Godot measures the Hips bone in this
pose and sets the pelvis exactly on any seat.
Shape keys: Neutral, Happy, Surprised, Concerned (and Happy_Smile alias for
the staff).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import hq_kit as K  # noqa: E402
import blender_hq_characters as hc  # noqa: E402
import blender_characters as bc  # noqa: E402

# Game resolution for an Intel UHD: about 20k triangles a character.
K.DECIMATE = 0.028
K.HARD_DECIMATE = 0.22
## The face keeps more of its detail than the body.
FACE_DECIMATE = 0.062
hc.BUCKLE_DECIMATE = 0.012

OUT = os.path.join(os.getcwd(), "assets", "models")
SCALE = 0.6           # kit units -> metres (head radius 0.2 kit = 0.12 m)
# Joint heights in kit units.
ANKLE, KNEE, HIP, WAIST, CHEST, SHOULDER, NECK, HEAD = 0.12, 0.8, 1.44, 1.66, 2.0, 2.22, 2.34, 2.6
HIP_X, SHOULDER_X = 0.13, 0.3
LEG_R = 0.13


def set_head(center, rx, ry, rz):
    hc.HEAD_C = Vector(center)
    hc.RX, hc.RY, hc.RZ = rx, ry, rz


def face_mats(skin, skin2, iris, iris2, brow):
    return {
        "skin": K.pbr("Skin", "skin", c1=skin, c2=skin2, sss=0.3),
        "skin_shade": K.pbr("SkinShade", "skin", c1=tuple(x * 0.72 for x in skin), c2=tuple(x * 0.68 for x in skin2), sss=0.2, tex=256),
        "blush": K.pbr("Blush", "skin", c1=(0.96, 0.6, 0.56), c2=(0.92, 0.52, 0.5), sss=0.3, tex=256),
        "lips": K.pbr("Lips", "skin", c1=(0.8, 0.45, 0.43), c2=(0.7, 0.38, 0.37), sss=0.3, tex=256),
        "mouth_in": K.pbr("MouthInside", "smooth", c1=(0.42, 0.12, 0.15), c2=(0.3, 0.08, 0.1), rough=0.5, tex=256),
        "white": K.pbr("EyeWhite", "smooth", c1=(0.98, 0.97, 0.95), c2=(0.93, 0.9, 0.9), rough=0.1, tex=256),
        "iris": K.pbr("EyeIris", "iris", c1=iris, c2=iris2, tex=256),
        "pupil": K.pbr("EyePupil", "smooth", c1=(0.05, 0.03, 0.04), c2=(0.02, 0.01, 0.02), rough=0.04, tex=256),
        "catch": K.flat("Catchlight", (1, 1, 1), 0.2, (1, 1, 1), 1.6),
        "lash": K.pbr("Lash", "hair", c1=(0.14, 0.08, 0.06), c2=(0.08, 0.04, 0.03), tex=256),
        "brow": K.pbr("Brow", "hair", c1=brow, c2=tuple(x * 0.65 for x in brow), tex=256),
    }


# ================================================================= head ====

def build_head(c, m, hair_mat, hair2_mat, style):
    """An adult stylized head: a taller oval, sculpted jaw, cheekbones, brow
    ridge, nose bridge and eye sockets; the characters' face kit; hair."""
    set_head((0, 0.0, HEAD), 0.17, 0.19, 0.215)
    saved = K.DECIMATE
    K.DECIMATE = FACE_DECIMATE
    head = K.finish(K.blob("Head", hc.HEAD_C, (hc.RX, hc.RY, hc.RZ), 14, 9), m["skin"], "Head", uv=0.25)
    strokes = []
    for side in (-1, 1):
        strokes.append((hc.head_point(side * 0.062, 0.0)[0], 0.05, -0.019))     # eye sockets (eyes set in)
        strokes.append((hc.head_point(side * 0.064, 0.055)[0], 0.045, 0.007))   # brow ridge
        strokes.append((hc.head_point(side * 0.1, -0.06)[0], 0.06, 0.008))      # cheekbones
        strokes.append((hc.head_point(side * 0.11, -0.13)[0], 0.07, -0.012))    # jaw taper
    for k in range(5):                                                         # nose bridge
        strokes.append((hc.head_point(0, 0.02 - k * 0.018)[0], 0.024, 0.009))
    strokes.append((hc.head_point(0, -0.07)[0], 0.03, 0.016))                  # nose tip
    strokes.append((hc.head_point(0, -0.185)[0], 0.06, 0.012))                 # chin
    K.sculpt(head, strokes)
    shade = m.get("skin_shade", m["skin"])
    for side in (-1, 1):
        # A clean ear: the rim, and a shaded hollow inside it.
        K.finish(K.blob("Ear", (side * 0.17, 0.02, HEAD - 0.01), (0.022, 0.02, 0.045), 8, 6), m["skin"], "Head", uv=0.25)
        K.finish(K.blob("EarHollow", (side * 0.177, 0.012, HEAD - 0.008), (0.01, 0.012, 0.028), 6, 4), shade, "Head", uv=0.25)
        # Nose wings and nostrils.
        K.finish(K.blob("NoseWing", hc.head_point(side * 0.016, -0.078, 0.002)[0], (0.011, 0.01, 0.009), 6, 4), m["skin"], "Head", uv=0.25)
        K.finish(K.blob("Nostril", hc.head_point(side * 0.009, -0.086, 0.004)[0], (0.005, 0.004, 0.003), 6, 4), shade, "Head", uv=0.25)
    K.finish(K.blob("NoseTip", hc.head_point(0, -0.072, 0.004)[0], (0.019, 0.018, 0.016), 8, 6), m["skin"], "Head", uv=0.25)
    # The neck: a fuller column that flares into the shoulders and runs up
    # inside the jaw, plus a soft throat-and-jaw underside so the face meets
    # the neck without a seam or a thin stalk (the throat blob stays tucked
    # under the jaw).
    K.finish(K.lathe("Neck", [(0.1, NECK - 0.1), (0.086, NECK - 0.02), (0.08, NECK + 0.06), (0.084, HEAD - 0.14), (0.07, HEAD - 0.06)], 12,
                     caps=False), m["skin"], "Neck", uv=0.25)
    K.finish(K.blob("Throat", (0, 0.015, HEAD - 0.17), (0.092, 0.095, 0.055), 10, 6), m["skin"], "Head", uv=0.25)
    # The face kit, positioned for an adult head (smaller eyes, a lower mouth).
    hc.build_face(c, m)
    K.DECIMATE = saved
    # Hair: a cap and layered locks, by style.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=1.0, location=(0, 0.015, HEAD + 0.02))
    cap = bpy.context.active_object
    cap.scale = (hc.RX * 1.09, hc.RY * 1.08, hc.RZ * 1.06)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(cap.data)
    front_cut = HEAD + (0.12 if style != "bald_top" else 0.0)
    keep_low = HEAD - 0.1 if style in ("bun", "short", "beard") else HEAD - 0.2
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (v.co.y < -0.05 and v.co.z < front_cut) or v.co.z < keep_low], context="VERTS")
    bm.to_mesh(cap.data)
    bm.free()
    K.finish(cap, hair_mat, "Head", solid=0.014, uv=0.15, decimate=0.045)

    def strand(points, width, mat, flat=0.28):
        n = len(points)
        widths = [width * (1 - 0.75 * (k / (n - 1)) ** 1.5) + 0.008 for k in range(n)]
        thick = [w * flat + 0.004 for w in widths]
        outward = (points[0] - hc.HEAD_C).normalized()
        K.finish(K.tube("Lock", points, widths, thick, sides=6, up=tuple(outward)), mat, "Head", uv=0.12, decimate=0.035)

    def path(az, els, out, sweep=0.0, drop=0.0):
        pts = []
        for k, el in enumerate(els):
            t = k / max(len(els) - 1, 1)
            pts.append(hc.head_dir(az + sweep * t, el, out + 0.005 * math.sin(math.pi * t))[0])
        if drop:
            pts.append(pts[-1] + Vector((0, 0, -drop)))
        return pts

    if style == "bun":
        for k, az in enumerate(range(-180, 180, 16)):
            if -40 < az < 40:
                continue
            strand(path(az, [80, 50, 15, -10], 0.012), 0.13, hair_mat if k % 2 else hair2_mat)
        for k, az in enumerate((-48, -30, -12, 8, 28, 46)):
            strand(path(az, [86, 62, 38, 24], 0.016, sweep=-16), 0.11, hair2_mat if k % 2 else hair_mat)
        for side in (-1, 1):
            strand(path(side * 72, [60, 25, -10, -35], 0.014), 0.06, hair2_mat)
        # A braided bun at the back of the head.
        bun = hc.head_dir(180, 25, 0.06)[0]
        for k in range(6):
            a = k * math.tau / 6
            K.finish(K.blob("Bun", bun + Vector((math.cos(a) * 0.045, 0.02, math.sin(a) * 0.045)), (0.04, 0.035, 0.032), 8, 6),
                     hair_mat if k % 2 else hair2_mat, "Head", uv=0.1)
        K.finish(K.blob("BunCore", bun + Vector((0, 0.03, 0)), (0.05, 0.04, 0.05), 8, 6), hair2_mat, "Head", uv=0.1)
    elif style in ("short", "beard"):
        for k, az in enumerate(range(-180, 180, 18)):
            if -46 < az < 46:
                continue
            strand(path(az, [80, 50, 15, -6], 0.012), 0.13, hair_mat if k % 2 else hair2_mat, flat=0.22)
        for k, az in enumerate((-40, -22, -4, 14, 32)):
            strand(path(az, [84, 68, 52, 40], 0.018, sweep=26), 0.11, hair2_mat if k % 2 else hair_mat, flat=0.25)
    elif style == "neat":
        for k, az in enumerate(range(-180, 180, 18)):
            if -50 < az < 50:
                continue
            strand(path(az, [80, 50, 18, 0], 0.012), 0.12, hair_mat if k % 2 else hair2_mat, flat=0.2)
        for k in range(7):                                    # combed back from a side parting
            strand(path(-55 + k * 16, [72, 80, 70, 52], 0.016, sweep=10), 0.1, hair2_mat if k % 2 else hair_mat, flat=0.2)
    elif style == "long":
        for k, az in enumerate(range(-180, 180, 15)):
            if -40 < az < 40:
                continue
            strand(path(az, [80, 45, 5, -30, -55], 0.012, drop=0.25 if abs(az) > 100 else 0.12), 0.15, hair_mat if k % 2 else hair2_mat)
        for k, az in enumerate((-44, -26, -8, 10, 28, 44)):
            strand(path(az, [86, 64, 42, 30], 0.016, sweep=-12), 0.11, hair2_mat if k % 2 else hair_mat)
    if style == "beard":
        for k in range(9):
            t = (k - 4) / 4
            a, _n = hc.head_point(t * 0.13, -0.11 - abs(t) * 0.02, 0.006)
            b, _n2 = hc.head_point(t * 0.11, -0.17 + abs(t) * 0.02, 0.012)
            cpt, _n3 = hc.head_point(t * 0.07, -0.21 + abs(t) * 0.05, 0.01)
            strand([a, b, cpt], 0.05, hair_mat if k % 2 else hair2_mat, flat=0.3)


# ================================================================= body ====

def limb(name, top, bottom, r_top, r_bottom, mat, bone, folds=0, segments=10, uv=0.3):
    """A tapered limb segment (sleeve, trouser leg) between two points."""
    d = Vector(bottom) - Vector(top)
    length = d.length
    obj = K.lathe(name, [(r_top, 0.0), ((r_top + r_bottom) * 0.5 * 1.03, -length * 0.5), (r_bottom, -length)], segments, folds=folds, fold_depth=0.06,
                  caps=True)
    rot = Vector((0, 0, -1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    obj.matrix_world = Matrix.Translation(Vector(top)) @ rot
    return K.finish(obj, mat, bone, uv=uv)


def torso(m, top_mat, profile, folds=6):
    return K.finish(K.lathe("Torso", profile, 12, folds=folds, fold_depth=0.04), top_mat, "Spine", uv=0.35)


def legs(m, trouser_mat, boot_mat, sole_mat, cuff_mat=None):
    for side, tag in ((1, "L"), (-1, "R")):
        x = side * HIP_X
        limb("Thigh" + tag, (x, 0, HIP + 0.02), (x * 0.95, 0, KNEE), LEG_R, 0.1, trouser_mat, "Thigh." + tag, folds=4)
        K.finish(K.blob("Knee" + tag, (x * 0.95, -0.005, KNEE), (0.1, 0.1, 0.1), 8, 6), trouser_mat, "Shin." + tag, uv=0.3)
        limb("Shin" + tag, (x * 0.95, 0, KNEE), (x * 0.92, 0, ANKLE + 0.2), 0.098, 0.075, trouser_mat, "Shin." + tag, folds=4)
        # Simple laced boots: a shaft, the foot, a sole.
        K.finish(K.lathe("BootShaft" + tag, [(0.082, ANKLE + 0.24), (0.082, ANKLE + 0.12), (0.074, ANKLE)], 10, caps=False,
                         center=(x * 0.92, 0, 0)), boot_mat, "Shin." + tag, solid=0.01, uv=0.25)
        K.finish(K.blob("Boot" + tag, (x * 0.92, -0.07, ANKLE * 0.8), (0.082, 0.165, 0.085), 10, 6), boot_mat, "Foot." + tag, uv=0.25)
        K.finish(K.block("Sole" + tag, (x * 0.92, -0.07, 0.016), (0.14, 0.3, 0.032)), sole_mat, "Foot." + tag, style="hard", bevel=0.012,
                 uv=0.25, planar=False)
        if cuff_mat:
            K.finish(K.lathe("TrouserCuff" + tag, [(0.072, ANKLE + 0.27), (0.078, ANKLE + 0.24), (0.074, ANKLE + 0.21)], 10, caps=False,
                             center=(x * 0.92, 0, 0)), cuff_mat, "Shin." + tag, solid=0.008, uv=0.25)


def arms(m, sleeve_mat, rolled=True, cuff_mat=None, shoulder_pad=None):
    for side, tag in ((1, "L"), (-1, "R")):
        sh = Vector((side * SHOULDER_X, 0.0, SHOULDER))
        elbow = Vector((side * (SHOULDER_X + 0.06), 0.02, SHOULDER - 0.5))
        wrist = Vector((side * (SHOULDER_X + 0.08), -0.02, SHOULDER - 0.94))
        K.finish(K.blob("Shoulder" + tag, sh + Vector((-side * 0.02, 0, 0.0)), (0.1, 0.095, 0.075), 8, 6), shoulder_pad or sleeve_mat, "Spine", uv=0.3)
        if rolled:
            limb("UpperSleeve" + tag, sh, elbow + (sh - elbow).normalized() * 0.06, 0.088, 0.078, sleeve_mat, "UpperArm." + tag, folds=4)
            roll = elbow + (sh - elbow).normalized() * 0.07
            K.finish(K.blob("SleeveRoll" + tag, roll, (0.088, 0.088, 0.04), 10, 6), sleeve_mat, "UpperArm." + tag, uv=0.2)
            K.finish(K.blob("Elbow" + tag, elbow, (0.058, 0.058, 0.06), 8, 6), m["skin"], "LowerArm." + tag, uv=0.25)
            limb("Forearm" + tag, elbow, wrist, 0.058, 0.044, m["skin"], "LowerArm." + tag, uv=0.25)
        else:
            limb("UpperSleeve" + tag, sh, elbow, 0.09, 0.08, sleeve_mat, "UpperArm." + tag, folds=4)
            K.finish(K.blob("Elbow" + tag, elbow, (0.08, 0.08, 0.075), 8, 6), sleeve_mat, "LowerArm." + tag, uv=0.3)
            limb("LowerSleeve" + tag, elbow, wrist + (elbow - wrist).normalized() * 0.03, 0.078, 0.066, sleeve_mat, "LowerArm." + tag, folds=4)
            if cuff_mat:
                K.finish(K.lathe("Cuff" + tag, [(0.07, 0.0), (0.072, -0.04)], 10, caps=False,
                                 matrix=Matrix.Translation(wrist + (elbow - wrist).normalized() * 0.05)
                                 @ Vector((0, 0, -1)).rotation_difference((wrist - elbow).normalized()).to_matrix().to_4x4()),
                         cuff_mat, "LowerArm." + tag, solid=0.008, uv=0.2)
        hand = wrist + (wrist - elbow).normalized() * 0.08
        K.finish(K.blob("Hand" + tag, hand, (0.052, 0.036, 0.085), 8, 6), m["skin"], "LowerArm." + tag, uv=0.25)
        K.finish(K.blob("Thumb" + tag, hand + Vector((-side * 0.035, -0.025, 0.025)), (0.016, 0.016, 0.034), 6, 4), m["skin"], "LowerArm." + tag, uv=0.25)
    return {"shoulder": SHOULDER_X}


def apron(m, canvas, strap, metal, pocket_items=True):
    """A craftsman/botanist apron: bib, two skirt halves (they follow the
    thighs when sitting), pockets, leather straps crossing at the back,
    brass rivets and buckles."""
    def chest_r(z):
        return 0.27 if z > 1.9 else 0.25
    K.finish(bc.panel("ApronBib", WAIST, CHEST + 0.14, -math.pi / 2, math.radians(32), lambda z: chest_r(z) + 0.02, 4, 6), canvas, "Spine",
             style="hard", solid=0.01, bevel=0.003, uv=0.4, planar=False)
    for side, tag in ((1, "L"), (-1, "R")):
        center = -math.pi / 2 + side * math.radians(20)
        K.finish(bc.panel("ApronSkirt" + tag, KNEE + 0.08, WAIST - 0.02, center, math.radians(24), lambda z: 0.27 + (WAIST - z) * 0.06, 6, 4),
                 canvas, "Thigh." + tag, style="hard", solid=0.01, bevel=0.003, uv=0.4, planar=False)
        pocket_c = -math.pi / 2 + side * math.radians(22)
        K.finish(bc.panel("ApronPocket" + tag, HIP - 0.06, HIP + 0.12, pocket_c, math.radians(12), lambda z: 0.3 + (WAIST - z) * 0.06, 3, 3),
                 canvas, "Thigh." + tag, style="hard", solid=0.008, bevel=0.003, uv=0.4, planar=False)
        for dz in (HIP + 0.1, HIP - 0.04):
            p = Vector((0.3 * math.cos(pocket_c + side * 0.2), 0.3 * math.sin(pocket_c + side * 0.2) - 0.012, dz))
            K.finish(K.blob("Rivet", p, (0.01, 0.006, 0.01), 6, 4), metal, "Thigh." + tag, uv=0.1)
        top = Vector((side * 0.13, -0.29, CHEST + 0.13))
        back = Vector((-side * 0.16, 0.24, WAIST + 0.05))
        K.finish(K.tube("Strap" + tag, K.curve(top, Vector((side * 0.17, 0.02, SHOULDER + 0.06)), back, 8), [0.045] * 8, [0.01] * 8, sides=4),
                 strap, "Spine", uv=0.2)
        hc.buckle(metal, top + Vector((0, -0.012, 0.0)), 0.03, ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "Spine")
    K.finish(K.lathe("ApronTie", [(0.27, WAIST - 0.02), (0.275, WAIST + 0.02)], 16, caps=False), strap, "Spine", solid=0.008, uv=0.2)
    if pocket_items:
        leaf = K.pbr("Herb", "leaf", c1=(0.4, 0.68, 0.32), c2=(0.24, 0.46, 0.2), sss=0.3, tex=256)
        base = Vector((0.12, -0.33, HIP + 0.1))
        for k in range(3):
            tip = base + Vector((-0.03 + 0.03 * k, -0.01, 0.12 + 0.02 * k))
            K.finish(K.tube("Herb", K.curve(base, (base + tip) * 0.5 + Vector((0.01, 0, 0)), tip, 5), [0.02, 0.035, 0.035, 0.022, 0.006], sides=5), leaf,
                     "Thigh.L", uv=0.1)
        tool = Vector((-0.13, -0.33, HIP + 0.1))
        K.finish(K.tube("Trowel", [tool, tool + Vector((0.0, -0.005, 0.16))], [0.022, 0.022], sides=6), strap, "Thigh.R", uv=0.1)
        K.finish(K.blob("TrowelBlade", tool + Vector((0, -0.006, 0.2)), (0.03, 0.006, 0.05), 6, 4), metal, "Thigh.R", uv=0.1)


# ============================================================ characters ====

def build_seller(variant="ines"):
    if variant == "ines":
        m = face_mats((0.9, 0.7, 0.57), (0.86, 0.65, 0.52), (0.42, 0.28, 0.15), (0.22, 0.13, 0.07), (0.3, 0.18, 0.1))
        hair = K.pbr("Hair", "hair", c1=(0.36, 0.2, 0.12), c2=(0.2, 0.1, 0.06), strands=120)
        hair2 = K.pbr("Hair2", "hair", c1=(0.5, 0.29, 0.17), c2=(0.3, 0.16, 0.09), strands=120)
        shirt = K.pbr("Shirt", "cloth", c1=(0.95, 0.92, 0.84), c2=(0.85, 0.8, 0.7), weave=110)
        canvas = K.pbr("Outfit", "cloth", c1=(0.5, 0.58, 0.42), c2=(0.38, 0.45, 0.3), weave=50)
        # Clean dark indigo jeans under the sage botanist's apron.
        trousers = K.pbr("Trousers", "cloth", c1=(0.24, 0.3, 0.42), c2=(0.16, 0.2, 0.3), weave=80)
        c = {"eye_w": 0.025, "eye_h": 0.03, "brow_w": 0.01, "mouth_w": 0.026, "ex": 0.062, "ez": 0.0, "smile": 0.004}
        style = "bun"
    else:
        m = face_mats((0.78, 0.58, 0.44), (0.72, 0.52, 0.38), (0.3, 0.42, 0.3), (0.16, 0.24, 0.16), (0.22, 0.14, 0.1))
        hair = K.pbr("Hair", "hair", c1=(0.22, 0.14, 0.1), c2=(0.12, 0.08, 0.05), strands=120)
        hair2 = K.pbr("Hair2", "hair", c1=(0.32, 0.2, 0.13), c2=(0.18, 0.1, 0.06), strands=120)
        shirt = K.pbr("Shirt", "cloth", c1=(0.62, 0.68, 0.8), c2=(0.5, 0.56, 0.68), weave=110)
        canvas = K.pbr("Outfit", "cloth", c1=(0.62, 0.46, 0.3), c2=(0.48, 0.34, 0.2), weave=50)
        trousers = K.pbr("Trousers", "cloth", c1=(0.26, 0.28, 0.24), c2=(0.18, 0.2, 0.16), weave=80)
        c = {"eye_w": 0.022, "eye_h": 0.026, "brow_w": 0.013, "mouth_w": 0.028, "ex": 0.062, "ez": 0.0, "smile": 0.004}
        style = "beard"
    leather = K.pbr("Leather", "leather", c1=(0.5, 0.31, 0.18), c2=(0.33, 0.19, 0.1))
    boots = K.pbr("Boots", "leather", c1=(0.4, 0.25, 0.15), c2=(0.26, 0.15, 0.09))
    sole = K.pbr("Sole", "leather", c1=(0.2, 0.14, 0.1), c2=(0.12, 0.08, 0.06), tex=256)
    brass = K.pbr("Brass", "metal", c1=(0.95, 0.76, 0.42), c2=(0.72, 0.53, 0.27), rough=0.22, tex=256)
    build_head(c, m, hair, hair2, style)
    torso(m, shirt, [(0.05, NECK - 0.02), (0.15, NECK - 0.04), (0.28, SHOULDER - 0.04), (0.285, CHEST + 0.05), (0.24, CHEST - 0.1),
                     (0.215, WAIST + 0.05), (0.225, WAIST - 0.05), (0.24, HIP + 0.05), (0.2, HIP - 0.06), (0.05, HIP - 0.1)])
    # Shirt collar and placket.
    for side in (-1, 1):
        K.finish(K.blob("CollarPoint", (side * 0.05, -0.15, NECK - 0.05), (0.06, 0.012, 0.045), 8, 4,
                        (Vector((1, 0, -side * 0.5)).normalized(), Vector((0, 1, 0.2)).normalized(), Vector((side * 0.5, -0.2, 1)).normalized())),
                 shirt, "Spine", uv=0.2)
    for k in range(4):
        K.finish(K.blob("Button", (0, -0.27, CHEST + 0.04 - k * 0.1), (0.012, 0.008, 0.012), 6, 4), brass, "Spine", uv=0.1)
    K.finish(K.lathe("Belt", [(0.235, WAIST - 0.05), (0.24, WAIST - 0.02), (0.235, WAIST + 0.01)], 16, caps=False), leather, "Hips", solid=0.012, uv=0.2)
    hc.buckle(brass, (0, -0.25, WAIST - 0.02), 0.035, ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "Hips")
    legs(m, trousers, boots, sole)
    dims = arms(m, shirt, rolled=True)
    apron(m, canvas, leather, brass)
    return dims


def build_director():
    m = face_mats((0.92, 0.74, 0.62), (0.88, 0.69, 0.57), (0.36, 0.48, 0.6), (0.2, 0.28, 0.38), (0.55, 0.5, 0.46))
    hair = K.pbr("Hair", "hair", c1=(0.62, 0.57, 0.52), c2=(0.42, 0.38, 0.34), strands=130)
    hair2 = K.pbr("Hair2", "hair", c1=(0.76, 0.72, 0.68), c2=(0.54, 0.5, 0.46), strands=130)
    shirt = K.pbr("Shirt", "cloth", c1=(0.96, 0.94, 0.88), c2=(0.86, 0.84, 0.78), weave=120)
    jacket = K.pbr("Jacket", "cloth", c1=(0.26, 0.24, 0.32), c2=(0.17, 0.16, 0.22), weave=40, scale=5.0)
    vest = K.pbr("Outfit", "cloth", c1=(0.56, 0.4, 0.26), c2=(0.38, 0.26, 0.16), weave=36, scale=6.0)
    trousers = K.pbr("Trousers", "cloth", c1=(0.3, 0.28, 0.27), c2=(0.2, 0.19, 0.18), weave=90)
    gold = K.pbr("Brass", "metal", c1=(0.98, 0.8, 0.42), c2=(0.78, 0.58, 0.28), rough=0.2, tex=256)
    lens = K.pbr("Lens", "smooth", c1=(0.88, 0.94, 1.0), c2=(0.78, 0.86, 0.95), rough=0.04, alpha=0.3, tex=256)
    tie = K.pbr("Tie", "cloth", c1=(0.5, 0.18, 0.2), c2=(0.36, 0.12, 0.14), weave=80, tex=256)
    shoes = K.pbr("Boots", "leather", c1=(0.24, 0.15, 0.1), c2=(0.14, 0.09, 0.06))
    sole = K.pbr("Sole", "leather", c1=(0.14, 0.1, 0.08), c2=(0.08, 0.06, 0.05), tex=256)
    c = {"eye_w": 0.022, "eye_h": 0.026, "brow_w": 0.015, "mouth_w": 0.03, "ex": 0.062, "ez": 0.0, "smile": 0.009}
    build_head(c, m, hair, hair2, "neat")
    # Neat moustache.
    for side in (-1, 1):
        a, _n = hc.head_point(side * 0.006, -0.09, 0.012)
        K.finish(K.tube("Moustache", K.curve(a, a + Vector((side * 0.03, -0.01, -0.006)), a + Vector((side * 0.055, -0.004, -0.018)), 5),
                        [0.02, 0.024, 0.02, 0.013, 0.005], [0.012, 0.014, 0.012, 0.008, 0.004], sides=6), hair, "Head", uv=0.12)
    # Round brass spectacles.
    for side in (-1, 1):
        p, n = hc.head_point(side * 0.062, 0.0, 0.03)
        ax, az = hc.frame(n)
        ring = [p + ax * math.cos(a) * 0.034 + az * math.sin(a) * 0.034 for a in (k * math.tau / 12 for k in range(13))]
        K.finish(K.tube("Rim", ring, [0.007] * 13, [0.005] * 13, sides=5, up=tuple(n), caps=False), gold, "Head", uv=0.1)
        K.finish(K.blob("Lens", p + n * 0.002, (0.031, 0.002, 0.031), 10, 6, (ax, -n, az)), lens, "Head", uv=0.1)
        K.finish(K.tube("Temple", [p + ax * side * 0.034, Vector((side * 0.165, 0.0, HEAD + 0.01)), Vector((side * 0.17, 0.06, HEAD - 0.01))],
                        [0.006] * 3, sides=4), gold, "Head", uv=0.1)
    # Upright, structured silhouette: broad chest, defined waist.
    torso(m, shirt, [(0.05, NECK - 0.02), (0.16, NECK - 0.04), (0.29, SHOULDER - 0.04), (0.29, CHEST + 0.05), (0.26, CHEST - 0.1),
                     (0.235, WAIST + 0.05), (0.235, WAIST - 0.05), (0.245, HIP + 0.05), (0.2, HIP - 0.06), (0.05, HIP - 0.1)], folds=0)
    # Fitted waistcoat (two front panels open in a V) and an open jacket.
    vest_r = lambda z: (0.3 if z > CHEST - 0.1 else 0.255) + 0.012
    for side in (-1, 1):
        a0 = -math.pi / 2 + side * math.radians(9)
        K.finish(bc.panel("Waistcoat", HIP + 0.02, CHEST + 0.06, a0 + side * math.radians(80), math.radians(80), vest_r, 6, 8), vest, "Spine",
                 style="hard", solid=0.012, bevel=0.003, uv=0.35, planar=False)
        a1 = -math.pi / 2 + side * math.radians(40)
        K.finish(bc.panel("JacketFront", HIP - 0.12, SHOULDER - 0.02, a1 + side * math.radians(45), math.radians(52), lambda z: vest_r(z) + 0.03, 7, 7),
                 jacket, "Spine", style="hard", solid=0.016, bevel=0.004, uv=0.35, planar=False)
        # Lapels.
        K.finish(K.blob("Lapel", (side * 0.12, -0.3, CHEST + 0.02), (0.06, 0.012, 0.16), 8, 4,
                        (Vector((1, 0, side * 0.35)).normalized(), Vector((0, 1, 0)), Vector((-side * 0.35, 0, 1)).normalized())), jacket, "Spine",
                 uv=0.3)
    K.finish(bc.panel("JacketBack", HIP - 0.12, SHOULDER - 0.02, math.pi / 2, math.radians(95), lambda z: vest_r(z) + 0.03, 7, 9), jacket, "Spine",
             style="hard", solid=0.016, bevel=0.004, uv=0.35, planar=False)
    for k in range(4):
        z = HIP + 0.1 + k * 0.1
        K.finish(K.blob("Button", (0, -vest_r(z) - 0.012, z), (0.014, 0.009, 0.014), 8, 6), gold, "Spine", uv=0.1)
    K.finish(K.tube("Tie", [Vector((0, -0.16, NECK - 0.06)), Vector((0, -0.28, CHEST)), Vector((0, -0.3, CHEST - 0.12))], [0.05, 0.065, 0.05],
                    [0.012] * 3, sides=4), tie, "Spine", uv=0.15)
    for side in (-1, 1):
        K.finish(K.blob("CollarPoint", (side * 0.05, -0.16, NECK - 0.05), (0.055, 0.012, 0.04), 8, 4,
                        (Vector((1, 0, -side * 0.5)).normalized(), Vector((0, 1, 0.2)).normalized(), Vector((side * 0.5, -0.2, 1)).normalized())),
                 shirt, "Spine", uv=0.2)
    for k in range(7):                                                   # pocket-watch chain
        t = k / 6
        z = HIP + 0.2 - 0.04 * math.sin(math.pi * t)
        K.finish(K.blob("Chain", (0.03 + 0.15 * t, -vest_r(z) - 0.014, z), (0.007, 0.007, 0.007), 6, 4), gold, "Spine", uv=0.1)
    legs(m, trousers, shoes, sole, cuff_mat=trousers)
    dims = arms(m, jacket, rolled=False, cuff_mat=shirt, shoulder_pad=jacket)
    return dims


def build_customer(variant="a"):
    if variant == "a":
        m = face_mats((0.93, 0.76, 0.66), (0.89, 0.7, 0.6), (0.3, 0.45, 0.62), (0.16, 0.26, 0.38), (0.45, 0.28, 0.16))
        hair = K.pbr("Hair", "hair", c1=(0.6, 0.36, 0.2), c2=(0.38, 0.2, 0.1), strands=120)
        hair2 = K.pbr("Hair2", "hair", c1=(0.72, 0.46, 0.26), c2=(0.48, 0.28, 0.14), strands=120)
        top = K.pbr("Outfit", "cloth", c1=(0.82, 0.5, 0.42), c2=(0.66, 0.38, 0.3), weave=40)
        under = K.pbr("Shirt", "cloth", c1=(0.94, 0.9, 0.82), c2=(0.84, 0.8, 0.72), weave=110)
        trousers = K.pbr("Trousers", "cloth", c1=(0.3, 0.32, 0.42), c2=(0.2, 0.22, 0.3), weave=80)
        c = {"eye_w": 0.025, "eye_h": 0.03, "brow_w": 0.01, "mouth_w": 0.026, "ex": 0.062, "ez": 0.0, "smile": 0.006}
        style = "long"
    else:
        m = face_mats((0.72, 0.52, 0.38), (0.66, 0.46, 0.33), (0.34, 0.24, 0.14), (0.18, 0.12, 0.06), (0.16, 0.1, 0.07))
        hair = K.pbr("Hair", "hair", c1=(0.16, 0.11, 0.08), c2=(0.08, 0.05, 0.04), strands=120)
        hair2 = K.pbr("Hair2", "hair", c1=(0.26, 0.17, 0.12), c2=(0.14, 0.09, 0.06), strands=120)
        top = K.pbr("Outfit", "cloth", c1=(0.36, 0.48, 0.38), c2=(0.26, 0.36, 0.28), weave=40)
        under = K.pbr("Shirt", "cloth", c1=(0.88, 0.84, 0.76), c2=(0.78, 0.74, 0.66), weave=110)
        trousers = K.pbr("Trousers", "cloth", c1=(0.42, 0.34, 0.26), c2=(0.3, 0.24, 0.18), weave=80)
        c = {"eye_w": 0.022, "eye_h": 0.026, "brow_w": 0.013, "mouth_w": 0.028, "ex": 0.062, "ez": 0.0, "smile": 0.006}
        style = "short"
    boots = K.pbr("Boots", "leather", c1=(0.36, 0.24, 0.16), c2=(0.22, 0.14, 0.09))
    sole = K.pbr("Sole", "leather", c1=(0.18, 0.13, 0.1), c2=(0.1, 0.07, 0.05), tex=256)
    knit = K.pbr("Scarf", "cloth", c1=(0.86, 0.72, 0.36), c2=(0.7, 0.56, 0.24), weave=30, tex=256)
    build_head(c, m, hair, hair2, style)
    torso(m, under, [(0.05, NECK - 0.02), (0.15, NECK - 0.04), (0.28, SHOULDER - 0.04), (0.285, CHEST + 0.05), (0.24, CHEST - 0.1),
                     (0.22, WAIST + 0.05), (0.225, WAIST - 0.05), (0.24, HIP + 0.05), (0.2, HIP - 0.06), (0.05, HIP - 0.1)], folds=0)
    # A cardigan / jacket open at the front, with a knitted scarf.
    r = lambda z: (0.285 if z > CHEST - 0.1 else 0.245) + 0.02
    for side in (-1, 1):
        a1 = -math.pi / 2 + side * math.radians(30)
        K.finish(bc.panel("CoatFront", HIP - 0.1, SHOULDER - 0.02, a1 + side * math.radians(55), math.radians(62), r, 7, 7), top, "Spine",
                 style="hard", solid=0.016, bevel=0.004, uv=0.35, planar=False)
    K.finish(bc.panel("CoatBack", HIP - 0.1, SHOULDER - 0.02, math.pi / 2, math.radians(95), r, 7, 9), top, "Spine", style="hard", solid=0.016,
             bevel=0.004, uv=0.35, planar=False)
    K.finish(K.lathe("Scarf", [(0.12, NECK - 0.1), (0.17, NECK - 0.07), (0.15, NECK + 0.02), (0.1, NECK + 0.03)], 12, folds=6, fold_depth=0.08, closed=True),
             knit, "Spine", uv=0.2)
    K.finish(K.tube("ScarfEnd", [Vector((0.08, -0.17, NECK - 0.08)), Vector((0.1, -0.26, CHEST)), Vector((0.11, -0.28, CHEST - 0.18))], [0.08, 0.08, 0.07],
                    [0.02] * 3, sides=4), knit, "Spine", uv=0.2)
    legs(m, trousers, boots, sole)
    dims = arms(m, top, rolled=False, cuff_mat=under)
    return dims


# ======================================================== rig and actions ====

def build_rig(body):
    """Bones in metres (the body is already scaled)."""
    s = SCALE
    data = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", data)
    bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, parent=None, length=0.08):
        b = data.edit_bones.new(name)
        b.head = Vector(head) * s
        b.tail = b.head + Vector((0, 0, length))
        b.roll = 0.0
        if parent:
            b.parent = data.edit_bones[parent]
            b.use_connect = False

    bone("Root", (0, 0, 0))
    bone("Hips", (0, 0, HIP), "Root")
    bone("Spine", (0, 0, WAIST), "Hips", 0.2)
    bone("Neck", (0, 0, NECK - 0.06), "Spine")
    bone("Head", (0, 0, HEAD - 0.16), "Neck", 0.2)
    for side, tag in ((1, "L"), (-1, "R")):
        bone("UpperArm." + tag, (side * SHOULDER_X, 0, SHOULDER), "Spine")
        bone("LowerArm." + tag, (side * (SHOULDER_X + 0.06), 0.02, SHOULDER - 0.5), "UpperArm." + tag)
        bone("Thigh." + tag, (side * HIP_X, 0, HIP), "Hips")
        bone("Shin." + tag, (side * HIP_X * 0.95, 0, KNEE), "Thigh." + tag)
        bone("Foot." + tag, (side * HIP_X * 0.92, 0, ANKLE), "Shin." + tag)
    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    modifier = body.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig
    return rig


def animate(rig, upright=False, desk=False):
    tau = 2 * math.pi
    # Thighs slope down a little from the seat to the knee, as on a real
    # chair (a seat is higher than the knee): the shins stay vertical.
    KNEE_SLOPE = 0.17
    sit_drop = (HIP - KNEE) * SCALE      # hips down to knee height: thighs level
    thigh = (HIP - KNEE) * SCALE

    def idle(p):
        s, s2 = math.sin(tau * p), math.sin(2 * tau * p)
        lean = -0.03 if upright else 0.0
        return {"Hips": ((0, 0, 0), 0.004 * s2), "Spine": ((lean + 0.015 * s, 0, 0), 0.0), "Head": ((0.02 * math.sin(tau * p + 1), 0.04 * s, 0), 0.0),
                "UpperArm.L": ((0.03 * s, 0, 0.06), 0.0), "UpperArm.R": ((0.03 * s, 0, -0.06), 0.0),
                "LowerArm.L": ((-0.12, 0, 0), 0.0), "LowerArm.R": ((-0.12, 0, 0), 0.0)}

    def walk(p):
        s, c = math.sin(tau * p), math.cos(tau * p)
        return {"Hips": ((0, 0.05 * s, 0), 0.02 * abs(c)), "Spine": ((0.03, -0.06 * s, 0), 0.0), "Head": ((-0.02, 0.05 * s, 0), 0.0),
                "Thigh.L": ((0.5 * s, 0, 0), 0.0), "Thigh.R": ((-0.5 * s, 0, 0), 0.0),
                "Shin.L": ((max(0.0, 0.7 * s) + 0.1, 0, 0), 0.0), "Shin.R": ((max(0.0, -0.7 * s) + 0.1, 0, 0), 0.0),
                "Foot.L": ((-0.2 * s, 0, 0), 0.0), "Foot.R": ((0.2 * s, 0, 0), 0.0),
                "UpperArm.L": ((-0.4 * s, 0, 0.06), 0.0), "UpperArm.R": ((0.4 * s, 0, -0.06), 0.0),
                "LowerArm.L": ((-0.25, 0, 0), 0.0), "LowerArm.R": ((-0.25, 0, 0), 0.0)}

    def sit(p):
        s = math.sin(tau * p)
        # Pelvis down and back so the knees sit above the feet; thighs level,
        # shins vertical (knees at 90 degrees), feet flat; relaxed arms with
        # the forearms on the thighs, the back upright.
        return {"Hips": ((0, 0, 0), -sit_drop), "Spine": ((0.04 + 0.01 * s, 0, 0), 0.0), "Head": ((-0.04, 0.03 * s, 0), 0.0),
                "Thigh.L": ((-math.pi / 2 + KNEE_SLOPE, 0, 0.04), 0.0), "Thigh.R": ((-math.pi / 2 + KNEE_SLOPE, 0, -0.04), 0.0),
                "Shin.L": ((math.pi / 2 - KNEE_SLOPE, 0, -0.04), 0.0), "Shin.R": ((math.pi / 2 - KNEE_SLOPE, 0, 0.04), 0.0),
                "UpperArm.L": ((-0.22, 0, 0.1), 0.0), "UpperArm.R": ((-0.22, 0, -0.1), 0.0),
                "LowerArm.L": ((-1.05, 0, -0.12), 0.0), "LowerArm.R": ((-1.05, 0, 0.12), 0.0)}

    def sit_desk(p):
        # Seated at a desk (the director): back upright with a slight lean
        # in, upper arms forward, forearms level so the hands rest flat on
        # the desk top, either side of the laptop (arms opened a little,
        # forearms angled in), never through it.
        s = math.sin(tau * p)
        pose = sit(p)
        pose["Spine"] = ((0.1 + 0.01 * s, 0, 0), 0.0)
        pose["Head"] = ((0.08, 0.03 * s, 0), 0.0)
        pose["UpperArm.L"] = ((-0.95, 0, 0.3), 0.0)
        pose["UpperArm.R"] = ((-0.95, 0, -0.3), 0.0)
        pose["LowerArm.L"] = ((-0.62 - 0.02 * s, 0, -0.38), 0.0)
        pose["LowerArm.R"] = ((-0.62 + 0.02 * s, 0, 0.38), 0.0)
        return pose

    # In Sit the Root stays on the floor; the pelvis is shifted back by the
    # thigh's length so the feet land where they stood.
    def sit_root(p):
        pose = sit_desk(p) if desk else sit(p)
        pose["Root"] = ((0, 0, 0), 0.0)
        return pose

    action(rig, "Idle", 48, idle)
    action(rig, "Walk", 24, walk)
    action(rig, "Sit", 48, sit_root, back=thigh)


def action(rig, name, length, pose_at, back=0.0):
    """Like blender_characters.action, plus an optional backward shift of
    the Hips (bone-local Z is world -Y, the character's back is +Y: a
    negative local Z moves it back)."""
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    for frame in range(0, length + 1, 3):
        pose = pose_at(frame / length)
        for pb in rig.pose.bones:
            rot, lift = pose.get(pb.name, ((0, 0, 0), 0.0))
            pb.rotation_euler = rot
            z_back = -back if (pb.name == "Hips" and back) else 0.0
            pb.location = (0, lift, z_back)
            pb.keyframe_insert("rotation_euler", frame=frame)
            pb.keyframe_insert("location", frame=frame)
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, act)
    rig.animation_data.action = None


# ================================================================= export ====

def export(file_name, build, rename=None, upright=False, desk=False):
    K.reset()
    hc.FEAT.clear()
    build()
    body = K.join(K.PARTS, "Body")
    hc.add_shape_keys(body, ("Happy", "Surprised", "Concerned", "Blink", "Frown"))
    for old, new in (rename or {}).items():
        key = body.data.shape_keys.key_blocks.get(old)
        if key:
            key.name = new
    # Kit units -> metres (shape keys follow).
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    body.scale = (SCALE, SCALE, SCALE)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    rig = build_rig(body)
    animate(rig, upright, desk)
    K.export(os.path.join(OUT, file_name))
    print("SHAPES", file_name, [k.name for k in body.data.shape_keys.key_blocks], len(body.data.materials), "materials")


if __name__ == "__main__":
    which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["seller"]
    if "seller" in which:
        export("char_seller_nat.glb", lambda: build_seller("ines"), {"Happy": "Happy_Smile"})
    if "seller_b" in which:
        export("char_seller_b.glb", lambda: build_seller("b"), {"Happy": "Happy_Smile"})
    if "director" in which:
        export("char_director.glb", build_director, {"Happy": "Happy_Smile"}, upright=True, desk=True)
    if "customer_a" in which:
        export("customer_person.glb", lambda: build_customer("a"))
    if "customer_b" in which:
        export("customer_person_b.glb", lambda: build_customer("b"))
