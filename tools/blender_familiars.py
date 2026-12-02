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
    scale = uj.mat("DragonScale", "#c8452a", 0.55)
    dark = uj.mat("DragonDark", "#7a2418", 0.6)
    belly = uj.mat("DragonBelly", "#f2c26b", 0.6)
    horn = uj.mat("DragonHorn", "#f4dc9a", 0.4)
    membrane = uj.mat("DragonWing", "#e8743a", 0.65)
    eye_white = uj.mat("DragonEyeWhite", "#fff8ec", 0.2)
    eye_iris = uj.mat("DragonIris", "#f0b02a", 0.25, emit="#ffb020", strength=0.6)
    pupil = uj.mat("DragonPupil", "#1a0e08", 0.2)
    shine = uj.mat("DragonShine", "#ffffff", 0.05, emit="#ffffff", strength=1.2)
    flame = uj.mat("Glow", "#ffb43a", 0.3, emit="#ff8a1e", strength=2.5)

    body = [ball("Body", (0, 0.32, 0), (0.17, 0.15, 0.24), scale, segs=18, rings=12),
            ball("Belly", (0, 0.28, 0.05), (0.13, 0.12, 0.19), belly, segs=16, rings=10)]
    # Neck up and forward, then a big round head with a snout.
    body.append(tube("Neck", curve((0, 0.4, 0.15), (0, 0.55, 0.22), (0, 0.66, 0.28), 6), 0.085, 0.065, scale, sides=10))
    body.append(ball("Head", (0, 0.72, 0.31), (0.12, 0.11, 0.12), scale, segs=18, rings=12))
    body.append(ball("Snout", (0, 0.68, 0.42), (0.075, 0.06, 0.08), scale, segs=14, rings=9))
    body.append(ball("Jaw", (0, 0.645, 0.4), (0.065, 0.035, 0.07), belly, segs=12, rings=7))
    for side in (-1, 1):
        body.append(ball("Nostril", (side * 0.025, 0.7, 0.49), (0.01, 0.008, 0.006), dark, segs=6, rings=4))
        # Golden horns sweeping back, a small frill behind the cheeks.
        body.append(tube("Horn", curve((side * 0.06, 0.8, 0.27), (side * 0.09, 0.9, 0.22), (side * 0.1, 0.93, 0.13), 6), 0.024, 0.004, horn, sides=6))
        body.append(ball("Frill", (side * 0.1, 0.72, 0.24), (0.015, 0.05, 0.035), dark, segs=8, rings=5))
        # Big friendly eyes.
        body.append(ball("EyeWhite", (side * 0.06, 0.75, 0.39), (0.035, 0.038, 0.022), eye_white, segs=12, rings=8))
        body.append(ball("Iris", (side * 0.062, 0.748, 0.405), (0.022, 0.026, 0.01), eye_iris, segs=10, rings=6))
        body.append(ball("Pupil", (side * 0.063, 0.747, 0.412), (0.009, 0.017, 0.005), pupil, segs=8, rings=5))
        body.append(ball("Shine", (side * 0.054, 0.76, 0.414), (0.006, 0.006, 0.003), shine, segs=6, rings=4))
        # Legs: chunky thighs, a foot with three claws.
        for front in (1, -1):
            z = 0.12 * front
            body.append(tube("Leg", [(side * 0.12, 0.3, z), (side * 0.15, 0.17, z + 0.02), (side * 0.15, 0.05, z + 0.03)], 0.06, 0.04, scale, sides=8))
            body.append(ball("Foot", (side * 0.15, 0.03, z + 0.06), (0.05, 0.03, 0.06), scale, segs=10, rings=6))
            for c in (-1, 0, 1):
                body.append(ball("Claw", (side * 0.15 + c * 0.025, 0.02, z + 0.115), (0.01, 0.012, 0.016), horn, segs=6, rings=4))
    # Spines down the back.
    for k in range(6):
        t = k / 5
        body.append(ball("Spine", (0, 0.47 - t * 0.12, 0.12 - t * 0.36), (0.012, 0.04, 0.03), horn, segs=6, rings=4))
    # A long tail curling to one side, an ember flame at its tip.
    tail = curve((0, 0.3, -0.2), (0.05, 0.2, -0.45), (0.22, 0.18, -0.52), 9)
    body.append(tube("Tail", tail, 0.075, 0.018, scale, sides=8))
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
