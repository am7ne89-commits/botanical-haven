"""The shop's winged familiars (Blender 4.2, background export).

    blender --background --factory-startup --python tools/blender_familiars.py

  familiar_dragon  the Ember Dragon: a chubby young dragon standing on four
                   legs, a curved neck and a big round head with a snout,
                   golden horns and large friendly eyes, a gold belly, two
                   wide bat wings (spars and membranes) spread up and back,
                   a long curling tail ending in an ember flame ("Glow").
                   About 0.9 m long, wings about 1 m wide.
  familiar_owl     the Starlight Barn Owl: a round body, a pale heart-shaped
                   face disc, big dark eyes with catch-lights, a small beak,
                   ear tufts, folded wings, a short tail, talons, and a few
                   glowing star specks on its back ("Glow").
Origins on the floor at the centre, facing Godot's +Z. Under 3,000
triangles each, smooth shaded.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "models", "creatures")


def G(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return (x, -z, y)


def ball(name, at, radii, material, segs=14, rings=9):
    """An ellipsoid; at and radii in Godot axes."""
    return uj.blob(name, G(*at), (radii[0], radii[2], radii[1]), material, segs=segs, rings=rings)


def tube(name, points, r0, r1, material, sides=8):
    return uj.tube(name, [G(*p) for p in points], r0, r1, material, sides=sides, cap=True)


def curve(a, b, c, n=8):
    return [tuple(p) for p in uj.bezier(a, b, c, n)]


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def wing(name, root, side, material, spar_material):
    """A bat wing: three spars fanning out from the wrist, a membrane between
    them (a fan of quads), spread up and back. side: -1 left, 1 right."""
    rx, ry, rz = root
    wrist = (rx + side * 0.22, ry + 0.2, rz - 0.06)
    tips = [(rx + side * 0.52, ry + 0.34, rz - 0.12),
            (rx + side * 0.5, ry + 0.12, rz - 0.3),
            (rx + side * 0.36, ry - 0.02, rz - 0.4)]
    parts = [tube("Arm", [root, ((rx + wrist[0]) / 2, ry + 0.14, rz - 0.02), wrist], 0.022, 0.016, spar_material, sides=6)]
    for t in tips:
        parts.append(tube("Spar", curve(wrist, ((wrist[0] + t[0]) / 2, (wrist[1] + t[1]) / 2 + 0.03, (wrist[2] + t[2]) / 2), t, 5),
                          0.012, 0.004, spar_material, sides=5))
    # Membrane: from the body edge (root -> along the flank) to the spars,
    # scalloped between the tips.
    edge = [root, (rx + side * 0.02, ry - 0.05, rz - 0.22)]
    outline = [wrist, tips[0]]
    for k in range(len(tips) - 1):
        a, b = tips[k], tips[k + 1]
        mid = ((a[0] + b[0]) / 2 - side * 0.05, (a[1] + b[1]) / 2 - 0.04, (a[2] + b[2]) / 2 + 0.02)
        outline += [mid, b]
    outline += [((tips[-1][0] + edge[1][0]) / 2, (tips[-1][1] + edge[1][1]) / 2 - 0.03, (tips[-1][2] + edge[1][2]) / 2), edge[1]]
    verts = [G(*root)] + [G(*p) for p in outline]
    faces = [(0, i, i + 1) for i in range(1, len(verts) - 1)]
    membrane = uj.mesh("Membrane", verts, faces, [material])
    solid = membrane.modifiers.new("Thick", "SOLIDIFY")
    solid.thickness = 0.008
    bpy.context.view_layer.objects.active = membrane
    bpy.ops.object.modifier_apply(modifier=solid.name)
    parts.append(membrane)
    return parts


def build_dragon():
    uj.new_scene()
    scale = uj.mat("DragonScale", "#2b1b20", 0.45, 0.15)
    dark = uj.mat("DragonDark", "#150c0e", 0.5)
    belly = uj.mat("DragonBelly", "#6e2a1c", 0.55)
    horn = uj.mat("DragonHorn", "#d8c8a8", 0.35)
    membrane = uj.mat("DragonWing", "#7a1c14", 0.6)
    eye_white = uj.mat("DragonEyeGlow", "#ffcf3a", 0.2, emit="#ffb000", strength=3.0)
    eye_iris = uj.mat("DragonIris", "#ff7a1a", 0.25, emit="#ff5a00", strength=2.0)
    pupil = uj.mat("DragonPupil", "#0a0404", 0.2)
    shine = uj.mat("DragonFang", "#f6efe0", 0.3)
    ember = uj.mat("Glow", "#ffb43a", 0.3, emit="#ff6a14", strength=2.6)
    flame = ember

    body = [ball("Body", (0, 0.32, 0), (0.17, 0.15, 0.24), scale, segs=18, rings=12),
            ball("Belly", (0, 0.28, 0.05), (0.13, 0.12, 0.19), belly, segs=16, rings=10)]
    # Neck up and forward, then a big round head with a snout.
    body.append(tube("Neck", curve((0, 0.4, 0.15), (0, 0.55, 0.22), (0, 0.66, 0.28), 6), 0.085, 0.065, scale, sides=10))
    body.append(ball("Head", (0, 0.72, 0.31), (0.12, 0.11, 0.12), scale, segs=18, rings=12))
    body.append(ball("Snout", (0, 0.68, 0.42), (0.075, 0.06, 0.08), scale, segs=14, rings=9))
    body.append(ball("Jaw", (0, 0.645, 0.4), (0.065, 0.035, 0.07), belly, segs=12, rings=7))
    for side in (-1, 1):
        body.append(ball("Nostril", (side * 0.025, 0.7, 0.49), (0.01, 0.008, 0.006), dark, segs=6, rings=4))
        # Big horns curving back and up, a spiked frill behind the cheeks.
        body.append(tube("Horn", curve((side * 0.06, 0.8, 0.27), (side * 0.13, 0.92, 0.2), (side * 0.12, 1.02, 0.06), 7), 0.03, 0.004, horn, sides=7))
        body.append(tube("CheekSpike", curve((side * 0.1, 0.7, 0.26), (side * 0.15, 0.71, 0.2), (side * 0.19, 0.73, 0.15), 4), 0.014, 0.002, horn, sides=5))
        body.append(ball("Frill", (side * 0.1, 0.72, 0.24), (0.015, 0.06, 0.04), dark, segs=8, rings=5))
        # Narrow glowing eyes under heavy, frowning brows.
        body.append(ball("Eye", (side * 0.065, 0.745, 0.385), (0.03, 0.013, 0.014), eye_white, segs=10, rings=6))
        body.append(ball("Slit", (side * 0.066, 0.745, 0.397), (0.004, 0.012, 0.004), pupil, segs=6, rings=4))
        body.append(tube("Brow", [(side * 0.02, 0.785, 0.4), (side * 0.06, 0.772, 0.405), (side * 0.1, 0.795, 0.37)], 0.016, 0.01, dark, sides=6))
        # Fangs over the lower jaw.
        for f in (0.03, 0.055):
            body.append(tube("Fang", [(side * f, 0.665, 0.45), (side * f, 0.632, 0.452)], 0.008, 0.001, shine, sides=5))
        # Ember cracks glowing between the scales of the flanks.
        for k in range(3):
            body.append(tube("Crack", curve((side * 0.165, 0.36 - k * 0.04, 0.1 - k * 0.09), (side * 0.172, 0.3 - k * 0.04, 0.05 - k * 0.09),
                                            (side * 0.16, 0.25 - k * 0.04, 0.0 - k * 0.09), 4), 0.006, 0.003, ember, sides=4))
        # Legs: chunky thighs, a foot with three claws.
        for front in (1, -1):
            z = 0.12 * front
            body.append(tube("Leg", [(side * 0.12, 0.3, z), (side * 0.15, 0.17, z + 0.02), (side * 0.15, 0.05, z + 0.03)], 0.06, 0.04, scale, sides=8))
            body.append(ball("Foot", (side * 0.15, 0.03, z + 0.06), (0.05, 0.03, 0.06), scale, segs=10, rings=6))
            for c in (-1, 0, 1):
                body.append(ball("Claw", (side * 0.15 + c * 0.025, 0.02, z + 0.115), (0.01, 0.012, 0.016), horn, segs=6, rings=4))
    # Sharp spines down the back and along the tail.
    for k in range(7):
        t = k / 6
        root = (0, 0.46 - t * 0.12, 0.13 - t * 0.38)
        body.append(tube("Spine", [root, (0, root[1] + 0.07 - t * 0.02, root[2] - 0.03)], 0.02, 0.002, horn, sides=5))
    # A long tail curling to one side, an ember flame at its tip.
    tail = curve((0, 0.3, -0.2), (0.05, 0.2, -0.45), (0.22, 0.18, -0.52), 9)
    body.append(tube("Tail", tail, 0.075, 0.018, scale, sides=8))
    for k in range(2, 8, 2):
        q = tail[k]
        body.append(tube("TailSpike", [q, (q[0], q[1] + 0.055, q[2])], 0.014, 0.002, horn, sides=5))
    tip = tail[-1]
    glow = [ball("Flame", (tip[0] + 0.03, tip[1] + 0.06, tip[2] - 0.01), (0.045, 0.08, 0.045), flame, segs=10, rings=7),
            ball("FlameCore", (tip[0] + 0.03, tip[1] + 0.05, tip[2] - 0.01), (0.025, 0.05, 0.025), uj.mat("GlowCore", "#fff1b0", 0.2, emit="#ffe9a0", strength=3.0), segs=8, rings=5)]
    wings = []
    for side in (-1, 1):
        wings += wing("Wing", (side * 0.12, 0.44, 0.05), side, membrane, dark)
    objs = [smooth(uj.join(body, "Body")), smooth(uj.join(wings, "Wings")), smooth(uj.join(glow, "Glow"))]
    _export("familiar_dragon", objs)


def build_owl():
    uj.new_scene()
    feather = uj.mat("OwlFeather", "#b98a5a", 0.7)
    cream = uj.mat("OwlFace", "#f4e8d4", 0.7)
    rim = uj.mat("OwlRim", "#8a6038", 0.7)
    chest = uj.mat("OwlChest", "#efe0c4", 0.7)
    beak = uj.mat("OwlBeak", "#e0b45a", 0.4)
    eye = uj.mat("OwlEye", "#1a1210", 0.15)
    shine = uj.mat("OwlShine", "#ffffff", 0.05, emit="#ffffff", strength=1.2)
    star = uj.mat("Glow", "#fff2b0", 0.3, emit="#ffe58a", strength=2.5)
    talon = uj.mat("OwlTalon", "#d6a24a", 0.5)
    body = [ball("Body", (0, 0.2, 0), (0.15, 0.19, 0.14), feather, segs=18, rings=12),
            ball("Chest", (0, 0.18, 0.06), (0.11, 0.15, 0.09), chest, segs=14, rings=10),
            ball("Head", (0, 0.42, 0.01), (0.13, 0.11, 0.12), feather, segs=18, rings=12),
            # The heart-shaped face disc and its rim.
            ball("FaceDisc", (0, 0.415, 0.09), (0.11, 0.095, 0.035), cream, segs=18, rings=10),
            ball("Beak", (0, 0.4, 0.13), (0.016, 0.026, 0.02), beak, segs=8, rings=6)]
    disc_rim = [(math.sin(a) * 0.112 * (1 - 0.15 * math.cos(a) ** 2), 0.415 + math.cos(a) * 0.098 * (1.0 if math.cos(a) > 0 else 0.9) - (0.02 if abs(math.sin(a)) < 0.2 and math.cos(a) > 0 else 0), 0.088)
                for a in (i / 28 * math.tau for i in range(29))]
    body.append(tube("DiscRim", disc_rim, 0.008, 0.008, rim, sides=5))
    for side in (-1, 1):
        body.append(ball("Eye", (side * 0.045, 0.43, 0.115), (0.03, 0.032, 0.012), eye, segs=12, rings=8))
        body.append(ball("Shine", (side * 0.037, 0.442, 0.126), (0.008, 0.008, 0.003), shine, segs=6, rings=4))
        body.append(tube("Tuft", curve((side * 0.07, 0.5, 0.0), (side * 0.1, 0.56, -0.01), (side * 0.11, 0.6, -0.03), 5), 0.022, 0.004, feather, sides=6))
        # Folded wings along the sides, a darker rim of flight feathers.
        body.append(ball("Wing", (side * 0.13, 0.2, -0.02), (0.045, 0.16, 0.12), feather, segs=12, rings=8))
        body.append(ball("WingTip", (side * 0.13, 0.08, -0.07), (0.035, 0.07, 0.07), rim, segs=10, rings=6))
        for c in (-1, 0, 1):
            body.append(ball("Talon", (side * 0.05 + c * 0.018, 0.012, 0.07), (0.009, 0.012, 0.022), talon, segs=6, rings=4))
    body.append(ball("Tail", (0, 0.06, -0.13), (0.06, 0.03, 0.06), rim, segs=10, rings=6))
    glow = [ball("Star", (math.sin(k * 2.1) * 0.08, 0.16 + (k % 4) * 0.07, -0.12 - (k % 3) * 0.01), (0.008, 0.008, 0.004), star, segs=6, rings=4)
            for k in range(9)]
    objs = [smooth(uj.join(body, "Body")), smooth(uj.join(glow, "Glow"))]
    _export("familiar_owl", objs)


BUDGET = 2900


def _tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def build_mandrake():
    """The living Mandrake: a plump root body with little root legs and
    arms, a grumpy-cute face, and a crown of broad leaves (a botanical
    spirit that tends sick plants)."""
    uj.new_scene()
    root = uj.mat("MandrakeRoot", "#c9a073", 0.75)
    dark = uj.mat("MandrakeDark", "#6b4a2c", 0.8)
    leaf = uj.mat("MandrakeLeaf", "#4f9a3a", 0.55)
    leaf2 = uj.mat("MandrakeLeafLight", "#7cc25a", 0.55)
    eye = uj.mat("MandrakeEye", "#1b120c", 0.2)
    blush = uj.mat("MandrakeBlush", "#e08a6a", 0.8)
    glow = uj.mat("Glow", "#c8ff9a", 0.3, emit="#9aff6a", strength=1.6)
    body = [ball("Body", (0, 0.16, 0), (0.1, 0.13, 0.09), root, segs=16, rings=10)]
    for side in (-1, 1):
        body.append(tube("Leg", curve((side * 0.04, 0.06, 0), (side * 0.07, 0.03, 0.02), (side * 0.09, 0.0, 0.04), 5), 0.025, 0.008, root, sides=6))
        body.append(tube("Arm", curve((side * 0.09, 0.18, 0), (side * 0.14, 0.17, 0.03), (side * 0.16, 0.12, 0.06), 5), 0.018, 0.006, root, sides=6))
        body.append(ball("Eye", (side * 0.035, 0.2, 0.08), (0.013, 0.018, 0.008), eye, segs=8, rings=6))
        body.append(ball("Blush", (side * 0.058, 0.165, 0.075), (0.016, 0.01, 0.006), blush, segs=8, rings=4))
        body.append(tube("Brow", [(side * 0.015, 0.228, 0.083), (side * 0.05, 0.222, 0.08)], 0.005, 0.004, dark, sides=4))
    body.append(ball("Mouth", (0, 0.14, 0.085), (0.02, 0.012, 0.006), dark, segs=8, rings=4))
    for k in range(5):
        body.append(tube("Hair", curve((0, 0.05, 0), ((k - 2) * 0.02, 0.0, -0.03), ((k - 2) * 0.03, -0.0, -0.06), 3), 0.006, 0.002, dark, sides=4))
    leaves = []
    for k in range(6):
        a = k * 1.047
        leaves.append(uj.leaf("Leaf", G(0, 0.28, 0), a, 0.17, 0.07, lambda u: math.sin(math.pi * u) ** 0.8,
                              [leaf if k % 2 else leaf2], pitch=0.9, droop=0.7, fold=0.25, nu=6, nv=3))
    sparks = [ball("Spark", (math.cos(k * 2.1) * 0.07, 0.34 + (k % 2) * 0.03, math.sin(k * 2.1) * 0.07), (0.008, 0.008, 0.008), glow, segs=6, rings=4)
              for k in range(3)]
    _export("familiar_mandrake", [smooth(uj.join(body, "Body")), smooth(uj.join(leaves, "Leaves")), smooth(uj.join(sparks, "Glow"))])


def build_moth():
    """The Moon Moth: a fluffy body and four broad wings patterned with
    glowing crescent spots, feathery antennae (it pollinates at night)."""
    uj.new_scene()
    fluff = uj.mat("MothFluff", "#efe6ff", 0.85)
    wingm = uj.mat("MothWing", "#9fb6ff", 0.6)
    edge = uj.mat("MothEdge", "#5a5aa8", 0.6)
    glow = uj.mat("Glow", "#e6f0ff", 0.3, emit="#bcd4ff", strength=2.4)
    eye = uj.mat("MothEye", "#1a1830", 0.2)
    body = [ball("Thorax", (0, 0.0, 0.03), (0.04, 0.04, 0.05), fluff, segs=12, rings=8),
            ball("Abdomen", (0, -0.01, -0.06), (0.03, 0.03, 0.07), fluff, segs=12, rings=8),
            ball("Head", (0, 0.01, 0.085), (0.028, 0.028, 0.025), fluff, segs=12, rings=8)]
    for side in (-1, 1):
        body.append(ball("Eye", (side * 0.018, 0.018, 0.1), (0.011, 0.011, 0.009), eye, segs=8, rings=6))
        body.append(tube("Antenna", curve((side * 0.01, 0.03, 0.1), (side * 0.04, 0.09, 0.13), (side * 0.07, 0.11, 0.1), 5), 0.004, 0.002, edge, sides=4))
    wings = []
    spots = []
    for side in (-1, 1):
        for front, (w, l, z, ang) in ((1, (0.2, 0.15, 0.03, 0.25)), (-1, (0.15, 0.12, -0.05, -0.35))):
            verts = [G(side * 0.02, 0.0, z)]
            for k in range(13):
                a = ang + (k / 12 - 0.5) * 1.6
                r = (w if k < 7 else l) * (0.75 + 0.25 * math.sin(k / 12 * math.pi))
                verts.append(G(side * (0.02 + math.cos(a) * r), 0.03 * math.sin(k / 12 * math.pi), z + math.sin(a) * r * 0.9))
            faces = [(0, i, i + 1) for i in range(1, len(verts) - 1)]
            m = uj.mesh("Wing", verts, faces, [wingm])
            sol = m.modifiers.new("Thick", "SOLIDIFY")
            sol.thickness = 0.004
            bpy.context.view_layer.objects.active = m
            bpy.ops.object.modifier_apply(modifier=sol.name)
            wings.append(m)
            spots.append(ball("Crescent", (side * (0.02 + math.cos(ang) * w * 0.55), 0.03, z + math.sin(ang) * w * 0.5),
                              (0.022, 0.006, 0.018), glow, segs=10, rings=4))
    _export("familiar_moth", [smooth(uj.join(body, "Body")), smooth(uj.join(wings, "Wings")), smooth(uj.join(spots, "Glow"))])


def build_golem():
    """The Moss Golem: a gentle stone giant covered in moss, with ferns and
    a mushroom on its shoulders and glowing green eyes (it waters and
    gathers)."""
    uj.new_scene()
    stone = uj.mat("GolemStone", "#8d8a80", 0.85)
    stone2 = uj.mat("GolemStoneDark", "#6c6a62", 0.9)
    moss = uj.mat("GolemMoss", "#5d8f3a", 0.9)
    fern = uj.mat("GolemFern", "#4e8f3c", 0.55)
    cap = uj.mat("GolemCap", "#c2593a", 0.5)
    glow = uj.mat("Glow", "#b6ff9a", 0.3, emit="#7dff5a", strength=2.4)
    body = [ball("Torso", (0, 0.42, 0), (0.2, 0.2, 0.16), stone, segs=12, rings=8),
            ball("Head", (0, 0.66, 0.04), (0.11, 0.09, 0.1), stone2, segs=10, rings=7),
            ball("MossBack", (0, 0.5, -0.07), (0.19, 0.16, 0.12), moss, segs=12, rings=8),
            ball("MossCap", (0, 0.72, 0.02), (0.1, 0.04, 0.09), moss, segs=10, rings=6)]
    for side in (-1, 1):
        body.append(ball("Shoulder", (side * 0.22, 0.52, 0), (0.09, 0.08, 0.09), stone2, segs=10, rings=7))
        body.append(tube("Arm", [(side * 0.24, 0.48, 0.0), (side * 0.27, 0.32, 0.04), (side * 0.26, 0.18, 0.08)], 0.07, 0.06, stone, sides=8))
        body.append(ball("Fist", (side * 0.26, 0.14, 0.09), (0.08, 0.07, 0.08), stone2, segs=10, rings=7))
        body.append(tube("Leg", [(side * 0.1, 0.26, 0), (side * 0.11, 0.12, 0.01), (side * 0.11, 0.03, 0.02)], 0.08, 0.075, stone2, sides=8))
        body.append(ball("Foot", (side * 0.11, 0.03, 0.05), (0.08, 0.04, 0.1), stone, segs=10, rings=6))
        body.append(ball("Eye", (side * 0.04, 0.67, 0.13), (0.02, 0.014, 0.01), glow, segs=8, rings=5))
    plants = [ball("Mushroom", (0.2, 0.62, -0.02), (0.05, 0.025, 0.05), cap, segs=10, rings=5),
              tube("Stalk", [(0.2, 0.56, -0.02), (0.2, 0.61, -0.02)], 0.012, 0.012, uj.mat("GolemStalk", "#efe6d0", 0.7), sides=6)]
    for k in range(4):
        plants.append(uj.leaf("Fern", G(-0.18, 0.6, -0.04), k * 1.4, 0.16, 0.04, lambda u: math.sin(math.pi * u),
                              [fern], pitch=0.7, droop=0.9, fold=0.2, nu=6, nv=2))
    _export("familiar_golem", [smooth(uj.join(body, "Body")), smooth(uj.join(plants, "Plants"))])


def _export(asset_id, objs):
    # Only the body is simplified: the thin wings and the glow keep their shape.
    total = sum(_tris(o) for o in objs)
    others = sum(_tris(o) for o in objs if o.name != "Body")
    for o in objs:
        if total > BUDGET and o.name == "Body":
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            d = o.modifiers.new("Budget", "DECIMATE")
            d.decimate_type = "COLLAPSE"
            d.ratio = max(0.1, (BUDGET - 40 - others) / _tris(o))
            bpy.ops.object.modifier_apply(modifier=d.name)
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.context.scene.cursor.location = (0, 0, 0)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        try:
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
        except Exception:
            pass
    path = os.path.join(OUT, asset_id + ".glb")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    print("EXPORTED", asset_id, sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons), "triangles (",
          ", ".join("%s %d" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in meshes), ")")


if __name__ == "__main__":
    build_dragon()
    build_owl()
    build_mandrake()
    build_moth()
    build_golem()
