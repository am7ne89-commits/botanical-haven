"""High-detail characters for Botanical Haven, built with tools/hq_kit.py
(subdivided cages, bevels, baked procedural PBR textures). Run from the
project root:

    blender --background --factory-startup --python tools/blender_hq_characters.py

  char_shopkeeper      the apothecary: sculpted face, layered auburn
                       hair in a loose top bun with a botanical leaf clip, oatmeal knit
                       jumper, sage chinos, trainers, linen botanist's apron
                       with pruning shears and plant labels
  char_customer_mage   an old travelling mage: long layered white beard,
                       bushy brows, round brass spectacles, star-woven blue
                       robe and wide hat, satchel with scrolls and a vial

Faces: a head sculpted with eye sockets, a nose bridge, cheekbones and a
chin; layered eyeballs (white, textured iris, pupil, two catchlights) under
real eyelid shells with lash lines; tube brows; upper and lower lips over a
mouth cavity; blush. Shape keys for Godot: Neutral, Happy, Surprised,
Concerned. Rig and actions (Idle, Walk, Sit) as the other characters.

Coordinates: Z up, facing -Y (Godot +Z), feet on Z = 0, ~1.42 m tall.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import hq_kit as K  # noqa: E402
import blender_characters as bc  # noqa: E402

OUT = os.path.join(os.getcwd(), "assets", "models")
HEAD_C = Vector((0.0, 0.0, 1.02))
RX, RY, RZ = 0.215, 0.2, 0.2
FEAT = {}
## Game resolution of the small metal pieces (buckles and their prongs).
BUCKLE_DECIMATE = 0.25


# =================================================================== head ====

def head_point(x, dz, out=0.0):
    y = -RY * math.sqrt(max(0.0, 1.0 - (x / RX) ** 2 - (dz / RZ) ** 2))
    n = Vector((x / RX ** 2, y / RY ** 2, dz / RZ ** 2)).normalized()
    return HEAD_C + Vector((x, y, dz)) + n * out, n


def head_dir(azimuth, elevation, out=0.0):
    a, e = math.radians(azimuth), math.radians(elevation)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    t = 1.0 / math.sqrt((d.x / RX) ** 2 + (d.y / RY) ** 2 + (d.z / RZ) ** 2)
    p = d * t
    n = Vector((p.x / RX ** 2, p.y / RY ** 2, p.z / RZ ** 2)).normalized()
    return HEAD_C + p + n * out, n


def frame(n, tilt=0.0):
    ax_x = Vector((0, 0, 1)).cross(n).normalized()
    ax_z = n.cross(ax_x).normalized()
    if tilt:
        c, s = math.cos(tilt), math.sin(tilt)
        ax_x, ax_z = ax_x * c + ax_z * s, ax_z * c - ax_x * s
    return ax_x, ax_z


def register(group, center, ax_x, ax_z, sx, sz):
    if group not in FEAT:
        FEAT[group] = (Vector(center), ax_x, ax_z, sx, sz)


def build_head(c, mats):
    head = K.blob("Head", HEAD_C, (RX, RY, RZ), 14, 8)
    head = K.finish(head, mats["skin"], "Head", uv=0.25)
    ex, ez = 0.072, -0.025
    strokes = []
    for side in (-1, 1):
        p, _n = head_point(side * ex, ez)
        strokes.append((p, 0.06, -0.016))                      # eye sockets
        strokes.append((head_point(side * 0.075, 0.062)[0], 0.05, 0.006))   # brow ridge
        strokes.append((head_point(side * 0.105, -0.07)[0], 0.065, 0.009))  # cheekbones
    for k in range(5):                                          # nose bridge
        strokes.append((head_point(0, 0.01 - k * 0.014)[0], 0.026, 0.007))
    strokes.append((head_point(0, -0.06)[0], 0.032, 0.012))    # nose tip
    strokes.append((head_point(0, -0.152)[0], 0.06, 0.006))    # chin
    strokes.append((head_point(0, -0.108)[0], 0.035, -0.004))  # lip groove
    K.sculpt(head, strokes)
    for side in (-1, 1):
        K.finish(K.blob("Ear", (side * 0.205, 0.01, 1.0), (0.032, 0.022, 0.044), 8, 6), mats["skin"], "Head", uv=0.25)
    K.finish(K.blob("NoseTip", head_point(0, -0.062, 0.004)[0], (0.02, 0.016, 0.015), 8, 6), mats["skin"], "Head", uv=0.25)
    K.finish(K.lathe("Neck", [(0.04, 0.76), (0.042, 0.84), (0.05, 0.88)], 10, caps=False), mats["skin"], "Head", uv=0.25)


def build_face(c, mats):
    ex, ez = c.get("ex", 0.072), c.get("ez", -0.025)
    ew, eh = c.get("eye_w", 0.03), c.get("eye_h", 0.04)
    for side, tag in ((1, "L"), (-1, "R")):
        p, n = head_point(side * ex, ez, 0.0)
        ax_x, ax_z = frame(n)
        center = p - n * 0.008
        group = "F_Eye" + tag
        register(group, center, ax_x, ax_z, ew, eh)
        axes = (ax_x, -n, ax_z)
        K.finish(K.blob("EyeWhite" + tag, center, (ew, 0.02, eh), 10, 8, axes), mats["white"], "Head", groups=(group,))
        iris_c = center + n * 0.0165
        iris = K.blob("Iris" + tag, iris_c, (ew * 0.64, 0.005, eh * 0.68), 10, 6, axes)
        K.finish(iris, mats["iris"], "Head", groups=(group,),
                 uv_fn=lambda o, c=iris_c, a=ax_x, z=ax_z: K.planar_uv(o, c, a, z, ew * 0.64, eh * 0.68))
        K.finish(K.blob("Pupil" + tag, iris_c + n * 0.004, (ew * 0.3, 0.003, eh * 0.34), 8, 6, axes), mats["pupil"], "Head", groups=(group,))
        K.finish(K.blob("Catch" + tag, iris_c + n * 0.008 - ax_x * ew * 0.25 + ax_z * eh * 0.28, (ew * 0.2, 0.002, eh * 0.18), 6, 4, axes),
                 mats["catch"], "Head", groups=(group,))
        K.finish(K.blob("Catch2" + tag, iris_c + n * 0.008 + ax_x * ew * 0.22 - ax_z * eh * 0.3, (ew * 0.09, 0.002, ew * 0.09), 6, 4, axes),
                 mats["catch"], "Head", groups=(group,))
        # Upper eyelid: the top of a shell round the eyeball, and a lash line.
        lid_group = "F_Lid" + tag
        register(lid_group, center, ax_x, ax_z, ew, eh)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=1.0)
        lid = bpy.context.active_object
        lid.name = "Lid" + tag
        bm = bmesh.new()
        bm.from_mesh(lid.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.55], context="VERTS")
        bm.to_mesh(lid.data)
        bm.free()
        lid.matrix_world = Matrix.Translation(center) @ Matrix((ax_x, -n, ax_z)).transposed().to_4x4() @ Matrix.Diagonal(
            (ew * 1.14, 0.026, eh * 1.12, 1.0))
        K.finish(lid, mats["skin"], "Head", solid=0.003, groups=(lid_group,), uv=0.25)
        lash = [center + ax_x * (ew * 1.05 * math.cos(a)) + ax_z * (eh * 0.6 + eh * 0.22 * math.sin(a)) + n * (0.018 * math.sin(a) + 0.006)
                for a in (math.pi * 0.05 + k * math.pi * 0.9 / 5 for k in range(6))]
        if side < 0:
            lash.reverse()
        K.finish(K.tube("Lash" + tag, lash, [0.004, 0.006, 0.007, 0.007, 0.006, 0.008 if side > 0 else 0.004], sides=5),
                 mats["lash"], "Head", groups=(lid_group,), uv=0.25)
        # Brows.
        brow_group = "F_Brow" + tag
        bp, bn = head_point(side * 0.08, 0.075, 0.006)
        bx, bz = frame(bn, -side * 0.14)
        register(brow_group, bp, bx, bz, 0.04, 0.01)
        width = c.get("brow_w", 0.012)
        pts = [bp + bx * (side * d) + bz * (0.008 * math.sin((d / 0.04 + 1) * math.pi / 2)) for d in (-0.04, -0.015, 0.012, 0.038)]
        K.finish(K.tube("Brow" + tag, pts, [width, width * 1.1, width * 0.85, width * 0.45], [0.008, 0.008, 0.006, 0.004], sides=6),
                 mats["brow"], "Head", groups=(brow_group,), uv=0.25)
        # Blush.
        blp, bln = head_point(side * 0.118, -0.075, -0.004)
        blx, blz = frame(bln)
        register("F_Blush" + tag, blp, blx, blz, 0.034, 0.018)
        K.finish(K.blob("Blush" + tag, blp, (0.034, 0.008, 0.019), 8, 6, (blx, -bln, blz)), mats["blush"], "Head", groups=("F_Blush" + tag,), uv=0.25)
    # Mouth: cavity, upper and lower lips.
    mp, mn = head_point(0, -0.105, 0.0)
    mx, mz = frame(mn)
    mw = c.get("mouth_w", 0.03)
    register("F_MouthIn", mp - mn * 0.004, mx, mz, mw, 0.008)
    register("F_LipU", mp + mz * 0.004, mx, mz, mw, 0.004)
    register("F_LipL", mp - mz * 0.004, mx, mz, mw, 0.004)
    K.finish(K.blob("MouthIn", mp - mn * 0.004, (mw * 0.92, 0.008, 0.008), 10, 6, (mx, -mn, mz)), mats["mouth_in"], "Head", groups=("F_MouthIn",))
    for name, dz, lift, group in (("LipU", 0.0035, 0.002, "F_LipU"), ("LipL", -0.0045, -0.003, "F_LipL")):
        pts = []
        for k in range(7):
            t = -1 + 2 * k / 6
            q, qn = head_point(t * mw, -0.105 + dz + lift * (1 - t * t) + c.get("smile", 0.0) * t * t, 0.003)
            pts.append(q)
        K.finish(K.tube(name, pts, [0.003, 0.005, 0.006, 0.0065, 0.006, 0.005, 0.003], [0.003, 0.004, 0.005, 0.005, 0.005, 0.004, 0.003], sides=6),
                 mats["lips"], "Head", groups=(group,), uv=0.25)


LID_ANGLE = {"Happy": 0.5, "Surprised": -0.15, "Concerned": 0.42, "Blink": 1.5, "Frown": 0.35}


def expression(key, group, co, c, ax, az, sx, sz):
    if group.startswith("F_Lid"):
        # Eyelids pivot round the eyeball (they close down over it).
        return c + Matrix.Rotation(LID_ANGLE.get(key, 0.0), 3, ax) @ (co - c)
    d = co - c
    u, w = d.dot(ax), d.dot(az)
    t = max(-1.0, min(1.0, u / sx))
    du = dw = 0.0
    kind = group[2:].rstrip("LR") if group not in ("F_LipU", "F_LipL", "F_MouthIn") else group[2:]
    if key == "Happy":
        if kind == "LipU":
            du, dw = u * 0.18, sx * (0.4 * t * t - 0.08)
        elif kind == "LipL":
            du, dw = u * 0.18, sx * (0.45 * t * t - 0.3)
        elif kind == "MouthIn":
            du, dw = u * 0.15, w * 1.4 + sx * (0.25 * t * t - 0.18)
        elif kind == "Brow":
            dw = 0.008
        elif kind == "Lid":
            dw = -0.012
        elif kind == "Eye":
            dw = -w * 0.14
        elif kind == "Blush":
            du, dw = u * 0.15, w * 0.15 + 0.004
    elif key == "Surprised":
        if kind == "LipU":
            du, dw = -u * 0.3, 0.004
        elif kind == "LipL":
            du, dw = -u * 0.3, -0.018 * (1 - t * t) - 0.004
        elif kind == "MouthIn":
            du, dw = -u * 0.3, w * 2.6 - 0.008
        elif kind == "Brow":
            dw = 0.02
        elif kind == "Lid":
            dw = 0.006
        elif kind == "Eye":
            du, dw = u * 0.08, w * 0.1
    elif key == "Blink":
        if kind == "Lid":
            dw = -0.004
        elif kind == "Eye":
            # The eye narrows to a line under the closing lid.
            dw = -w * 0.85
    elif key == "Frown":
        # Impatience: brows pulled down and in, mouth corners down, lips pressed.
        if kind == "LipU":
            du, dw = -u * 0.12, -sx * 0.3 * t * t
        elif kind == "LipL":
            du, dw = -u * 0.12, -sx * 0.32 * t * t + 0.002
        elif kind == "MouthIn":
            du, dw = -u * 0.2, -w * 0.6 - sx * 0.2 * t * t
        elif kind == "Brow":
            inner = t * (-1.0 if c.x >= 0 else 1.0)
            dw = -0.004 - 0.012 * inner
            du = -u * 0.1
        elif kind == "Blush":
            dw = -w * 0.3
    elif key == "Concerned":
        if kind == "LipU":
            du, dw = -u * 0.08, -sx * 0.18 * t * t
        elif kind == "LipL":
            du, dw = -u * 0.08, -sx * 0.22 * t * t + 0.001
        elif kind == "MouthIn":
            dw = -sx * 0.15 * t * t
        elif kind == "Brow":
            inner = t * (-1.0 if c.x >= 0 else 1.0)
            dw = 0.003 + 0.011 * inner
        elif kind == "Lid":
            dw = -0.01
        elif kind == "Eye":
            dw = -w * 0.06
        elif kind == "Blush":
            du, dw = -u * 0.2, -w * 0.2
    return co + ax * du + az * dw


def add_shape_keys(obj, keys=("Happy", "Surprised", "Concerned")):
    names = {g.index: g.name for g in obj.vertex_groups}
    members = {}
    for v in obj.data.vertices:
        for ge in v.groups:
            name = names[ge.group]
            if name.startswith("F_") and ge.weight > 0.5:
                members.setdefault(name, []).append(v.index)
    obj.shape_key_add(name="Basis", from_mix=False)
    obj.shape_key_add(name="Neutral", from_mix=False)
    for key in keys:
        block = obj.shape_key_add(name=key, from_mix=False)
        for group, indices in members.items():
            c, ax, az, sx, sz = FEAT[group]
            for i in indices:
                block.data[i].co = expression(key, group, block.data[i].co.copy(), c, ax, az, sx, sz)
    for g in [g for g in obj.vertex_groups if g.name.startswith("F_")]:
        obj.vertex_groups.remove(g)
    # Every expression starts at rest (glTF exports these as the defaults).
    for kb in obj.data.shape_keys.key_blocks:
        kb.value = 0.0


# =================================================================== hair ====

def lock(mat, azimuth, el_start, el_end, length_down=0.0, width=0.05, out=0.02, sweep=0.0, curl=0.0):
    """A hair strand following the head from el_start to el_end (degrees),
    optionally falling further down (length_down m) and curling out."""
    pts, widths, thick = [], [], []
    steps = 5
    for k in range(steps):
        t = k / (steps - 1)
        el = el_start + (el_end - el_start) * t
        p, n = head_dir(azimuth + sweep * t * 30.0, el, out + 0.006 * math.sin(math.pi * t))
        pts.append(p)
    if length_down > 0:
        last = pts[-1]
        _p, n = head_dir(azimuth + sweep * 30.0, el_end, out)
        outward = Vector((n.x, n.y, 0)).normalized() if Vector((n.x, n.y, 0)).length > 1e-4 else Vector((0, 1, 0))
        for k in range(1, 4):
            t = k / 3
            pts.append(last + Vector((0, 0, -length_down * t)) + outward * (0.01 * t + curl * t * t))
    count = len(pts)
    for k in range(count):
        t = k / (count - 1)
        widths.append(width * (1.0 - 0.7 * t * t) + 0.008)
        thick.append(width * 0.28 * (1.0 - 0.5 * t) + 0.006)
    return K.finish(K.tube("Lock", pts, widths, thick, sides=6), mat, "Head", uv=0.15, decimate=0.6)


def hair_cap(mat, keep):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=1.0, location=(0, 0.012, 1.036))
    obj = bpy.context.active_object
    obj.name = "HairCap"
    obj.scale = (RX * 1.08, RY * 1.09, RZ * 1.11)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    return K.finish(obj, mat, "Head", solid=0.014, uv=0.15)


# ================================================================ clothes ====

def sleeves(mats, outfit, cuff, profile, shoulder_x=0.13):
    for side, tag in ((1, "L"), (-1, "R")):
        shoulder = Vector((side * shoulder_x, 0.0, 0.75))
        m = Matrix.Translation(shoulder) @ Matrix.Rotation(-side * 0.2, 4, "Y") @ Matrix.Rotation(-0.12, 4, "X")
        K.finish(K.lathe("Sleeve" + tag, profile, 8, folds=4, fold_depth=0.12, matrix=m), outfit, "Arm." + tag, uv=0.3)
        bottom = profile[-1][1]
        r = profile[-1][0]
        K.finish(K.lathe("Cuff" + tag, [(r + 0.006, bottom + 0.014), (r + 0.008, bottom - 0.004), (r - 0.008, bottom - 0.006)], 10,
                         caps=False, matrix=m), cuff, "Arm." + tag, solid=0.004, uv=0.3)
        hand = m @ Vector((0, -0.004, bottom - 0.04))
        K.finish(K.blob("Hand" + tag, hand, (0.034, 0.03, 0.042), 8, 6), mats["skin"], "Arm." + tag, uv=0.25)
        K.finish(K.blob("Thumb" + tag, hand + Vector((-side * 0.022, -0.022, 0.01)), (0.012, 0.012, 0.022), 6, 4), mats["skin"], "Arm." + tag, uv=0.25)


def buckle(mat, center, size, axes, bone):
    """A rounded-square brass buckle with its prong."""
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.22, major_segments=4, minor_segments=6, rotation=(0, 0, math.pi / 4))
    obj = bpy.context.active_object
    obj.name = "Buckle"
    obj.matrix_world = Matrix.Translation(Vector(center)) @ Matrix(axes).transposed().to_4x4() @ Matrix.Diagonal((size, size, size, 1.0)) @ obj.matrix_world
    K.finish(obj, mat, bone, style="hard", bevel=0.002, uv=0.1, planar=False, decimate=BUCKLE_DECIMATE)
    K.finish(K.block("Prong", center, (size * 0.18, size * 0.18, size * 1.2)), mat, bone, style="hard", bevel=0.001, uv=0.1, planar=False, decimate=BUCKLE_DECIMATE)


def satchel(mats, strap_from, strap_to, bag_center, bone="Spine"):
    leather = mats["leather"]
    K.finish(K.block("Satchel", bag_center, (0.16, 0.06, 0.12)), leather, bone, style="hard", bevel=0.012, uv=0.2)
    flap_c = Vector(bag_center) + Vector((0, -0.031, 0.025))
    K.finish(K.block("SatchelFlap", flap_c, (0.165, 0.012, 0.075)), mats["leather_dark"], bone, style="hard", bevel=0.006, uv=0.2)
    K.finish(K.blob("Clasp", flap_c + Vector((0, -0.01, -0.03)), (0.016, 0.006, 0.012), 8, 6), mats["brass"], bone, uv=0.1)
    mid = (Vector(strap_from) + Vector(strap_to)) * 0.5 + Vector((0, -0.14, 0.04))
    K.finish(K.tube("Strap", K.curve(strap_from, mid, strap_to, 8), [0.03] * 8, [0.008] * 8, sides=4), leather, bone, uv=0.2)


# ============================================================= characters ====

def build_shopkeeper():
    mats = {
        "skin": K.pbr("Skin", "skin", c1=(0.96, 0.8, 0.69), c2=(0.94, 0.76, 0.66), sss=0.3),
        "blush": K.pbr("Blush", "skin", c1=(0.98, 0.6, 0.6), c2=(0.95, 0.52, 0.55), sss=0.3),
        "lips": K.pbr("Lips", "skin", c1=(0.86, 0.45, 0.45), c2=(0.78, 0.38, 0.4), sss=0.3),
        "mouth_in": K.pbr("MouthInside", "smooth", c1=(0.42, 0.12, 0.15), c2=(0.3, 0.08, 0.1), rough=0.5),
        "white": K.pbr("EyeWhite", "smooth", c1=(0.98, 0.97, 0.95), c2=(0.93, 0.9, 0.9), rough=0.12),
        "iris": K.pbr("EyeIris", "iris", c1=(0.42, 0.62, 0.36), c2=(0.22, 0.36, 0.2), tex=256),
        "pupil": K.pbr("EyePupil", "smooth", c1=(0.06, 0.04, 0.05), c2=(0.03, 0.02, 0.03), rough=0.05),
        "catch": K.flat("Catchlight", (1, 1, 1), 0.2, (1, 1, 1), 1.5),
        "lash": K.pbr("Lash", "hair", c1=(0.18, 0.08, 0.06), c2=(0.1, 0.04, 0.03)),
        "brow": K.pbr("Brow", "hair", c1=(0.45, 0.18, 0.1), c2=(0.3, 0.1, 0.06)),
        "hair": K.pbr("Hair", "hair", c1=(0.62, 0.27, 0.15), c2=(0.36, 0.13, 0.07)),
        "hair2": K.pbr("Hair2", "hair", c1=(0.72, 0.34, 0.18), c2=(0.45, 0.18, 0.1)),
        "brass": K.pbr("Brass", "metal", c1=(0.95, 0.75, 0.4), c2=(0.72, 0.52, 0.26), rough=0.25),
        "outfit": K.pbr("Outfit", "cloth", c1=(0.93, 0.89, 0.8), c2=(0.84, 0.78, 0.68), weave=140),
        "chino": K.pbr("Chino", "cloth", c1=(0.33, 0.37, 0.3), c2=(0.24, 0.28, 0.22), weave=90),
        "apron": K.pbr("Apron", "cloth", c1=(0.9, 0.84, 0.7), c2=(0.78, 0.7, 0.56), weave=70),
        "apron2": K.pbr("Apron2", "cloth", c1=(0.52, 0.62, 0.45), c2=(0.4, 0.5, 0.34), weave=70),
        "leather": K.pbr("Leather", "leather", c1=(0.5, 0.31, 0.18), c2=(0.34, 0.2, 0.11)),
        "leather_dark": K.pbr("LeatherDark", "leather", c1=(0.38, 0.22, 0.13), c2=(0.24, 0.13, 0.08)),
        "herb": K.pbr("Herb", "leaf", c1=(0.4, 0.66, 0.32), c2=(0.25, 0.45, 0.2), sss=0.25),
        "lavender": K.pbr("Lavender", "leaf", c1=(0.68, 0.54, 0.9), c2=(0.5, 0.38, 0.72), sss=0.25),
        "boots": K.pbr("Boots", "leather", c1=(0.62, 0.45, 0.3), c2=(0.46, 0.32, 0.2)),
        "steel": K.pbr("Steel", "metal", c1=(0.72, 0.74, 0.76), c2=(0.5, 0.52, 0.55), rough=0.3),
        "tag": K.pbr("Tag", "cloth", c1=(0.95, 0.92, 0.82), c2=(0.86, 0.82, 0.7), weave=60),
    }
    c = {"eye_w": 0.031, "eye_h": 0.042, "brow_w": 0.012, "mouth_w": 0.03}
    build_head(c, mats)
    build_face(c, mats)
    hair_cap(mats["hair"], lambda v: not ((v.y < -0.05 and v.z < 1.12) or v.z < 0.9))
    # Layered bangs swept to one side, side locks, and long hair down the back.
    for i, az in enumerate(range(-64, 65, 16)):
        lock(mats["hair" if i % 2 else "hair2"], az, 82, 24 + abs(az) * 0.12, width=0.15, out=0.014, sweep=0.3)
    for side in (-1, 1):
        for k, az in enumerate((72, 90, 106)):
            lock(mats["hair2" if k % 2 else "hair"], side * az, 60, -15, length_down=0.14 + 0.05 * k, width=0.15, out=0.014, curl=0.03)
    for i, az in enumerate(range(120, 245, 14)):
        lock(mats["hair" if i % 2 else "hair2"], az, 75, -20, length_down=0.32 + 0.04 * (i % 3), width=0.17, out=0.016, curl=0.04)
    # A modern loose top bun (Urban Jungle, no pointed hat), wisps falling
    # from it, and a botanical hair clip: two brass-veined leaves and a
    # little lavender sprig tucked above the left ear.
    bun_c = head_dir(180, 58, 0.05)[0]
    for k in range(7):
        a = k * math.tau / 7
        K.finish(K.blob("Bun", bun_c + Vector((math.cos(a) * 0.055, math.sin(a) * 0.03, math.sin(a) * 0.04 + 0.01)), (0.05, 0.045, 0.042), 8, 6),
                 mats["hair" if k % 2 else "hair2"], "Head", uv=0.1)
    K.finish(K.blob("BunCore", bun_c + Vector((0, 0.01, 0.02)), (0.065, 0.055, 0.06), 8, 6), mats["hair2"], "Head", uv=0.1)
    for side in (-1, 1):
        lock(mats["hair2"], side * 150, 62, 20, width=0.06, out=0.02, curl=0.02)
    clip_p, clip_n = head_dir(-68, 34, 0.012)
    cx, cz = frame(clip_n, 0.5)
    for k, (dx, dz, ang) in enumerate(((-0.018, 0.0, 0.9), (0.02, 0.008, -0.5))):
        leaf_c = clip_p + cx * dx + cz * dz
        axis = cx * math.cos(ang) + cz * math.sin(ang)
        K.finish(K.blob("ClipLeaf", leaf_c + axis * 0.03, (0.034, 0.006, 0.014), 8, 4, (axis, clip_n, axis.cross(clip_n))), mats["herb"], "Head",
                 uv=0.1)
        K.finish(K.tube("ClipVein", [leaf_c, leaf_c + axis * 0.055], [0.003, 0.002], sides=4), mats["brass"], "Head", uv=0.1)
    K.finish(K.blob("ClipBar", clip_p, (0.022, 0.006, 0.006), 6, 4, (cx, clip_n, cz)), mats["brass"], "Head", uv=0.1)
    for k in range(3):
        base = clip_p + cz * 0.01 + cx * (0.004 * k)
        top = base + cz * (0.07 + 0.012 * k) + cx * (0.015 * (k - 1)) + clip_n * 0.012
        K.finish(K.tube("Sprig", K.curve(base, (base + top) * 0.5 + clip_n * 0.006, top, 5), [0.012, 0.015, 0.013, 0.01, 0.005],
                        sides=5), mats["lavender"], "Head", uv=0.1)
    # A fine oatmeal knit jumper (ribbed hem, crew neck), slim sage chinos and
    # leather trainers: an everyday Urban Jungle look, nothing fantastical.
    knit_p = [(0.03, 0.81), (0.095, 0.8), (0.124, 0.765), (0.134, 0.68), (0.126, 0.57), (0.13, 0.5), (0.138, 0.45), (0.134, 0.41), (0.09, 0.4)]
    K.finish(K.lathe("Jumper", knit_p, 12, folds=18, fold_depth=0.03), mats["outfit"], "Spine", uv=0.3)
    K.finish(K.lathe("Hem", [(0.136, 0.4), (0.142, 0.415), (0.142, 0.44), (0.136, 0.452)], 16, folds=24, fold_depth=0.04, caps=False), mats["outfit"],
             "Spine", solid=0.006, uv=0.3)
    K.finish(K.lathe("CrewNeck", [(0.07, 0.8), (0.085, 0.808), (0.088, 0.79), (0.078, 0.782)], 14, folds=20, fold_depth=0.05, closed=True),
             mats["outfit"], "Spine", uv=0.2)
    K.finish(K.lathe("Seat", [(0.0, 0.36), (0.12, 0.37), (0.135, 0.41), (0.128, 0.43), (0.0, 0.43)], 12), mats["chino"], "Hips", uv=0.3)
    for side, tag in ((1, "L"), (-1, "R")):
        K.finish(K.lathe("Trouser" + tag, [(0.062, 0.42), (0.058, 0.3), (0.05, 0.16), (0.05, 0.1), (0.053, 0.088)], 10, folds=3, fold_depth=0.05,
                         center=(side * 0.07, 0, 0)), mats["chino"], "Leg." + tag, uv=0.2)
        K.finish(K.blob("Shoe" + tag, (side * 0.07, -0.03, 0.044), (0.05, 0.082, 0.042), 10, 6), mats["boots"], "Leg." + tag, uv=0.2)
        K.finish(K.blob("Sole" + tag, (side * 0.07, -0.03, 0.012), (0.052, 0.084, 0.014), 10, 4), mats["tag"], "Leg." + tag, uv=0.2)
    # An elegant botanist's apron in beige linen with a sage over-panel, on
    # leather ties, with a pocket holding pruning shears and plant labels.
    radius = bc.profile_radius(knit_p)
    apron_r = lambda z, g: max(radius(z), 0.142) + g
    for name, z0, z1, half, gap, mat in (("Apron", 0.18, 0.5, 58, 0.012, "apron"), ("OverApron", 0.24, 0.5, 40, 0.022, "apron2"),
                                         ("Bib", 0.5, 0.72, 30, 0.012, "apron")):
        panel = bc.panel(name, z0, z1, -math.pi / 2, math.radians(half), lambda z, g=gap: apron_r(z, g), 4, 6)
        K.finish(panel, mats[mat], "Spine", style="hard", solid=0.006, bevel=0.002, uv=0.3, planar=False)
    for side in (-1, 1):
        K.finish(K.tube("Strap", [Vector((side * 0.055, -0.13, 0.72)), Vector((side * 0.075, -0.06, 0.8)), Vector((side * 0.05, 0.05, 0.8))],
                        [0.012] * 3, [0.004] * 3, sides=4), mats["leather"], "Spine", uv=0.1)
    K.finish(K.lathe("Ties", [(0.146, 0.49), (0.149, 0.5), (0.146, 0.51)], 16, caps=False), mats["leather"], "Spine", solid=0.005, uv=0.2)
    pocket = bc.panel("Pocket", 0.3, 0.4, -math.pi / 2 + 0.26, math.radians(15), lambda z: apron_r(z, 0.03), 3, 4)
    K.finish(pocket, mats["apron"], "Spine", style="hard", solid=0.006, bevel=0.002, uv=0.3, planar=False)
    po = Vector((apron_r(0.4, 0.04) * math.cos(-math.pi / 2 + 0.26), apron_r(0.4, 0.04) * math.sin(-math.pi / 2 + 0.26), 0.39))
    # Pruning shears: two steel blades and leather-wrapped handles.
    for k in (-1, 1):
        K.finish(K.tube("ShearBlade", [po + Vector((k * 0.006, 0, 0.0)), po + Vector((k * 0.012, -0.004, 0.07))], [0.008, 0.003], [0.003, 0.002], sides=4),
                 mats["steel"], "Spine", uv=0.1)
    K.finish(K.blob("ShearPivot", po + Vector((0, -0.006, 0.0)), (0.007, 0.004, 0.007), 6, 4), mats["brass"], "Spine", uv=0.1)
    # Plant labels peeking out of the pocket.
    for k in range(3):
        at = po + Vector((-0.035 + k * 0.012, 0.002, 0.05 + 0.008 * k))
        K.finish(K.blob("Label", at, (0.008, 0.002, 0.022), 6, 3), mats["tag"], "Spine", uv=0.1)
    sleeves(mats, mats["outfit"], mats["outfit"], [(0.044, 0.0), (0.048, -0.08), (0.05, -0.17), (0.047, -0.2), (0.044, -0.205)])
    return {"shoulder": 0.13, "leg_x": 0.07}


def build_customer_mage():
    mats = {
        "skin": K.pbr("Skin", "skin", c1=(0.86, 0.66, 0.54), c2=(0.83, 0.62, 0.5), sss=0.3),
        "blush": K.pbr("Blush", "skin", c1=(0.92, 0.55, 0.52), c2=(0.86, 0.48, 0.46), sss=0.3),
        "lips": K.pbr("Lips", "skin", c1=(0.74, 0.42, 0.4), c2=(0.66, 0.36, 0.35), sss=0.3),
        "mouth_in": K.pbr("MouthInside", "smooth", c1=(0.4, 0.12, 0.14), c2=(0.28, 0.08, 0.1), rough=0.5),
        "white": K.pbr("EyeWhite", "smooth", c1=(0.97, 0.96, 0.93), c2=(0.92, 0.89, 0.88), rough=0.12),
        "iris": K.pbr("EyeIris", "iris", c1=(0.35, 0.5, 0.75), c2=(0.18, 0.28, 0.48), tex=256),
        "pupil": K.pbr("EyePupil", "smooth", c1=(0.06, 0.04, 0.05), c2=(0.03, 0.02, 0.03), rough=0.05),
        "catch": K.flat("Catchlight", (1, 1, 1), 0.2, (1, 1, 1), 1.5),
        "lash": K.pbr("Lash", "hair", c1=(0.5, 0.48, 0.46), c2=(0.35, 0.33, 0.32)),
        "brow": K.pbr("Brow", "hair", c1=(0.92, 0.9, 0.86), c2=(0.72, 0.7, 0.68)),
        "hair": K.pbr("Hair", "hair", c1=(0.95, 0.93, 0.9), c2=(0.74, 0.72, 0.7)),
        "hair2": K.pbr("Hair2", "hair", c1=(0.88, 0.86, 0.84), c2=(0.66, 0.64, 0.62)),
        "hat": K.pbr("Hat", "cloth", c1=(0.22, 0.28, 0.55), c2=(0.14, 0.18, 0.38), weave=90, stars=9, star_color=(0.95, 0.82, 0.45)),
        "band": K.pbr("HatBand", "cloth", c1=(0.85, 0.66, 0.3), c2=(0.68, 0.5, 0.2), weave=60),
        "brass": K.pbr("Brass", "metal", c1=(0.95, 0.75, 0.4), c2=(0.72, 0.52, 0.26), rough=0.25),
        "lens": K.pbr("Lens", "smooth", c1=(0.85, 0.92, 1.0), c2=(0.75, 0.85, 0.95), rough=0.05, alpha=0.35),
        "outfit": K.pbr("Outfit", "cloth", c1=(0.25, 0.32, 0.62), c2=(0.16, 0.21, 0.44), stars=12, star_color=(0.92, 0.82, 0.5)),
        "lace": K.pbr("Trim", "cloth", c1=(0.88, 0.7, 0.34), c2=(0.7, 0.52, 0.22), weave=60),
        "leather": K.pbr("Leather", "leather", c1=(0.48, 0.3, 0.18), c2=(0.32, 0.19, 0.1)),
        "leather_dark": K.pbr("LeatherDark", "leather", c1=(0.36, 0.21, 0.12), c2=(0.22, 0.12, 0.07)),
        "paper": K.pbr("Scroll", "paper", c1=(0.96, 0.9, 0.74), c2=(0.84, 0.76, 0.58)),
        "glow": K.pbr("VialGlow", "glow", c1=(0.45, 1.0, 0.7), c2=(0.2, 0.75, 0.5), glow=2.0),
        "boots": K.pbr("Boots", "leather", c1=(0.3, 0.2, 0.14), c2=(0.18, 0.12, 0.08)),
    }
    c = {"eye_w": 0.026, "eye_h": 0.034, "brow_w": 0.018, "mouth_w": 0.028}
    build_head(c, mats)
    build_face(c, mats)
    # White hair at the sides and back, a long layered beard and moustache.
    hair_cap(mats["hair"], lambda v: v.z < 1.08 and v.y > -0.07 and v.z > 0.92)
    for side in (-1, 1):
        for k, az in enumerate((84, 100, 118)):
            lock(mats["hair2" if k % 2 else "hair"], side * az, 30, -30, length_down=0.08, width=0.06, out=0.025, curl=0.03)
    for i, az in enumerate(range(140, 225, 16)):
        lock(mats["hair" if i % 2 else "hair2"], az, 35, -30, length_down=0.1, width=0.07, out=0.028)
    for k in range(11):
        t = (k - 5) / 5
        start, n = head_point(t * 0.11, -0.115 - abs(t) * 0.02, 0.01)
        mid = start + Vector((t * 0.03, -0.05, -0.12))
        end = start + Vector((t * 0.015, -0.03, -0.3 + abs(t) * 0.1))
        K.finish(K.tube("Beard", K.curve(start, mid, end, 6), [0.075, 0.095, 0.09, 0.075, 0.05, 0.016], [0.03, 0.035, 0.03, 0.025, 0.018, 0.008],
                        sides=6), mats["hair" if k % 2 else "hair2"], "Head", uv=0.15, decimate=0.6)
    for side in (-1, 1):
        a, _n = head_point(side * 0.006, -0.085, 0.012)
        b = a + Vector((side * 0.04, -0.012, -0.012))
        cpt = a + Vector((side * 0.075, -0.004, -0.04))
        K.finish(K.tube("Moustache", K.curve(a, b, cpt, 5), [0.022, 0.026, 0.02, 0.014, 0.005], sides=6), mats["hair"], "Head", uv=0.15)
    # Round brass spectacles.
    for side in (-1, 1):
        p, n = head_point(side * 0.072, -0.025, 0.03)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.036, minor_radius=0.004, major_segments=12, minor_segments=4, location=p,
                                         rotation=(math.pi / 2, 0, math.atan2(n.x, -n.y)))
        K.finish(bpy.context.active_object, mats["brass"], "Head", uv=0.1)
        K.finish(K.blob("Lens", p + n * 0.002, (0.033, 0.002, 0.033), 10, 6, (frame(n)[0], -n, frame(n)[1])), mats["lens"], "Head", uv=0.1)
        K.finish(K.tube("Temple", [p + Vector((side * 0.035, 0, 0.004)), Vector((side * 0.19, 0.0, 1.01)), Vector((side * 0.205, 0.05, 1.0))],
                        [0.006] * 3, sides=4), mats["brass"], "Head", uv=0.1)
    bp, _n = head_point(0, -0.018, 0.034)
    K.finish(K.tube("Bridge", K.curve(bp + Vector((-0.03, 0, -0.004)), bp + Vector((0, 0, 0.006)), bp + Vector((0.03, 0, -0.004)), 4), [0.006] * 4,
                    sides=4), mats["brass"], "Head", uv=0.1)
    # Wide star-woven hat.
    hat_m = Matrix.Translation((0.0, 0.02, 1.17)) @ Matrix.Rotation(-0.12, 4, "Y") @ Matrix.Rotation(0.08, 4, "X")
    K.finish(K.lathe("Brim", [(0.19, 0.016), (0.32, 0.006), (0.4, 0.03), (0.41, 0.016), (0.32, -0.006), (0.19, 0.0)], 12, closed=True, matrix=hat_m),
             mats["hat"], "Head", uv=0.2)
    spine = [hat_m @ Vector((-0.06 * t ** 2.5, 0.08 * t ** 2, 0.5 * t)) for t in (k / 7 for k in range(8))]
    radii = [(0.21 * (1 - t) ** 1.25 + 0.008) * 2 for t in (k / 7 for k in range(8))]
    K.finish(K.tube("HatCone", spine, radii, sides=8, up=(0, 1, 0)), mats["hat"], "Head", uv=0.2)
    K.finish(K.lathe("HatBand", [(0.207, 0.01), (0.212, 0.014), (0.196, 0.05), (0.19, 0.052)], 16, caps=False, matrix=hat_m), mats["band"],
             "Head", solid=0.006, uv=0.2)
    # Long robe with deep folds, trimmed collar and hem, sash, satchel.
    robe_p = [(0.03, 0.81), (0.1, 0.8), (0.135, 0.76), (0.15, 0.64), (0.155, 0.52), (0.19, 0.38), (0.235, 0.22), (0.262, 0.1),
              (0.266, 0.07), (0.2, 0.065)]
    K.finish(K.lathe("Robe", robe_p, 11, folds=10, fold_depth=0.12), mats["outfit"], "Spine", uv=0.3)
    K.finish(K.lathe("Hem", [(0.262, 0.11), (0.272, 0.08), (0.27, 0.06), (0.2, 0.062)], 11, folds=10, fold_depth=0.09), mats["lace"], "Spine", uv=0.3)
    K.finish(K.lathe("Collar", [(0.075, 0.79), (0.13, 0.79), (0.15, 0.73), (0.11, 0.74)], 14, folds=0, closed=True), mats["lace"], "Spine", uv=0.2)
    K.finish(K.lathe("Sash", [(0.157, 0.5), (0.162, 0.52), (0.158, 0.54)], 16, caps=False), mats["band"], "Spine", solid=0.01, uv=0.2)
    buckle(mats["brass"], (0, -0.166, 0.52), 0.024, ((1, 0, 0), (0, 0, 1), (0, -1, 0)), "Spine")
    satchel(mats, (0.1, -0.06, 0.79), (-0.19, 0.02, 0.42), (-0.21, -0.02, 0.4))
    for k in range(2):
        base = Vector((-0.24 + k * 0.04, -0.01, 0.44))
        K.finish(K.lathe("Scroll", [(0.014, 0.0), (0.014, 0.16)], 8, matrix=Matrix.Translation(base) @ Matrix.Rotation(0.25 - k * 0.2, 4, "Y")),
                 mats["paper"], "Spine", uv=0.1)
    vial = Vector((-0.16, -0.02, 0.45))
    K.finish(K.lathe("Vial", [(0.004, 0.0), (0.022, 0.01), (0.024, 0.05), (0.01, 0.07), (0.01, 0.09)], 10, center=vial), mats["glow"], "Spine", uv=0.1)
    K.finish(K.lathe("Cork", [(0.011, 0.09), (0.012, 0.11)], 8, center=vial), mats["leather"], "Spine", uv=0.1)
    sleeves(mats, mats["outfit"], mats["lace"], [(0.046, 0.0), (0.056, -0.08), (0.072, -0.2), (0.086, -0.25), (0.06, -0.255)], shoulder_x=0.14)
    for side, tag in ((1, "L"), (-1, "R")):
        K.finish(K.blob("Boot" + tag, (side * 0.07, -0.04, 0.04), (0.052, 0.085, 0.042), 10, 6), mats["boots"], "Leg." + tag, uv=0.2)
    return {"shoulder": 0.14, "leg_x": 0.07}


# ================================================================ export ====

def export(file_name, build):
    K.reset()
    FEAT.clear()
    dims = build()
    tally = {}
    for o in K.PARTS:
        key = o.name.rstrip(".0123456789").rstrip("LR")
        tally[key] = tally.get(key, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("HEAVY", sorted(tally.items(), key=lambda kv: -kv[1])[:14])
    body = K.join(K.PARTS, "Body")
    add_shape_keys(body)
    rig = bc.build_rig(body, dims)
    bc.animate(rig)
    K.export(os.path.join(OUT, file_name))
    print("SHAPES", file_name, [k.name for k in body.data.shape_keys.key_blocks], len(body.data.materials), "materials")


if __name__ == "__main__":
    which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["shopkeeper", "mage"]
    if "shopkeeper" in which:
        export("char_shopkeeper.glb", build_shopkeeper)
    if "mage" in which:
        export("char_customer_mage.glb", build_customer_mage)
