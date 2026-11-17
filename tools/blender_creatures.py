"""Builds the four creature patients of Botanical Haven in Blender and exports
each one as a rigged, animated .glb into assets/models/creatures/ (the scene
is cleared before each). Run from the project root:

    blender --background --factory-startup --python tools/blender_creatures.py

  creature_ember_gecko     chubby orange gecko, big glossy eyes, spotted back,
                           tiny ivory claws, a tail ending in a living flame
  creature_moss_tortoise   garden tortoise whose mossy shell carries ferns and
                           little glowing mushrooms
  creature_owl_cat         round owl-cat: cat ears, owl facial disc, golden
                           eyes, layered feather wings, amethyst crystal horns
  creature_cloud_spirit    floating puff of cloud with big eyes, tiny arms and
                           a wispy curling tail

Every creature:
  - one smooth mesh ("Body") on a small rig (Root, Body, Head and, as needed,
    Tail, Wing.L, Wing.R) with two looping actions: Idle and Jump (the happy
    hop when healed);
  - the face kit of the characters (glossy eyes with catchlights, eyelids,
    blush, mouth; brows on some), from tools/blender_characters.py;
  - two shape keys for Godot: Sick (drooping lids, sad mouth, drooping tail,
    head, ears or wings, a smaller flame, a deflated cloud) and Healed_Happy
    (wide smile, perky tail, ears, wings, a bigger flame);
  - clean stylized materials named for the game ("Skin", "Eye", "Flame",
    "Glow", "Crystal"...). Built at about twice their size in the game (the
    face kit's scale); models.json scales them down.

Coordinates: Z up, the creature faces -Y (Godot's +Z), standing on Z = 0.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import blender_characters as bc  # noqa: E402

OUT = os.path.join(os.getcwd(), "assets", "models", "creatures")
BODY = {}


def set_head(center, rx, ry, rz):
    bc.HEAD_C = Vector(center)
    bc.RX, bc.RY, bc.RZ = rx, ry, rz


def tag(obj, group):
    obj.vertex_groups.new(name=group).add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    return obj


def sphere(name, loc, size, material, bone, segments=20, rings=12, groups=()):
    obj = bc.part(bc.ellipsoid(name, loc, size, segments, rings), material, bone)
    for g in groups:
        tag(obj, g)
    return obj


def face(c, groups=()):
    """Eyes (with catchlights, lids, lashes), blush, mouth and optional brows,
    on the head set with set_head()."""
    eye = bc.mat("Eye", c.get("eye", (0.08, 0.05, 0.06)), 0.1)
    catch = bc.mat("Catchlight", (1, 1, 1), 0.2, emission=(1, 1, 1), strength=1.2)
    lid_mat = bc.mat(c.get("lid_mat", "Skin"), c["skin"])
    lash = bc.mat("Lash", c.get("lash_color", (0.12, 0.07, 0.07)), 0.6)
    blush = bc.mat("Blush", (0.98, 0.52, 0.55), 0.6)
    mouth = bc.mat("Mouth", (0.45, 0.14, 0.18), 0.4)
    ex, ez, ew, eh = c["eyes"]
    made = []
    for side, tag_ in ((1, "L"), (-1, "R")):
        x = side * ex
        made.append(bc.feature("Eye" + tag_, eye, x, ez, (ew, 0.02, eh), -0.004, "F_Eye" + tag_, segments=20, rings=12))
        if c.get("pupil"):
            made.append(bc.feature("Pupil" + tag_, bc.mat("Pupil", (0.05, 0.03, 0.04), 0.1), x, ez, (ew * 0.45, 0.006, eh * 0.62), 0.013,
                                   "F_Eye" + tag_, register=False, segments=16, rings=10))
        made.append(bc.feature("Catch" + tag_, catch, x, ez, (ew * 0.32, 0.004, eh * 0.26), 0.016, "F_Eye" + tag_,
                               offset=(-ew * 0.35, eh * 0.38)))
        made.append(bc.feature("Catch2" + tag_, catch, x, ez, (ew * 0.14, 0.003, ew * 0.14), 0.016, "F_Eye" + tag_,
                               offset=(ew * 0.33, -eh * 0.4)))
        made.append(bc.feature("Lid" + tag_, lid_mat, x, ez + eh - 0.004 + 0.022, (ew + 0.01, 0.009, 0.022), -0.004, "F_Lid" + tag_))
        made.append(bc.feature("Lash" + tag_, lash, x, ez + eh - 0.006, (ew + 0.006, 0.006, 0.005), 0.014, "F_Lid" + tag_,
                               tilt=side * 0.12, register=False))
        if c.get("brows"):
            bx, bz, bw = c["brows"]
            made.append(bc.feature("Brow" + tag_, bc.mat("Brow", c.get("brow_color", (0.3, 0.2, 0.2)), 0.7), side * bx, bz,
                                   (bw, 0.008, 0.009), 0.004, "F_Brow" + tag_, tilt=-side * 0.14))
        if c.get("blush"):
            blx, blz, blw = c["blush"]
            made.append(bc.feature("Blush" + tag_, blush, side * blx, blz, (blw, 0.01, blw * 0.55), -0.004, "F_Blush" + tag_))
    mz, mw = c["mouth"]
    made.append(bc.feature("Mouth", mouth, 0.0, mz, (mw, 0.008, 0.007), 0.0, "F_Mouth"))
    for obj in made:
        for g in groups:
            tag(obj, g)
    return made


def cone(name, base, direction, radius, height, material, bone, segments=10, flat=False, groups=()):
    """A cone (claws, ears, crystal points) standing on `base` along `direction`."""
    obj = bc.lathe(name, [(radius, 0.0), (radius * 0.55, height * 0.6), (0.002, height)], segments)
    d = Vector(direction).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    obj.matrix_world = Matrix.Translation(Vector(base)) @ rot
    obj = bc.part(obj, material, bone, smooth=not flat)
    for g in groups:
        tag(obj, g)
    return obj


def crystal(name, base, direction, radius, height, material, bone, groups=()):
    obj = bc.lathe(name, [(radius, 0.0), (radius, height * 0.62), (0.002, height)], 6)
    d = Vector(direction).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    obj.matrix_world = Matrix.Translation(Vector(base)) @ rot
    obj = bc.part(obj, material, bone, smooth=False)
    for g in groups:
        tag(obj, g)
    return obj


# --------------------------------------------------------------- creatures ----

def build_gecko():
    skin = bc.mat("Skin", (0.96, 0.5, 0.28), 0.45)
    belly = bc.mat("Belly", (0.99, 0.86, 0.62), 0.55)
    spots = bc.mat("Spots", (0.82, 0.26, 0.2), 0.5)
    claw = bc.mat("Claw", (0.98, 0.94, 0.84), 0.4)
    flame = bc.mat("Flame", (1.0, 0.45, 0.1), 0.5, emission=(1.0, 0.42, 0.08), strength=4.0)
    core = bc.mat("FlameCore", (1.0, 0.9, 0.4), 0.5, emission=(1.0, 0.85, 0.3), strength=5.0)
    set_head((0, -0.27, 0.25), 0.17, 0.15, 0.14)
    c = {"skin": (0.96, 0.5, 0.28), "eyes": (0.082, 0.035, 0.044, 0.05), "mouth": (-0.06, 0.05), "blush": (0.112, -0.03, 0.03)}
    sphere("Head", bc.HEAD_C, (0.17, 0.15, 0.14), skin, "Head", 32, 20)
    face(c)
    sphere("Neck", (0, -0.15, 0.2), (0.12, 0.1, 0.1), skin, "Head")
    sphere("Body", (0, 0.03, 0.15), (0.16, 0.24, 0.13), skin, "Body", 28, 18)
    sphere("Belly", (0, 0.0, 0.085), (0.13, 0.21, 0.065), belly, "Body")
    for x, y in ((0.0, -0.06), (0.07, 0.04), (-0.07, 0.02), (0.02, 0.13), (-0.05, 0.16), (0.06, 0.2)):
        z = 0.15 + 0.13 * math.sqrt(max(0.0, 1 - (x / 0.16) ** 2 - ((y - 0.03) / 0.24) ** 2))
        sphere("Spot", (x, y, z - 0.005), (0.028, 0.028, 0.012), spots, "Body", 12, 8)
    for sx in (-1, 1):
        for sy in (-0.12, 0.14):
            sphere("Leg", (sx * 0.15, sy, 0.07), (0.05, 0.055, 0.07), skin, "Body", 14, 10)
            sphere("Foot", (sx * 0.19, sy - 0.03, 0.022), (0.055, 0.05, 0.022), skin, "Body", 14, 8)
            for k in (-1, 0, 1):
                cone("Claw", (sx * 0.19 + k * 0.025, sy - 0.07, 0.016), (k * 0.2, -1, -0.1), 0.007, 0.022, claw, "Body", 6)
    # The tail curls up behind; a flame dances on its tip.
    for k in range(13):
        t = k / 12
        r = 0.075 * (1 - 0.6 * t)
        pos = (0, 0.22 + 0.34 * t - 0.06 * t ** 3, 0.12 + 0.22 * t * t)
        sphere("Tail", pos, (r, r * 1.3, r), skin, "Tail", 14, 10, groups=("B_Tail",))
    tip = Vector((0, 0.5, 0.32))
    sphere("Flame", tip + Vector((0, 0, 0.05)), (0.05, 0.05, 0.085), flame, "Tail", 16, 12, groups=("B_Tail", "B_Flame"))
    sphere("FlameCore", tip + Vector((0, -0.012, 0.04)), (0.028, 0.028, 0.05), core, "Tail", 12, 10, groups=("B_Tail", "B_Flame"))
    bc.part(bc.strand("FlameLick", tip + Vector((0.02, 0, 0.12)), (0.25, 0.1, 1), (0, -1, 0), 0.06, 0.03, 0.03), flame, "Tail")
    tag(bc.PARTS[-1], "B_Tail")
    tag(bc.PARTS[-1], "B_Flame")
    BODY.update({
        "B_Tail": {"pivot": Vector((0, 0.22, 0.12)), "Sick": {"rot": ("X", -0.55)}, "Healed_Happy": {"rot": ("X", 0.3)}},
        "B_Flame": {"pivot": tip, "Sick": {"scale": 0.55}, "Healed_Happy": {"scale": 1.35}},
    })
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.03, 0.1), "Root"), ("Head", (0, -0.18, 0.2), "Body"), ("Tail", (0, 0.22, 0.12), "Body")]


def build_tortoise():
    skin = bc.mat("Skin", (0.62, 0.72, 0.45), 0.5)
    shell = bc.mat("Shell", (0.42, 0.52, 0.3), 0.6)
    plate = bc.mat("ShellPlate", (0.55, 0.45, 0.28), 0.55)
    rim = bc.mat("ShellRim", (0.48, 0.36, 0.22), 0.6)
    belly = bc.mat("Belly", (0.92, 0.84, 0.6), 0.6)
    moss = bc.mat("Moss", (0.4, 0.7, 0.3), 0.85)
    fern = bc.mat("Fern", (0.3, 0.62, 0.32), 0.7)
    stem = bc.mat("Stem", (0.96, 0.92, 0.82), 0.6)
    glow_a = bc.mat("Glow", (0.35, 0.95, 0.85), 0.4, emission=(0.3, 0.95, 0.8), strength=2.5)
    glow_b = bc.mat("Glow2", (1.0, 0.55, 0.8), 0.4, emission=(1.0, 0.5, 0.78), strength=2.5)
    nail = bc.mat("Claw", (0.95, 0.9, 0.78), 0.4)
    # Shell dome, rim and plastron.
    dome = [(0.3, 0.1), (0.305, 0.14), (0.28, 0.22), (0.21, 0.29), (0.11, 0.325), (0.002, 0.335)]
    obj = bc.lathe("Shell", dome, 32)
    obj.scale = (1.0, 1.15, 1.0)
    bc.part(obj, shell, "Body")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.3, minor_radius=0.03, location=(0, 0, 0.1), major_segments=32, minor_segments=8)
    rim_obj = bpy.context.active_object
    rim_obj.scale = (1.0, 1.15, 1.0)
    bc.part(rim_obj, rim, "Body")
    sphere("Plastron", (0, 0, 0.09), (0.27, 0.31, 0.05), belly, "Body")
    dome_r = bc.profile_radius(dome)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.5
        z = 0.2
        r = dome_r(z)
        p = Vector((math.cos(a) * r * 0.98, math.sin(a) * r * 1.13, z))
        n = Vector((p.x, p.y / 1.3, 0.6)).normalized()
        x = Vector((0, 0, 1)).cross(n).normalized()
        bc.part(bc.oriented("Plate", p, x, n.cross(x), n, (0.07, 0.06, 0.012), 14, 8), plate, "Body")
    # Moss and garden on top: moss lumps, ferns, glowing mushrooms.
    for k in range(9):
        a = 2 * math.pi * k / 9
        rr = 0.07 + 0.06 * (k % 3)
        sphere("Moss", (math.cos(a) * rr, math.sin(a) * rr * 1.1, 0.31 - rr * 0.35), (0.07, 0.07, 0.035), moss, "Body", 12, 8)
    for k, (x, y, lean) in enumerate(((-0.08, 0.08, -0.4), (0.09, 0.05, 0.4), (0.0, 0.14, 0.0))):
        for j in range(5):
            t = j / 4
            d = Vector((lean * 0.6, 0.15, 1.0 - t * 0.8)).normalized()
            p = Vector((x + lean * 0.12 * t, y + 0.02 * t, 0.33 + 0.18 * t - 0.06 * t * t))
            bc.part(bc.strand("Frond", p, (lean + 0.01, 0.2, 1.0 - t), (lean, -1, 0.2), 0.08 - 0.03 * t, 0.045 - 0.015 * t, 0.012), fern, "Body")
            for side in (-1, 1):
                bc.part(bc.strand("Leaflet", p + Vector((side * 0.025, 0, 0)), (side, 0.1, 0.5), (0, -1, 0.3), 0.04, 0.02, 0.008), fern, "Body")
    for k, (x, y, h, mat) in enumerate(((0.12, -0.08, 0.06, glow_a), (-0.13, -0.04, 0.05, glow_b), (0.05, -0.15, 0.04, glow_a), (-0.04, 0.2, 0.05, glow_b))):
        z = 0.31 - (abs(x) + abs(y)) * 0.25
        bc.part(bc.lathe("MushStem", [(0.012, 0.0), (0.01, h)], 10, (x, y, z)), stem, "Body")
        sphere("MushCap", (x, y, z + h), (0.03, 0.03, 0.018), mat, "Body", 14, 8)
    # Head on a neck, stubby legs, little tail.
    set_head((0, -0.42, 0.2), 0.13, 0.12, 0.12)
    c = {"skin": (0.62, 0.72, 0.45), "eyes": (0.058, 0.025, 0.03, 0.034), "mouth": (-0.055, 0.045), "blush": (0.085, -0.03, 0.022),
         "brows": (0.06, 0.075, 0.026), "brow_color": (0.4, 0.48, 0.28)}
    sphere("Head", bc.HEAD_C, (0.13, 0.12, 0.12), skin, "Head", 28, 18, groups=("B_Head",))
    face(c, groups=("B_Head",))
    sphere("Neck", (0, -0.31, 0.16), (0.075, 0.11, 0.068), skin, "Head", groups=("B_Head",))
    for sx in (-1, 1):
        for sy in (-0.2, 0.22):
            sphere("Leg", (sx * 0.23, sy, 0.06), (0.07, 0.07, 0.065), skin, "Body", 14, 10)
            for k in (-1, 0, 1):
                sphere("Nail", (sx * 0.23 + k * 0.026, sy - 0.065, 0.02), (0.012, 0.012, 0.01), nail, "Body", 8, 6)
    cone("TailTip", (0, 0.33, 0.09), (0, 1, -0.3), 0.03, 0.07, skin, "Body")
    BODY.update({
        "B_Head": {"pivot": Vector((0, -0.28, 0.16)), "Sick": {"rot": ("X", -0.28), "offset": Vector((0, 0.03, -0.015))},
                   "Healed_Happy": {"rot": ("X", 0.16), "offset": Vector((0, -0.015, 0.01))}},
    })
    return [("Root", (0, 0, 0), None), ("Body", (0, 0, 0.12), "Root"), ("Head", (0, -0.28, 0.16), "Body")]


def build_owl_cat():
    fur = bc.mat("Fur", (0.6, 0.55, 0.72), 0.75)
    chest = bc.mat("Chest", (0.9, 0.86, 0.94), 0.75)
    disc = bc.mat("Disc", (0.82, 0.78, 0.9), 0.75)
    feather = bc.mat("Feather", (0.42, 0.34, 0.58), 0.7)
    tip = bc.mat("FeatherTip", (0.96, 0.9, 0.82), 0.7)
    beak = bc.mat("Beak", (0.98, 0.66, 0.3), 0.4)
    inner = bc.mat("InnerEar", (0.98, 0.7, 0.75), 0.6)
    claw = bc.mat("Claw", (0.98, 0.76, 0.4), 0.4)
    amethyst = bc.mat("Crystal", (0.7, 0.45, 0.98), 0.15, emission=(0.6, 0.35, 1.0), strength=1.2)
    # Translucent amethyst.
    bsdf = next(n for n in amethyst.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = 0.72
    if hasattr(amethyst, "surface_render_method"):
        amethyst.surface_render_method = "BLENDED"
    sphere("Body", (0, 0.02, 0.25), (0.2, 0.18, 0.23), fur, "Body", 28, 18)
    # Scale-like chest feathers, three rows.
    for row in range(3):
        for k in range(4 - (row % 2)):
            x = (k - (3 - (row % 2)) / 2) * 0.06
            z = 0.32 - row * 0.065
            y = -0.17 + row * 0.01 + abs(x) * 0.4
            bc.part(bc.strand("ChestFeather", (x, y, z), (0, -0.2, -1), (0, -1, 0.15), 0.085, 0.07, 0.016), chest, "Body")
    set_head((0, -0.02, 0.56), 0.2, 0.18, 0.18)
    sphere("Head", bc.HEAD_C, (0.2, 0.18, 0.18), fur, "Head", 32, 20)
    for side in (-1, 1):
        p, n = bc.head_point(side * 0.075, 0.0, -0.006)
        ax_x, ax_z = bc.face_frame(n)
        bc.part(bc.oriented("Disc", p, ax_x, -n, ax_z, (0.075, 0.012, 0.08), 20, 12), disc, "Head")
    c = {"skin": (0.6, 0.55, 0.72), "lid_mat": "Fur", "eye": (0.98, 0.74, 0.18), "pupil": True, "eyes": (0.075, 0.0, 0.05, 0.055),
         "mouth": (-0.082, 0.022), "blush": (0.13, -0.055, 0.026), "brows": (0.085, 0.085, 0.034), "brow_color": (0.42, 0.34, 0.58)}
    face(c)
    p, n = bc.head_point(0, -0.04, 0.008)
    ax_x, ax_z = bc.face_frame(n)
    bc.part(bc.oriented("Beak", p, ax_x, -n, ax_z, (0.017, 0.026, 0.02), 12, 8), beak, "Head")
    # Cat ears, and amethyst horns between them.
    for side, tag_ in ((1, "L"), (-1, "R")):
        base, normal = bc.head_dir(side * 42, 52, -0.02)
        direction = (normal + Vector((side * 0.15, 0, 0.35))).normalized()
        cone("Ear" + tag_, base, direction, 0.065, 0.13, fur, "Head", 12, groups=("B_Ear" + tag_,))
        cone("InnerEar" + tag_, base + direction * 0.012 + Vector((0, -0.02, 0)), direction, 0.04, 0.09, inner, "Head", 10,
             groups=("B_Ear" + tag_,))
        BODY["B_Ear" + tag_] = {"pivot": base.copy(), "Sick": {"rot": (Vector((0, 1, 0)), side * 0.55), "offset": Vector((0, 0, -0.01))},
                                "Healed_Happy": {"rot": (Vector((0, 1, 0)), -side * 0.12), "offset": Vector((0, 0, 0.01))}}
        hbase, hnormal = bc.head_dir(side * 16, 66, -0.01)
        crystal("Horn" + tag_, hbase, (hnormal + Vector((side * 0.25, 0.1, 0.4))).normalized(), 0.028, 0.15, amethyst, "Head")
        crystal("Shard" + tag_, hbase + Vector((side * 0.035, 0.02, -0.01)), (side * 0.7, 0.2, 1.0), 0.016, 0.07, amethyst, "Head")
    # Feathered wings: five layered feathers each.
    for side, tag_ in ((1, "L"), (-1, "R")):
        shoulder = Vector((side * 0.17, 0.04, 0.36))
        for k in range(5):
            a = 0.25 + k * 0.22
            d = Vector((side * math.sin(a) * 0.55, 0.25 + k * 0.05, -math.cos(a)))
            length = 0.2 + k * 0.025
            center = shoulder + d.normalized() * length * 0.45 + Vector((side * 0.02, 0, 0))
            normal = Vector((side, 0.1, 0.2))
            bc.part(bc.strand("Feather", center, d, normal, length, 0.07, 0.022), feather, "Wing." + tag_)
            tag(bc.PARTS[-1], "B_Wing" + tag_)
            bc.part(bc.strand("FeatherTip", center + d.normalized() * length * 0.36 + normal.normalized() * 0.006, d, normal,
                              length * 0.3, 0.05, 0.02), tip, "Wing." + tag_)
            tag(bc.PARTS[-1], "B_Wing" + tag_)
        BODY["B_Wing" + tag_] = {"pivot": shoulder, "Sick": {"rot": (Vector((0, 1, 0)), side * 0.3)},
                                 "Healed_Happy": {"rot": (Vector((0, 1, 0)), -side * 0.45)}}
    # A cat's tail and owl talons.
    for k in range(7):
        t = k / 6
        r = 0.045 * (1 - 0.35 * t)
        sphere("Tail", (0.08 * math.sin(t * 2.2), 0.2 + 0.12 * t, 0.12 + 0.3 * t * t), (r, r, r * 1.2), chest if k == 6 else fur, "Tail", 12, 8,
               groups=("B_Tail",))
    BODY["B_Tail"] = {"pivot": Vector((0, 0.2, 0.12)), "Sick": {"rot": ("X", -0.5)}, "Healed_Happy": {"rot": ("X", 0.25)}}
    for side in (-1, 1):
        sphere("Foot", (side * 0.08, -0.08, 0.025), (0.05, 0.05, 0.028), claw, "Body", 12, 8)
        for k in (-1, 0, 1):
            cone("Talon", (side * 0.08 + k * 0.025, -0.12, 0.02), (k * 0.25, -1, -0.3), 0.009, 0.03, claw, "Body", 6)
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.02, 0.12), "Root"), ("Head", (0, -0.02, 0.42), "Body"),
            ("Tail", (0, 0.2, 0.12), "Body"), ("Wing.L", (0.17, 0.04, 0.36), "Body"), ("Wing.R", (-0.17, 0.04, 0.36), "Body")]


def build_cloud_spirit():
    cloud = bc.mat("Cloud", (0.97, 0.96, 1.0), 0.8, emission=(0.75, 0.8, 1.0), strength=0.08)
    cloud2 = bc.mat("Cloud2", (0.88, 0.86, 0.99), 0.8, emission=(0.7, 0.72, 1.0), strength=0.08)
    wisp = bc.mat("Wisp", (0.78, 0.8, 0.98), 0.7, emission=(0.6, 0.7, 1.0), strength=0.3)
    set_head((0, 0, 0.44), 0.17, 0.16, 0.16)
    sphere("FrontPuff", bc.HEAD_C, (0.17, 0.16, 0.16), cloud, "Head", 32, 20, groups=("B_Puff",))
    for i, (x, y, z, r) in enumerate(((-0.13, 0.04, 0.39, 0.12), (0.13, 0.04, 0.39, 0.12), (-0.08, 0.06, 0.54, 0.11),
                                      (0.08, 0.06, 0.55, 0.11), (0.0, 0.1, 0.59, 0.1), (0.0, 0.13, 0.37, 0.14))):
        sphere("Puff", (x, y, z), (r, r, r * 0.95), cloud2 if i % 2 else cloud, "Body", 24, 14, groups=("B_Puff",))
    c = {"skin": (0.97, 0.96, 1.0), "lid_mat": "Cloud", "eyes": (0.064, 0.0, 0.045, 0.06), "mouth": (-0.065, 0.032),
         "blush": (0.11, -0.04, 0.032), "brows": (0.07, 0.088, 0.028), "brow_color": (0.55, 0.52, 0.78)}
    face(c, groups=("B_Puff",))
    for side in (-1, 1):
        sphere("Arm", (side * 0.2, -0.03, 0.34), (0.055, 0.05, 0.05), cloud, "Body", 14, 10, groups=("B_Puff",))
    # A wispy tail dangling and curling behind.
    for k in range(8):
        t = k / 7
        r = 0.07 * (1 - 0.8 * t) + 0.01
        sphere("Wisp", (0.06 * math.sin(t * 4.0), 0.16 + 0.12 * t, 0.3 - 0.24 * t + 0.1 * t ** 3), (r, r, r), wisp if k % 2 else cloud2, "Tail",
               14, 10, groups=("B_Tail",))
    BODY.update({
        "B_Puff": {"pivot": Vector((0, 0.06, 0.45)), "Sick": {"scale": 0.93, "offset": Vector((0, 0, -0.03))},
                   "Healed_Happy": {"scale": 1.05, "offset": Vector((0, 0, 0.01))}},
        "B_Tail": {"pivot": Vector((0, 0.16, 0.3)), "Sick": {"rot": ("X", -0.4)}, "Healed_Happy": {"rot": ("X", 0.35)}},
    })
    return [("Root", (0, 0, 0), None), ("Body", (0, 0.05, 0.3), "Root"), ("Head", (0, 0, 0.4), "Body"), ("Tail", (0, 0.16, 0.3), "Body")]


# ------------------------------------------------------------ shape keys ----

def body_move(co, spec):
    pivot = spec.get("pivot", Vector())
    d = co - pivot
    d = d * spec.get("scale", 1.0)
    if "rot" in spec:
        axis, angle = spec["rot"]
        d = Matrix.Rotation(angle, 3, axis) @ d
    return pivot + d + spec.get("offset", Vector())


def add_keys(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    members = {}
    for v in obj.data.vertices:
        for ge in v.groups:
            name = names[ge.group]
            if (name.startswith("F_") or name.startswith("B_")) and ge.weight > 0.5:
                members.setdefault(name, []).append(v.index)
    obj.shape_key_add(name="Basis", from_mix=False)
    for key, face_key in (("Sick", "Sad_Sick"), ("Healed_Happy", "Happy")):
        block = obj.shape_key_add(name=key, from_mix=False)
        for group in sorted(g for g in members if g.startswith("F_")):
            c, ax, az, sx, sz = bc.FEAT[group]
            for i in members[group]:
                block.data[i].co = bc.expression(face_key, group, block.data[i].co.copy(), c, ax, az, sx, sz)
        for group in sorted(g for g in members if g.startswith("B_")):
            spec = dict(BODY.get(group, {}).get(key, {}))
            if not spec:
                continue
            spec["pivot"] = BODY[group]["pivot"]
            for i in members[group]:
                block.data[i].co = body_move(block.data[i].co.copy(), spec)
    for g in [g for g in obj.vertex_groups if g.name[:2] in ("F_", "B_")]:
        obj.vertex_groups.remove(g)


# ------------------------------------------------------------- rig, anims ----

def build_rig(body, bones):
    data = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", data)
    bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, parent in bones:
        b = data.edit_bones.new(name)
        b.head = head
        b.tail = (head[0], head[1], head[2] + 0.08)
        b.roll = 0.0
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    modifier = body.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig
    return rig


def animate(rig, floating=False):
    tau = 2 * math.pi

    def idle(p):
        s, s2 = math.sin(tau * p), math.sin(2 * tau * p)
        lift = 0.035 * s if floating else 0.0
        return {"Root": ((0, 0, 0), lift), "Body": ((0.02 * s2, 0, 0), 0.006 * s2), "Head": ((0.04 * math.sin(tau * p + 1), 0.06 * s, 0.03 * s), 0.0),
                "Tail": ((0.05 * s2, 0.25 * s, 0), 0.0), "Wing.L": ((0, 0, 0.08 * s2), 0.0), "Wing.R": ((0, 0, -0.08 * s2), 0.0)}

    def jump(p):
        up = math.sin(math.pi * p)
        return {"Root": ((0, 0, 0), 0.3 * up), "Body": ((-0.15 * up, 0, 0), 0.0), "Head": ((0.12 * up, 0, 0), 0.0),
                "Tail": ((0.4 * up, 0, 0), 0.0), "Wing.L": ((0, 0, 0.7 * up), 0.0), "Wing.R": ((0, 0, -0.7 * up), 0.0)}

    bc.action(rig, "Idle", 48, idle)
    bc.action(rig, "Jump", 18, jump)


def export(file_name, build, floating=False):
    bc.reset()
    BODY.clear()
    bones = build()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bc.PARTS:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = bc.PARTS[0]
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "Body"
    body.data.name = "Body"
    add_keys(body)
    rig = build_rig(body, bones)
    animate(rig, floating)
    os.makedirs(OUT, exist_ok=True)
    options = {"filepath": os.path.join(OUT, file_name), "export_format": "GLB", "use_selection": False, "export_apply": False,
               "export_yup": True, "export_animations": True, "export_skins": True, "export_morph": True,
               "export_morph_normal": True, "export_animation_mode": "ACTIONS"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print("EXPORTED", file_name, tris, "triangles", len(body.data.materials), "materials",
          [k.name for k in body.data.shape_keys.key_blocks])


if __name__ == "__main__":
    export("creature_ember_gecko.glb", build_gecko)
    export("creature_moss_tortoise.glb", build_tortoise)
    export("creature_owl_cat.glb", build_owl_cat)
    export("creature_cloud_spirit.glb", build_cloud_spirit, floating=True)
